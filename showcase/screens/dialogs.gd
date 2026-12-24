extends RefCounted
## Menus, alerts, sheets and real embedded windows.

const UI := preload("res://showcase/ui.gd")


static func build(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var popup: String = ctx.popup
	var menubar := MenuBar.new()
	menubar.flat = true
	for m in ["File", "Edit", "View", "Window", "Help"]:
		var pm := PopupMenu.new()
		pm.name = m
		_fill_menu(pm, ctx)
		menubar.add_child(pm)

	var context := PopupMenu.new()
	_fill_menu(context, ctx)

	var window := Window.new()
	window.title = "Inspector"
	window.size = Vector2i(270, 250)
	window.unresizable = false
	window.visible = false
	window.transparent = true
	window.add_child(_inspector())
	window.size = Vector2i(270, 218)
	window.close_requested.connect(window.hide)

	var alert := ConfirmationDialog.new()
	alert.transparent = true
	alert.title = UI.os(ctx, "Empty the Trash?", "Empty Recycle Bin")
	alert.dialog_text = UI.os(ctx, "You can't undo this action.", "Permanently delete all 12 items?")
	alert.ok_button_text = UI.os(ctx, "Empty Trash", "Yes")
	alert.cancel_button_text = UI.os(ctx, "Cancel", "No")
	alert.get_ok_button().theme_type_variation = "PrimaryButton"

	var files := FileDialog.new()
	files.transparent = true
	files.use_native_dialog = false
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.size = Vector2i(760, 480)
	files.transparent = true
	alert.transparent = true

	var picker := PopupPanel.new()
	picker.transparent = true
	picker.add_child(ColorPicker.new())
	var open_picker := UI.button("Show Colour Picker")

	var open_menu := UI.button("Show Context Menu")
	var open_window := UI.button("Show Inspector Window")
	var open_alert := UI.button(UI.os(ctx, "Show Confirmation…", "Show Confirmation"))
	var open_files := UI.button(UI.os(ctx, "Open File…", "Open File"))
	var launchers := UI.vbox([UI.label("Real popups", "SectionLabel"), open_menu, open_window, open_alert, open_files, open_picker], 8)
	launchers.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var shown := [_win_dialog(), _win_form()] if ctx.win else [_alert_card(theme), _sheet_card(theme)]
	var cards := UI.hbox(shown + [launchers], 28)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for c in cards.get_children():
		c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var root := UI.vbox([
		UI.margin(menubar, 12 if ctx.win else 84, 2 if ctx.win else 12, 14, 6),
		HSeparator.new(),
		UI.margin(cards, 28, 28, 28, 28),
	], 0)
	for p in [context, window, alert, files, picker]:
		root.add_child(p)

	var show_window := func() -> void:
		var origin := Vector2i(root.get_screen_position()) + Vector2i(int(root.size.x / 2.0) - (430 if ctx.win else 135), int(root.size.y) - 264)
		window.position = origin
		window.show()
	var show_menu := func() -> void:
		var at := Vector2i(open_menu.get_screen_position()) + Vector2i(0, int(open_menu.size.y) + 6)
		context.popup(Rect2i(at, Vector2i.ZERO))
	open_menu.pressed.connect(show_menu)
	open_window.pressed.connect(show_window)
	open_alert.pressed.connect(func() -> void: alert.popup_centered())
	open_files.pressed.connect(func() -> void: files.popup_centered())
	open_picker.pressed.connect(func() -> void: picker.popup_centered())

	if popup != "":
		var auto := func() -> void:
			await root.get_tree().process_frame
			await root.get_tree().process_frame
			if popup == "files":
				files.popup_centered()
			elif popup == "color":
				picker.popup_centered()
			elif popup == "alert":
				alert.popup_centered()
			else:
				show_window.call()
				show_menu.call()
				context.set_focused_item(1)
		root.ready.connect(auto)
	return UI.panel("ContentPanel", root)


static func _fill_menu(pm: PopupMenu, ctx: Dictionary) -> void:
	var theme: Theme = ctx.theme
	pm.add_icon_item(UI.icon(theme, "file", "IconsSecondary"), UI.os(ctx, "New Document", "New"))
	pm.add_icon_item(UI.icon(theme, "folder", "IconsSecondary"), UI.os(ctx, "Open…", "Open"))
	pm.set_item_accelerator(0, KEY_MASK_CMD_OR_CTRL | KEY_N)
	pm.set_item_accelerator(1, KEY_MASK_CMD_OR_CTRL | KEY_O)
	var recent := PopupMenu.new()
	recent.add_item(UI.os(ctx, "Budget 2027.numbers", "Budget 2027.xlsx"))
	recent.add_item(UI.os(ctx, "Roadmap.key", "Roadmap.pptx"))
	pm.add_submenu_node_item(UI.os(ctx, "Open Recent", "Open recent"), recent)
	pm.add_separator()
	pm.add_check_item(UI.os(ctx, "Show Sidebar", "Navigation pane"))
	pm.set_item_checked(pm.item_count - 1, true)
	pm.add_check_item(UI.os(ctx, "Show Path Bar", "Details pane"))
	pm.add_separator(UI.os(ctx, "Sort By", "Sort by"))
	pm.add_radio_check_item("Name")
	pm.set_item_checked(pm.item_count - 1, true)
	pm.add_radio_check_item(UI.os(ctx, "Date Modified", "Date modified"))
	pm.add_separator()
	pm.add_item(UI.os(ctx, "Move to Trash", "Delete"))
	pm.set_item_disabled(pm.item_count - 1, true)


static func _alert_card(theme: Theme) -> Control:
	var title := UI.label("Save changes to “Roadmap”?", "SectionLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var text := UI.label("Your changes will be lost if you don't save them.", "SecondaryLabel")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var icon := UI.icon_rect(UI.tile("pencil", theme.get_color("font_color", "LinkButton"), 56))
	var buttons := UI.vbox([UI.button("Save", "PrimaryButton"), UI.button("Don't Save", "DangerButton"), UI.button("Cancel")], 8)
	var v := UI.vbox([icon, UI.spacer(Vector2(0, 2)), title, text, UI.spacer(Vector2(0, 6)), buttons], 6)
	var card := UI.panel("CardPanel", UI.margin(v, 8, 10, 8, 4))
	card.custom_minimum_size = Vector2(270, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return card


static func _sheet_card(theme: Theme) -> Control:
	var name := LineEdit.new()
	name.text = "Johnny Appleseed"
	var mail := LineEdit.new()
	mail.placeholder_text = "name@example.com"
	var notify := CheckBox.new()
	notify.text = "Send an invitation email"
	notify.button_pressed = true
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for pair in [["Name", name], ["Email", mail], ["Role", UI.option(["Viewer", "Editor", "Owner"], 1)], ["", notify]]:
		var l := UI.label(pair[0], "SecondaryLabel")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(l)
		grid.add_child(UI.expand(pair[1]))
	var buttons := UI.hbox([UI.spacer(), UI.button("Cancel"), UI.button("Add Person", "PrimaryButton")], 8)
	var v := UI.vbox([UI.label("Add a collaborator", "HeaderSmall"), UI.label("They will get access to every file in this folder.", "SecondaryLabel"), UI.spacer(Vector2(0, 4)), grid, UI.spacer(Vector2(0, 8)), buttons], 6)
	var card := UI.panel("CardPanel", UI.margin(v, 10, 8, 10, 6))
	card.custom_minimum_size = Vector2(380, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return card


# --- Windows: left-aligned content dialog with a row of equal-width buttons ---

static func _win_dialog() -> Control:
	var text := UI.label("Your changes will be lost if you don't save them.")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buttons := UI.hbox([
		UI.expand(UI.button("Save", "PrimaryButton")), UI.expand(UI.button("Don't save")), UI.expand(UI.button("Cancel")),
	], 8)
	var v := UI.vbox([UI.label("Save your work?", "HeaderSmall"), text, UI.spacer(Vector2(0, 14)), buttons], 10)
	var card := UI.panel("CardPanel", UI.margin(v, 12, 10, 12, 10))
	card.custom_minimum_size = Vector2(360, 0)
	return card


## Windows forms stack each label above its field.
static func _win_form() -> Control:
	var name := LineEdit.new()
	name.text = "Johnny Appleseed"
	var mail := LineEdit.new()
	mail.placeholder_text = "name@example.com"
	var notify := CheckBox.new()
	notify.text = "Send an invitation email"
	notify.button_pressed = true
	var add := UI.button("Add person", "PrimaryButton")
	add.custom_minimum_size = Vector2(110, 0)
	var cancel := UI.button("Cancel")
	cancel.custom_minimum_size = Vector2(110, 0)
	var v := UI.vbox([
		UI.label("Add a collaborator", "HeaderSmall"),
		UI.label("They will get access to every file in this folder.", "SecondaryLabel"),
		UI.spacer(Vector2(0, 4)),
		UI.vbox([UI.label("Name"), name], 4),
		UI.vbox([UI.label("Email"), mail], 4),
		UI.vbox([UI.label("Role"), UI.option(["Viewer", "Editor", "Owner"], 1)], 4),
		notify,
		UI.spacer(Vector2(0, 8)),
		UI.hbox([UI.spacer(), add, cancel], 8),
	], 10)
	var card := UI.panel("CardPanel", UI.margin(v, 12, 10, 12, 10))
	card.custom_minimum_size = Vector2(360, 0)
	return card


static func _inspector() -> Control:
	var opacity := HSlider.new()
	opacity.value = 65
	var lock := CheckButton.new()
	lock.text = "Lock position"
	lock.button_pressed = true
	var v := UI.vbox([
		UI.label("Opacity", "SecondaryLabel"), opacity,
		UI.label("Blend mode", "SecondaryLabel"), UI.option(["Normal", "Multiply", "Screen"]),
		lock,
		UI.hbox([UI.spacer(), UI.button("Reset"), UI.button("Apply", "PrimaryButton")]),
	], 8)
	var body := UI.panel("WindowBody", v)
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	return body
