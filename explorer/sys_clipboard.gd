extends RefCounted
## Copied and cut files on the system clipboard, so that they can be pasted in
## other programs and theirs can be pasted here. Windows only: Godot has no
## call for files on the clipboard, so this asks PowerShell, one request at a
## time on a background thread.

## The clipboard was read: the files on it, and whether they were cut.
signal changed(paths: PackedStringArray, cut: bool)

const FS := preload("res://explorer/fs.gd")
## Windows refuses a command line much longer than this.
const MAX_COMMAND := 30000
const HEAD := "Add-Type -AssemblyName System.Windows.Forms\n"
const READ := """$o = [System.Windows.Forms.Clipboard]::GetDataObject()
if ($o -ne $null -and $o.GetDataPresent('FileDrop')) {
	$e = 'copy'
	$s = $o.GetData('Preferred DropEffect')
	if ($s -ne $null) {
		$b = New-Object byte[] 4
		[void]$s.Read($b, 0, 4)
		if (($b[0] -band 2) -ne 0) { $e = 'cut' }
	}
	Write-Output $e
	foreach ($f in $o.GetData('FileDrop')) {
		Write-Output ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($f)))
	}
}
"""
const WRITE := """$c = New-Object System.Collections.Specialized.StringCollection
foreach ($b in @(%s)) {
	[void]$c.Add([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b)))
}
$d = New-Object System.Windows.Forms.DataObject
$d.SetFileDropList($c)
$d.SetData('Preferred DropEffect', (New-Object System.IO.MemoryStream(,[byte[]](%d,0,0,0))))
[System.Windows.Forms.Clipboard]::SetDataObject($d, $true)
"""
const CLEAR := "[System.Windows.Forms.Clipboard]::Clear()\n"

var _thread: Thread
var _pending := false
var _reading := false
var _paths := PackedStringArray()
var _cut := false


static func available() -> bool:
	return FS.is_windows() and DisplayServer.get_name() != "headless"


## Puts files on the clipboard. Returns false when there are too many to pass.
func set_files(paths: PackedStringArray, cut: bool) -> bool:
	var coded := PackedStringArray()
	for p in paths:
		coded.append("'%s'" % Marshalls.utf8_to_base64(p.replace("/", "\\")))
	# Explorer marks a copy as "copy or link" (5) and a cut as "move" (2).
	return _run(WRITE % [",".join(coded), 2 if cut else 5], false)


## Reads the clipboard; `changed` follows.
func read() -> void:
	# Several windows may ask at once; one answer serves them all.
	if _reading and _thread and _thread.is_alive():
		return
	_run(READ, true)


func clear() -> void:
	_run(CLEAR, false)


## Blocks until the request in flight is done, and delivers what it read.
func wait() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_deliver()


func _run(script: String, reading: bool) -> bool:
	var command := Marshalls.raw_to_base64((HEAD + script).to_utf16_buffer())
	if command.length() > MAX_COMMAND:
		return false
	wait()
	_reading = reading
	_thread = Thread.new()
	_thread.start(_work.bind(command, reading))
	return true


func _work(command: String, reading: bool) -> void:
	var out := []
	OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-STA", "-EncodedCommand", command], out)
	if not reading:
		return
	var lines: PackedStringArray = "".join(out).replace("\r", "").split("\n", false)
	var paths := PackedStringArray()
	for i in range(1, lines.size()):
		paths.append(FS.clean(Marshalls.base64_to_utf8(lines[i])))
	_paths = paths
	_cut = not lines.is_empty() and lines[0] == "cut"
	_pending = true
	_deliver.call_deferred()


func _deliver() -> void:
	if _pending:
		_pending = false
		changed.emit(_paths, _cut)
