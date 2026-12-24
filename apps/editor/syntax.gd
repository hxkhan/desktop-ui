extends RefCounted
## Colours for the code the editor shows: which language a file is in, by its
## name, and a highlighter for it in colours that suit the theme.

const C_WORDS := "if else for while do switch case default break continue return goto try catch finally throw new delete this super class struct enum union interface extends implements public private protected static const final abstract virtual override import export from package namespace using typedef sizeof typeof instanceof in of as is async await yield function var let fn func def impl trait pub mut match use mod type where defer go chan select range map"
const C_TYPES := "int long short char float double bool boolean void unsigned signed string String auto null nullptr nil true false undefined None self i8 i16 i32 i64 u8 u16 u32 u64 f32 f64 usize isize byte uint"

## Each language: name, kw (words), types (words), line (comment starts),
## block (comment pairs), strings (quote marks). `prose` leaves numbers and
## names in the text colour.
const LANGS := {
	"gd": {"name": "GDScript",
		"kw": "if elif else for while match when break continue pass return class class_name extends is in as self super signal func static const enum var await yield and or not preload load breakpoint assert",
		"types": "void bool int float String StringName Array Dictionary Vector2 Vector2i Vector3 Vector3i Color Rect2 Rect2i Callable Signal Node Object Variant true false null PI TAU INF NAN",
		"line": ["#"], "strings": ['"', "'"]},
	"py": {"name": "Python",
		"kw": "if elif else for while break continue pass return def class lambda import from as with try except finally raise assert yield global nonlocal del in is and or not async await match case",
		"types": "True False None self int float str bool list dict set tuple bytes object",
		"line": ["#"], "strings": ['"', "'"]},
	"c": {"name": "C-like", "kw": C_WORDS, "types": C_TYPES, "line": ["//"], "block": [["/*", "*/"]], "strings": ['"', "'", "`"]},
	"json": {"name": "JSON", "kw": "", "types": "true false null", "strings": ['"']},
	"sh": {"name": "Shell",
		"kw": "if then else elif fi for while until do done case esac in function return exit local export echo set unset source alias cd param foreach",
		"types": "true false", "line": ["#"], "strings": ['"', "'"]},
	"ini": {"name": "Config", "kw": "", "types": "true false yes no on off null", "line": ["#", ";"], "strings": ['"', "'"]},
	"xml": {"name": "Markup", "kw": "", "types": "", "block": [["<!--", "-->"]], "strings": ['"', "'"], "prose": true},
	"css": {"name": "CSS", "kw": "important media import supports keyframes from to", "types": "", "block": [["/*", "*/"]], "strings": ['"', "'"]},
	"sql": {"name": "SQL",
		"kw": "select from where and or not insert into values update set delete create table alter drop index view join left right inner outer on as group by order having limit offset union distinct null is in like between primary key foreign references default SELECT FROM WHERE AND OR NOT INSERT INTO VALUES UPDATE SET DELETE CREATE TABLE ALTER DROP INDEX VIEW JOIN LEFT RIGHT INNER OUTER ON AS GROUP BY ORDER HAVING LIMIT OFFSET UNION DISTINCT NULL IS IN LIKE BETWEEN PRIMARY KEY FOREIGN REFERENCES DEFAULT",
		"types": "int integer text varchar char real float double boolean date timestamp INT INTEGER TEXT VARCHAR CHAR REAL FLOAT DOUBLE BOOLEAN DATE TIMESTAMP",
		"line": ["--"], "block": [["/*", "*/"]], "strings": ["'", '"']},
	"md": {"name": "Markdown", "kw": "", "types": "", "strings": ["`"], "prose": true},
}
## File extension (or whole name) to language.
const BY_EXT := {
	"gd": "gd", "gdshader": "c", "py": "py", "pyw": "py",
	"c": "c", "h": "c", "cpp": "c", "hpp": "c", "cc": "c", "cs": "c", "java": "c", "kt": "c", "go": "c", "rs": "c",
	"js": "c", "mjs": "c", "ts": "c", "tsx": "c", "jsx": "c", "swift": "c", "php": "c", "dart": "c",
	"json": "json", "sh": "sh", "bash": "sh", "zsh": "sh", "ps1": "sh",
	"ini": "ini", "cfg": "ini", "conf": "ini", "toml": "ini", "yaml": "ini", "yml": "ini", "godot": "ini", "tres": "ini",
	"tscn": "ini", "import": "ini", "env": "ini", "gitignore": "ini", "gitattributes": "ini", "editorconfig": "ini", "properties": "ini",
	"xml": "xml", "html": "xml", "htm": "xml", "svg": "xml", "css": "css", "scss": "css", "sql": "sql",
	"md": "md", "markdown": "md",
}
## Other files that hold text, with nothing to colour.
const PLAIN := ["txt", "log", "csv", "tsv", "bat", "cmd", "lua", "rb", "text", "nfo", "srt", "license", "readme"]

const LIGHT := {"keyword": "a626a4", "type": "b76b01", "string": "3f8f3d", "number": "986801", "function": "3568d4", "comment": "9a9ba1"}
const DARK := {"keyword": "c98be0", "type": "e2b86b", "string": "98c379", "number": "d19a66", "function": "6cb6f5", "comment": "7f848e"}


static func _key(name: String) -> String:
	var ext := name.get_extension().to_lower()
	if ext == "":
		ext = name.to_lower().trim_prefix(".")
	return ext


## Whether a file of this name is one the editor should open.
static func is_text(name: String) -> bool:
	var ext := _key(name.get_file())
	return BY_EXT.has(ext) or ext in PLAIN


## The language's name, or "Plain text".
static func language(name: String) -> String:
	var lang: String = BY_EXT.get(_key(name.get_file()), "")
	return LANGS[lang].name if lang != "" else "Plain text"


## A highlighter for a file of this name, or null for plain text.
static func make(name: String, theme: Theme) -> SyntaxHighlighter:
	var id: String = BY_EXT.get(_key(name.get_file()), "")
	if id == "":
		return null
	var lang: Dictionary = LANGS[id]
	var ink := theme.get_color("font_color", "Label")
	var p: Dictionary = DARK if ink.get_luminance() > 0.5 else LIGHT
	var prose: bool = lang.get("prose", false)
	var h := CodeHighlighter.new()
	h.number_color = ink if prose else Color(p.number)
	h.symbol_color = ink
	h.function_color = ink if prose else Color(p.function)
	h.member_variable_color = ink
	for w in String(lang.get("kw", "")).split(" ", false):
		h.add_keyword_color(w, Color(p.keyword))
	for w in String(lang.get("types", "")).split(" ", false):
		h.add_keyword_color(w, Color(p.type))
	for q in lang.get("strings", []):
		h.add_color_region(q, q, Color(p.string))
	for c in lang.get("line", []):
		h.add_color_region(c, "", Color(p.comment), true)
	for b in lang.get("block", []):
		h.add_color_region(b[0], b[1], Color(p.comment))
	return h
