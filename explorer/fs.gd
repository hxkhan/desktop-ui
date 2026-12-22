extends RefCounted
## Filesystem listing and formatting for the explorer.

## Pseudo-path for the list of drives ("This PC").
const COMPUTER := ""

const KINDS := {
	"image": ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "tga", "ico", "heic", "tif", "tiff"],
	"music": ["mp3", "wav", "ogg", "flac", "m4a", "aac", "opus", "mid"],
}


static func is_windows() -> bool:
	return OS.get_name() == "Windows"


static func home() -> String:
	var h := OS.get_environment("USERPROFILE") if is_windows() else OS.get_environment("HOME")
	if h == "":
		h = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).get_base_dir()
	return clean(h)


static func clean(path: String) -> String:
	var p := path.replace("\\", "/").simplify_path()
	if p.length() == 2 and p[1] == ":":
		p += "/"
	return p


## A drive, or a shared folder on another computer.
static func is_root(path: String) -> bool:
	return path == "/" or (path.length() == 3 and path[1] == ":") or is_share(path)


## A place on another computer, written //server/share/folder. Windows only:
## elsewhere such shares are mounted and look like any other folder.
static func is_network(path: String) -> bool:
	return is_windows() and path.begins_with("//") and path.length() > 2


## //server: the computer itself, which lists its shared folders.
static func is_server(path: String) -> bool:
	return is_network(path) and path.count("/") == 2


## //server/share: a shared folder, the top of what can be opened there.
static func is_share(path: String) -> bool:
	return is_network(path) and path.count("/") == 3


## A list rather than a folder: nothing can be put there or changed there.
static func is_virtual(path: String) -> bool:
	return path == COMPUTER or is_server(path)


## Parent folder; a Windows drive root goes up to the drive list.
static func parent(path: String) -> String:
	if path == COMPUTER:
		return COMPUTER
	if is_server(path):
		return COMPUTER
	if is_share(path):
		return path.get_base_dir()
	if is_root(path):
		return COMPUTER if is_windows() else path
	return clean(path.get_base_dir())


static func has_parent(path: String) -> bool:
	return path != COMPUTER and parent(path) != path


static func title(path: String) -> String:
	if path == COMPUTER:
		return "This PC"
	if is_server(path):
		return path.substr(2)
	if is_share(path):
		return "%s (%s)" % [path.get_file(), path.get_base_dir().substr(2)]
	if is_root(path):
		return "Local Disk (%s)" % path.left(2) if is_windows() else "Computer"
	return path.get_file()


## Breadcrumb segments as [label, path] pairs, root first.
static func crumbs(path: String) -> Array:
	var out := []
	if is_windows():
		out.append(["This PC", COMPUTER])
		if path == COMPUTER:
			return out
	var p := path
	var tail := []
	while not is_root(p) and not is_server(p) and p != "":
		tail.push_front([p.get_file(), p])
		var up := clean(p.get_base_dir())
		if up == p:
			break
		p = up
	if is_network(p):
		var server := p if is_server(p) else p.get_base_dir()
		out.append([server.substr(2), server])
		if is_share(p):
			out.append([p.get_file(), p])
	else:
		out.append([p.left(2) if is_windows() else "/", p])
	out.append_array(tail)
	return out


## Sidebar places as [label, glyph, colour hex, path].
static func places() -> Array:
	var out := [["Home", "home", "d9822b", home()]]
	var dirs := [
		["Desktop", "desktop", "1aa0e8", OS.SYSTEM_DIR_DESKTOP], ["Documents", "file", "7a8aa8", OS.SYSTEM_DIR_DOCUMENTS],
		["Downloads", "download", "2aa876", OS.SYSTEM_DIR_DOWNLOADS], ["Pictures", "image", "1aa0e8", OS.SYSTEM_DIR_PICTURES],
		["Music", "music", "e0524d", OS.SYSTEM_DIR_MUSIC], ["Videos", "display", "8a5ad6", OS.SYSTEM_DIR_MOVIES],
	]
	for d in dirs:
		var p := clean(OS.get_system_dir(d[3]))
		if p != "" and DirAccess.dir_exists_absolute(p):
			out.append([d[0], d[1], d[2], p])
	return out


static func drives() -> Array:
	var out := []
	if is_windows():
		for i in DirAccess.get_drive_count():
			var d := DirAccess.get_drive_name(i)
			if d != "":
				out.append(["Local Disk (%s)" % d.left(2), "display", "8a8a8a", clean(d)])
	else:
		out.append(["Computer", "display", "8a8a8a", "/"])
	return out


