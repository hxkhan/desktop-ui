extends SceneTree
## Checks that every window's title bar moves the window from every part that
## isn't a control. Each window is shown in both layouts and the top of it is
## swept point by point: a point on nothing usable must move the window.
##
##     godot --path . --script tools/test_title_bar.gd [-- --theme=<id>]
##
## Needs a window (not --headless) and, for the window's own frame, Windows.

const Frame := preload("res://addons/desktop_ui/native/window_chrome.gd")
const Look := preload("res://apps/look.gd")
const Stage := preload("res://showcase/stage.gd")

var passed := 0
var failed := 0


func check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("PASS  " + what)
	else:
		failed += 1
		print("FAIL  " + what + ("  " + detail if detail != "" else ""))


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var theme_id := "fluent_light"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--theme="):
			theme_id = a.trim_prefix("--theme=")
	Look.persist = false
	Look._started = true
	Look.set_theme_id(theme_id)
	root.size = Vector2i(1000, 680)
	await frames(3)
	if not Frame.wanted():
		print("SKIP  this system draws the window's frame; nothing to check")
		quit(0)
		return

	for layout in ["win", "mac"]:
		Look.win = layout == "win"
		for app in ["editor", "settings", "calculator"]:
			var node: Control = load("res://apps/%s/%s.gd" % [app, app]).new()
			node.hosted = true
			root.add_child(node)
			await frames(8)
			await sweep("%s, %s layout" % [app, layout], node._frame)
			node.queue_free()
			await frames(3)
		var ex: Control = load("res://explorer/explorer.tscn").instantiate()
		ex._use_prefs = false
		ex._use_system_clipboard = false
		ex._theme_id = theme_id
		ex._win = layout == "win"
		root.add_child(ex)
		await frames(10)
		await sweep("explorer, %s layout" % layout, ex._chrome)
		ex.queue_free()
		await frames(3)
		for screen in Stage.SCREENS.size():
			var stage := Stage.new()
			stage.win = layout == "win"
			stage.screen_index = screen
			root.add_child(stage)
			await frames(8)
			await sweep("showcase %s, %s layout" % [Stage.SCREENS[screen].id, layout], stage._frame)
			stage.queue_free()
			await frames(3)

	# Dropped into a window that knows nothing of frames.
	for kind in [TitleBar.Buttons.WINDOWS, TitleBar.Buttons.MAC]:
		root.remove_meta(Frame.META)
		var page := VBoxContainer.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var bar := TitleBar.new()
		bar.buttons = kind
		bar.title = "Dropped in"
		var button := Button.new()
		button.text = "Button"
		var field := LineEdit.new()
		field.custom_minimum_size = Vector2(160, 0)
		bar.add_child(button)
		bar.add_child(field)
		page.add_child(bar.padded(10, 6, 0 if kind == TitleBar.Buttons.WINDOWS else 10, 6))
		var rest := Panel.new()
		rest.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.add_child(rest)
		root.add_child(page)
		await frames(8)
		var name := "a bare title bar, %s buttons" % ("Windows" if kind == TitleBar.Buttons.WINDOWS else "macOS")
		check(name + ": the window got a frame of its own", bar.frame != null and bar.frame.is_inside_tree() and root.borderless)
		if bar.frame:
			await sweep(name, bar.frame)
			hover(button.get_global_rect().get_center())
			check(name + ": a button in it is still a button", not bar.frame.moves_window(button.get_global_rect().get_center()))
			hover(field.get_global_rect().get_center())
			check(name + ": a field in it is still a field", not bar.frame.moves_window(field.get_global_rect().get_center()))
			hover(rest.get_global_rect().get_center())
			check(name + ": below the bar nothing moves the window", not bar.frame.moves_window(rest.get_global_rect().get_center()))
			bar.frame.queue_free()
		page.queue_free()
		await frames(3)

	# The example: a scene made in the editor, with a TitleBar node in it.
	root.remove_meta(Frame.META)
	var example: Control = load("res://examples/minimal/minimal.tscn").instantiate()
	root.add_child(example)
	await frames(8)
	var node: TitleBar = example.get_node("Rows/Bar/TitleBar")
	check("the example scene: the window got a frame of its own", node.frame != null and node.frame.is_inside_tree())
	if node.frame:
		await sweep("the example scene", node.frame)
		var dark: Button = example.get_node("Rows/Bar/TitleBar/Dark")
		dark.button_pressed = true
		await frames(2)
		check("the example scene: its switch changes the theme", example.theme.resource_path.ends_with("fluent_dark.tres"))
		node.buttons = TitleBar.Buttons.MAC
		await frames(4)
		await sweep("the example scene, changed to macOS buttons while shown", node.frame)
		node.frame.queue_free()
	example.queue_free()
	await frames(3)

	# The macOS-style example: two title bars in one window.
	root.remove_meta(Frame.META)
	var mac: Control = load("res://examples/sidebar/sidebar.tscn").instantiate()
	root.add_child(mac)
	await frames(8)
	var lights: TitleBar = mac.get_node("Columns/Side/Rows/Bar/WindowButtons")
	var toolbar: TitleBar = mac.get_node("Columns/Main/Rows/Bar/Toolbar")
	check("the sidebar example: both bars share the window's one frame", lights.frame != null and lights.frame == toolbar.frame)
	if lights.frame:
		await sweep("the sidebar example", lights.frame)
		var plus: Button = toolbar.get_node("Actions/Row/Plus")
		check("the sidebar example: toolbar buttons have the theme's icons", plus.icon != null)
		hover(plus.get_global_rect().get_center())
		check("the sidebar example: a toolbar button is still a button", not lights.frame.moves_window(plus.get_global_rect().get_center()))
		var gap: Vector2 = toolbar.get_node("Actions").get_global_rect().position + Vector2(-30, 8)
		hover(gap)
		check("the sidebar example: the title beside the buttons moves the window", lights.frame.moves_window(gap))
		lights.frame.queue_free()
	mac.queue_free()
	await frames(3)

	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func hover(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)


