extends RefCounted
## Reads and writes text files for the editor: works out a file's encoding
## and line endings when it is read, and writes it back the same way.

## Larger files are refused: the editor keeps the whole text in memory.
const MAX_BYTES := 16 * 1024 * 1024
## The encodings a file can be saved in: id, name.
const ENCODINGS := [
	["utf8", "UTF-8"],
	["utf8bom", "UTF-8 with BOM"],
	["utf16le", "UTF-16 LE"],
	["utf16be", "UTF-16 BE"],
	["latin1", "Western (Latin-1)"],
]


static func encoding_name(id: String) -> String:
	for e in ENCODINGS:
		if e[0] == id:
			return e[1]
	return id


## Reads a file. Returns text (with "\n" line ends), encoding and crlf, or
## error.
static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"error": "Can't open %s: %s." % [path.get_file(), error_string(FileAccess.get_open_error()).to_lower()]}
	if f.get_length() > MAX_BYTES:
		return {"error": "%s is too large to open here (%d MB at most)." % [path.get_file(), MAX_BYTES / 1024 / 1024]}
	return decode(f.get_buffer(f.get_length()), path.get_file())


static func decode(bytes: PackedByteArray, name: String = "This file") -> Dictionary:
	var encoding := "utf8"
	var text := ""
	var n := bytes.size()
	if n >= 3 and bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF:
		encoding = "utf8bom"
		text = bytes.slice(3).get_string_from_utf8()
	elif n >= 2 and bytes[0] == 0xFF and bytes[1] == 0xFE:
		encoding = "utf16le"
		text = bytes.slice(2).get_string_from_utf16()
	elif n >= 2 and bytes[0] == 0xFE and bytes[1] == 0xFF:
		encoding = "utf16be"
		text = _swapped(bytes.slice(2)).get_string_from_utf16()
	else:
		if bytes.slice(0, 8192).has(0):
			return {"error": "%s doesn't look like a text file." % name}
		if _is_utf8(bytes):
			text = bytes.get_string_from_utf8()
		else:
			encoding = "latin1"
			var chars := PackedInt32Array()
			chars.resize(n)
			for i in n:
				chars[i] = bytes[i]
			text = chars.to_byte_array().get_string_from_utf32()
	var crlf := text.contains("\r\n")
	if text.contains("\r"):
		text = text.replace("\r\n", "\n").replace("\r", "\n")
	return {"text": text, "encoding": encoding, "crlf": crlf}


## Writes a file. Returns error ("" when it worked) and the encoding used:
## text that Latin-1 can't hold is written as UTF-8.
static func write(path: String, text: String, encoding: String, crlf: bool) -> Dictionary:
	var out := encode(text, encoding, crlf)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"error": "Can't save %s: %s." % [path.get_file(), error_string(FileAccess.get_open_error()).to_lower()]}
	f.store_buffer(out.bytes)
	f.close()
	return {"error": "", "encoding": out.encoding}


static func encode(text: String, encoding: String, crlf: bool) -> Dictionary:
	if crlf:
		text = text.replace("\n", "\r\n")
	var bytes := PackedByteArray()
	match encoding:
		"utf8bom":
			bytes = PackedByteArray([0xEF, 0xBB, 0xBF]) + text.to_utf8_buffer()
		"utf16le":
			bytes = PackedByteArray([0xFF, 0xFE]) + text.to_utf16_buffer()
		"utf16be":
			bytes = PackedByteArray([0xFE, 0xFF]) + _swapped(text.to_utf16_buffer())
		"latin1":
			bytes.resize(text.length())
			for i in text.length():
				var c := text.unicode_at(i)
				if c > 255:
					return {"bytes": text.to_utf8_buffer(), "encoding": "utf8"}
				bytes[i] = c
		_:
			encoding = "utf8"
			bytes = text.to_utf8_buffer()
	return {"bytes": bytes, "encoding": encoding}


static func _swapped(bytes: PackedByteArray) -> PackedByteArray:
	var out := bytes.duplicate()
	for i in range(0, out.size() - 1, 2):
		out[i] = bytes[i + 1]
		out[i + 1] = bytes[i]
	return out


## Whether the bytes are well-formed UTF-8. Plain ASCII, the usual case, is
## settled without looking at each byte.
static func _is_utf8(bytes: PackedByteArray) -> bool:
	var n := bytes.size()
	var i := 0
	while i < n:
		var b := bytes[i]
		if b < 0x80:
			i += 1
			continue
		var more := 0
		if b >= 0xC2 and b <= 0xDF:
			more = 1
		elif b >= 0xE0 and b <= 0xEF:
			more = 2
		elif b >= 0xF0 and b <= 0xF4:
			more = 3
		else:
			return false
		if i + more >= n:
			return false
		for j in range(1, more + 1):
			if bytes[i + j] & 0xC0 != 0x80:
				return false
		i += more + 1
	return true