## Entries of a folder: {name, path, dir, size, mtime, glyph, hidden}.
## Returns null when the folder cannot be read.
static func list(path: String, show_hidden: bool) -> Variant:
	var out := []
	if path == COMPUTER:
		for d in drives():
			out.append({"name": d[0], "path": d[3], "dir": true, "size": 0, "mtime": 0, "glyph": "display", "hidden": false, "drive": true})
		return out
	if is_server(path):
		return shares(path, show_hidden)
	var dir := DirAccess.open(path)
	if dir == null:
		return null
	dir.include_hidden = true
	dir.include_navigational = false
	for is_dir in [true, false]:
		var names := dir.get_directories() if is_dir else dir.get_files()
		for n in names:
			var full := path.path_join(n)
			var hidden := n.begins_with(".") or (is_windows() and FileAccess.get_hidden_attribute(full))
			if hidden and not show_hidden:
				continue
			var e := {"name": n, "path": full, "dir": is_dir, "size": 0, "mtime": FileAccess.get_modified_time(full), "glyph": "folder", "hidden": hidden}
			if not is_dir:
				e.size = FileAccess.get_size(full)
				e.glyph = "file"
				var ext := n.get_extension().to_lower()
				for kind in KINDS:
					if ext in KINDS[kind]:
						e.glyph = kind
			out.append(e)
	return out


## The shared folders of //server, as entries, or null if it can't be asked.
## Windows has no call for this that Godot exposes, so `net view` is asked.
## Its output is a table whose first column is the name; the words in it are
## in the system's language, so only the layout is relied on.
static func shares(server: String, show_hidden: bool) -> Variant:
	var output := []
	if OS.execute("net", ["view", server.replace("/", "\\"), "/all"], output, false) != 0 or output.is_empty():
		return null
	var out := []
	var lines: Array = []
	for line in String(output[0]).replace("\r", "").split("\n"):
		if line.strip_edges() != "":
			lines.append(line)
	# The last line is the closing remark, not a row.
	lines.pop_back()
	var column := -1
	for i in lines.size():
		var line: String = lines[i]
		if line.begins_with("-----") and i > 0:
			# The header above the rule says where the second column starts.
			var header: String = lines[i - 1]
			column = header.find("  ")
			while column >= 0 and column < header.length() and header[column] == " ":
				column += 1
			continue
		if column < 1:
			continue
		if line.length() <= column or line[column - 1] != " " or line[column] == " ":
			break
		var name := line.left(column).strip_edges()
		var type := line.substr(column).get_slice(" ", 0)
		# Hidden shares end in $; IPC$ and printers are not folders.
		var hidden := name.ends_with("$")
		if name == "" or type in ["IPC", "Print"] or (hidden and not show_hidden):
			continue
		out.append({"name": name, "path": server.path_join(name), "dir": true, "size": 0, "mtime": 0, "glyph": "display", "hidden": hidden, "drive": true})
	return out


static func sort(entries: Array, column: int, ascending: bool, win: bool) -> void:
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.dir != b.dir:
			return a.dir
		var c := 0
		match column:
			1: c = signi(a.mtime - b.mtime)
			2: c = kind(a, win).naturalnocasecmp_to(kind(b, win))
			3: c = signi(a.size - b.size)
		if c == 0:
			c = a.name.naturalnocasecmp_to(b.name)
			if column != 0:
				return c < 0
		return c < 0 if ascending else c > 0)


static func kind(e: Dictionary, win: bool) -> String:
	if e.get("drive", false):
		if is_network(e.path):
			return "Shared folder"
		return "Local Disk" if win else "Volume"
	if e.dir:
		return "File folder" if win else "Folder"
	var ext: String = e.name.get_extension().to_upper()
	if ext == "":
		return "File" if win else "Document"
	return ext + (" File" if win else " file")


static func size_text(e: Dictionary, win: bool) -> String:
	if e.dir:
		return "" if win else "--"
	return bytes(e.size, win)


static func bytes(n: int, win: bool) -> String:
	if win:
		# Explorer shows whole kilobytes with thousands separators.
		var kb := str(maxi(1, int(ceil(n / 1024.0)))) if n > 0 else "0"
		var out := ""
		while kb.length() > 3:
			out = "," + kb.right(3) + out
			kb = kb.left(kb.length() - 3)
		return kb + out + " KB"
	if n < 1000:
		return "%d bytes" % n
	var units := ["KB", "MB", "GB", "TB"]
	var v := n / 1000.0
	var i := 0
	while v >= 1000.0 and i < units.size() - 1:
		v /= 1000.0
		i += 1
	return ("%d %s" if v >= 100.0 or i == 0 else "%.1f %s") % [v, units[i]]


static func date_text(unix: int, win: bool) -> String:
	if unix <= 0:
		return ""
	var local := unix + int(Time.get_time_zone_from_system().bias) * 60
	var d := Time.get_datetime_dict_from_unix_time(local)
	if win:
		return "%02d/%02d/%d %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d at %02d:%02d" % [d.day, months[d.month - 1], d.year, d.hour, d.minute]