## A control made to be used, judged here apart from the frame's own rule.
func usable(c: Control) -> bool:
	if c == null:
		return false
	return c is BaseButton or c is LineEdit or c is TextEdit or c is TabBar or c is Range or c is Tree or c is ItemList or c is MenuBar \
		or c.has_method("_gui_input") or not c.gui_input.get_connections().is_empty()


func sweep(name: String, frame: Node) -> void:
	if frame == null:
		check(name + ": has a frame", false)
		return
	var bottom: float = frame.bar_drag
	for bar: Variant in frame._bars:
		if is_instance_valid(bar) and bar.is_visible_in_tree():
			bottom = maxf(bottom, bar.get_global_rect().end.y)
	check(name + ": has a title bar", bottom >= 24, "bottom %s" % bottom)
	var points := 0
	var moving := 0
	var dead := {}
	var y := 7.0
	while y < bottom - 1:
		var x := 8.0
		while x < root.size.x - 8:
			var at := Vector2(x, y)
			hover(at)
			var under := root.gui_get_hovered_control()
			points += 1
			# Only where a title bar is: beside one (a sidebar under the
			# window buttons, say) is the window's own business.
			var in_bar: bool = y <= frame.bar_drag
			for bar: Variant in frame._bars:
				if is_instance_valid(bar) and bar.is_visible_in_tree() and bar.get_global_rect().has_point(at):
					in_bar = true
			if under is Frame.DragArea or frame.moves_window(at):
				moving += 1
			elif in_bar and not usable(under):
				var what := "nothing" if under == null else "%s (%s)" % [under.get_class(), root.get_path_to(under)]
				dead[what] = dead.get(what, 0) + 1
			x += 9.0
		y += 5.0
	await frames(1)
	check(name + ": every empty part of the bar moves the window", dead.is_empty(), "%d of %d points moved it; dead: %s" % [moving, points, dead])
	check(name + ": and a good part of it is empty", moving > points / 12, "%d of %d" % [moving, points])
