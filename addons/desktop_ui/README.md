# Desktop UI

Desktop themes for Godot 4: macOS 27, Windows 11, Cupertino, Adwaita and
Material 3, each in light and dark, with a title bar control to go with them.

Copy this folder into a project as `addons/desktop_ui/`. There is no plugin to
enable.

- `themes/`: assign one to a `Control`'s `theme`, or make it the project theme.
- `native/`: the `TitleBar` node. Add it at the top of a window; any empty
  part of it moves the window. On Windows the window gets its own frame.
- `glass/`: `GlassBackdrop.attach(panel)` for real blur behind a panel.
- `fonts/`: Inter, which every theme but Windows 11 is set in (SIL Open Font
  License, `fonts/Inter-OFL.txt`).

Full documentation, the showcase and the apps built with these themes:
https://github.com/hxkhan/desktop-ui