static func exists(path: String) -> bool:
	return DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path)


## A name that does not exist yet in `path`: "Report (2).txt", or
## "Report - Copy.txt" when `copy` is set.
static func free_name(path: String, base: String, copy: bool = false) -> String:
	if not exists(path.path_join(base)):
		return base
	var stem := base
	var ext := ""
	if not DirAccess.dir_exists_absolute(path.path_join(base)) and base.get_extension() != "" and not base.begins_with("."):
		stem = base.get_basename()
		ext = "." + base.get_extension()
	if copy:
		stem += " - Copy"
		if not exists(path.path_join(stem + ext)):
			return stem + ext
	var i := 2
	while exists(path.path_join("%s (%d)%s" % [stem, i, ext])):
		i += 1
	return "%s (%d)%s" % [stem, i, ext]


const TEXT_EXTENSIONS := ["txt", "md", "gd", "json", "cfg", "ini", "log", "csv", "xml", "yml", "yaml", "toml", "py", "js", "ts", "html", "css", "c", "h", "cpp", "cs", "rs", "go", "sh", "bat", "ps1", "tres", "tscn", "godot", "import", "gdshader", "gitignore", "gitattributes", "editorconfig"]


static func is_text(e: Dictionary) -> bool:
	var name: String = e.name
	var ext := name.get_extension().to_lower()
	if ext == "" and name.begins_with("."):
		ext = name.substr(1).to_lower()
	return not e.dir and (ext in TEXT_EXTENSIONS or name in ["LICENSE", "README", "Makefile"])


## The start of a text file, for previews.
static func read_head(path: String, max_bytes: int = 6000) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_buffer(mini(max_bytes, f.get_length())).get_string_from_utf8()
	return text


## One entry dictionary for a path, as `list` would return it.
static func entry(path: String) -> Dictionary:
	var is_dir := DirAccess.dir_exists_absolute(path)
	var n := path.get_file()
	var e := {"name": n, "path": path, "dir": is_dir, "size": 0, "mtime": FileAccess.get_modified_time(path), "glyph": "folder", "hidden": n.begins_with(".")}
	if not is_dir:
		e.size = FileAccess.get_size(path)
		e.glyph = "file"
		var ext := n.get_extension().to_lower()
		for kind in KINDS:
			if ext in KINDS[kind]:
				e.glyph = kind
	return e


## Names under `root` containing `query`, as entries whose name is the path
## relative to `root`. Stops at `limit` or when `stop` returns true.
static func search(root: String, query: String, show_hidden: bool, limit: int, stop: Callable) -> Array:
	var out := []
	var stack := [root]
	while not stack.is_empty() and out.size() < limit:
		if stop.call():
			break
		var dir_path: String = stack.pop_back()
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		d.include_hidden = show_hidden
		for sub in d.get_directories():
			var p := dir_path.path_join(sub)
			if not show_hidden and sub.begins_with("."):
				continue
			stack.append(p)
			if sub.containsn(query):
				var e := entry(p)
				e["rel"] = p.trim_prefix(root).trim_prefix("/")
				out.append(e)
		for f in d.get_files():
			if not show_hidden and f.begins_with("."):
				continue
			if f.containsn(query):
				var e := entry(dir_path.path_join(f))
				e["rel"] = String(e.path).trim_prefix(root).trim_prefix("/")
				out.append(e)
				if out.size() >= limit:
					break
	return out


static func free_space(path: String) -> String:
	if path == COMPUTER:
		return ""
	var d := DirAccess.open(path)
	if d == null:
		return ""
	var left := d.get_space_left()
	return bytes(left, false) + " free" if left > 0 else ""


static func valid_name(name: String) -> bool:
	if name == "" or name == "." or name == "..":
		return false
	for ch in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
		if ch in name:
			return false
	return true


## Names of the folders inside `path`, sorted as the file list sorts them.
static func subfolders(path: String, show_hidden: bool) -> PackedStringArray:
	var d := DirAccess.open(path)
	if d == null:
		return PackedStringArray()
	d.include_hidden = show_hidden
	var names := Array(d.get_directories())
	if not show_hidden:
		names = names.filter(func(n: String) -> bool: return not n.begins_with("."))
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return PackedStringArray(names)


static func has_subfolders(path: String, show_hidden: bool) -> bool:
	return not subfolders(path, show_hidden).is_empty()


## True for a folder with nothing in it, or a file with nothing in it.
static func is_blank(path: String) -> bool:
	if DirAccess.dir_exists_absolute(path):
		var d := DirAccess.open(path)
		if d == null:
			return false
		d.include_hidden = true
		return d.get_files().is_empty() and d.get_directories().is_empty()
	return FileAccess.file_exists(path) and FileAccess.get_size(path) == 0
