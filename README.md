# desktop-ui

A showcase of desktop themes for Godot 4. Each theme styles every built-in
control and comes in a light and a dark variant. Four working apps are built
with them: a [file explorer](#file-explorer), a [text editor](#text-editor), a
[calculator](#calculator) and a [settings app](#settings) that restyles all of
them while they run.

**[Try it in your browser](https://hxkhan.github.io/desktop-ui/)**

| Theme | Files | Look |
| --- | --- | --- |
| **macOS 27** | `addons/desktop_ui/themes/macos27_light.tres`, `addons/desktop_ui/themes/macos27_dark.tres` | macOS 27 "Golden Gate": capsule controls, glass toolbar buttons, edge-to-edge sidebar, 13px type |
| **Windows 11** | `addons/desktop_ui/themes/fluent_light.tres`, `addons/desktop_ui/themes/fluent_dark.tres` | Fluent 2 / WinUI 3: Mica window, 4px corners, bordered controls, accent underlines, system Segoe UI font |
| **Cupertino** | `addons/desktop_ui/themes/cupertino_light.tres`, `addons/desktop_ui/themes/cupertino_dark.tres` | The original theme of this project: iOS / iPadOS flavoured controls with white bordered buttons and 8px corners |
| **Adwaita** | `addons/desktop_ui/themes/adwaita_light.tres`, `addons/desktop_ui/themes/adwaita_dark.tres` | GNOME (libadwaita): flat controls filled with a tenth of the text colour, 9px corners, bold button labels, borderless cards |
| **Material 3** | `addons/desktop_ui/themes/material_light.tres`, `addons/desktop_ui/themes/material_dark.tres` | Android / ChromeOS, baseline purple: fully rounded tonal buttons, outlined text fields, underlined tabs, tinted surfaces, at compact density |

![macOS 27 settings](screenshots/macos27_light_settings.png)
![macOS 27 files](screenshots/macos27_light_files.png)
![macOS 27 controls](screenshots/macos27_light_controls.png)
![macOS 27 dark](screenshots/macos27_dark_settings.png)
![macOS 27 states](screenshots/macos27_light_states.png)
![Windows 11 settings](screenshots/fluent_light_settings.png)
![Windows 11 controls](screenshots/fluent_light_controls.png)
![Windows 11 files](screenshots/fluent_light_files.png)
![Windows 11 dark](screenshots/fluent_dark_settings.png)
![Cupertino](screenshots/cupertino_light_controls.png)
![Adwaita controls](screenshots/adwaita_light_controls.png)
![Adwaita files](screenshots/adwaita_light_files.png)
![Adwaita dark](screenshots/adwaita_dark_settings.png)
![Material 3 controls](screenshots/material_light_controls.png)
![Material 3 settings](screenshots/material_light_settings.png)
![Material 3 dark](screenshots/material_dark_dialogs.png)

## Using a theme

Everything a project needs is in one folder, `addons/desktop_ui/`: the themes,
the Inter font they are set in, the title bar and the glass backdrop. Copy
that folder into your project at the same path. There is no plugin to enable.

1. Assign a theme from `addons/desktop_ui/themes/` to a `Control`'s `theme`
   property, or set it as the project theme under
   *Project Settings > GUI > Theme > Custom*.
2. For a window with its own title bar, add a `TitleBar` node at the top (see
   [Title bar](#title-bar)).

Two example windows are made this way, in the editor and with a few lines of
script each:

| Example | What it shows |
| --- | --- |
| `examples/minimal/minimal.tscn` | Windows style: a theme on the root, one `TitleBar` with a search field and a dark-mode switch by the window buttons, a sidebar and a few controls |
| `examples/sidebar/sidebar.tscn` | macOS style: a full-height sidebar with the window buttons above it and a toolbar beside it, each a `TitleBar`, with icons taken from the theme |

Run one with `godot --path . --scene examples/minimal/minimal.tscn`.

Icons are embedded in the themes as SVG, so they stay sharp at any scale.

Besides the built-in controls, the themes define these type variations
(set them through `theme_type_variation`):

| Kind | Variations |
| --- | --- |
| Buttons | `PrimaryButton`, `ToggleButton`, `DangerButton`, `SubtleButton`, `TintButton`, `FlatButton`, `GlassButton` |
| Panels | `WindowFrame`, `WindowPanel`, `WindowBackground`, `WindowBody`, `ContentPanel`, `LayerPanel`, `DetailPanel`, `SidebarPanel`, `ToolbarPanel`, `GroupBox`, `GlassPanel`, `GlassBar`, `SearchBox`, `SegmentedBar`, `CardPanel` |
| Text | `HeaderLarge`, `HeaderMedium`, `HeaderSmall`, `TitleLabel`, `SectionLabel`, `SecondaryLabel`, `CaptionLabel` |
| Inputs | `BareLineEdit`, `SidebarTree`, `SidebarList`, `PlainTree`, `FileTree`, `PlainList` |

Line icons are available from the theme, for example
`theme.get_icon("search", "Icons")`. The same set exists as `IconsSecondary`,
`IconsAccent` and `IconsOnAccent`.

Notes:

- A `TabBar` with the `SegmentedTabs` variation inside a `SegmentedBar` panel gives a segmented control.
- Embedded windows have rounded bottom corners. Set `transparent = true` on a
  `Window` / dialog so its corners are not filled, and give a plain `Window` a
  `WindowBody` panel as background.

### Title bar

A window that draws its own title bar (tabs or a toolbar where the title
would be) uses one control for it, `TitleBar`
(`addons/desktop_ui/native/title_bar.gd`).

In the editor, add a **TitleBar** node at the top of the window, set its
**Title** and **Buttons** in the inspector and give it your own controls as
children: they sit between the title and the window buttons. The editor shows
the bar with its buttons drawn. Put it inside a `MarginContainer` for space
around it; the margins then belong to the bar.

In code:

```gdscript
var bar := TitleBar.new()
bar.title = "My app"
bar.buttons = TitleBar.Buttons.WINDOWS  # or MAC, or NONE for a plain toolbar
bar.add_child(search_field)
add_child(bar.padded(8, 4, 0, 4))       # or add_child(bar), without margins
```

| Property | What it does |
| --- | --- |
| `title`, `icon` | The window's name and a small picture before it |
| `buttons` | `WINDOWS` (minimise, maximise, close on the right), `MAC` (close, minimise, zoom on the left) or `NONE` |
| `lead` | Space before the first thing in the bar |
| `title_variation` | The title label's theme type, if not the layout's usual one |
| `controls_at_end` | Puts your controls by the window buttons rather than next to the title (Windows layout) |
| `mock` | Draws the title and buttons without acting on a window, for a mock-up |
| `own_frame` | Gives the window a frame of its own if it has none (on by default) |

It behaves the same everywhere it is used:

- A press on any part of the bar that isn't a control you can use moves the
  window: the title, the icon, gaps, labels, the panel behind a group of
  buttons, the margins around it, the empty end of a `MenuBar` or a `TabBar`.
  Buttons, fields and tabs in the bar work as usual.
- A double-click on such a part maximises the window, a right-click opens the
  window menu.
- On Windows the window gets a frame of its own the first time a bar is shown
  in it (`addons/desktop_ui/native/window_chrome.gd`): borderless, with
  resizing from the edges, snapping, the snap layouts over maximise and
  rounded corners, as on a native window. Nothing else has to be set up.
- Where the system draws the window's frame (other systems, a window inside
  the editor) the bar leaves out the title and the window buttons, which the
  system already shows, and keeps your controls.

A toolbar that isn't a `TitleBar` can be given the same behaviour with
`TitleBar.Frame.of(self).add_bar(toolbar)`. `tools/test_title_bar.gd` sweeps
the top of every window in this project, the example included, in both
layouts, and fails on any empty point that doesn't move the window.

### Fonts

Every theme but Windows 11 is set in [Inter](https://rsms.me/inter/),
which is bundled in `fonts/` under the SIL Open Font License (`addons/desktop_ui/fonts/Inter-OFL.txt`).
Apple's own San Francisco is not included: its licence doesn't allow it to be
redistributed or embedded. GNOME's own font, Adwaita Sans, is Inter; Material's
is Roboto, for which Inter stands in. To use another font, change `FONT_REGULAR` and
`FONT_MEDIUM` in `tools/theme_gen/specs.gd` and rebuild the themes.

## Known limits

- **Capsule controls have a fixed corner radius.** Rounded shapes with a
  hairline border are pre-rendered nine-patches, because Godot's flat style
  boxes draw such borders unevenly on curves. A capsule is sized for a
  standard control, so a much taller one becomes a rounded rectangle. Change
  `capsule_h` in the generator if your controls are a different height.
- **Popups on light themes have no border.** Popup panels must be flat style
  boxes, and on a light fill their shadow shows through the border as dark
  specks. Dark themes keep the border.

## Glass

Themes cannot carry shaders, so real blur lives in `addons/desktop_ui/glass/`. Call
`GlassBackdrop.attach(panel)` (from `addons/desktop_ui/glass/glass_backdrop.gd`) on a panel with a
translucent style, such as macOS 27's `SidebarPanel` or any theme's `GlassBar`,
and it blurs what is behind it and follows the panel's size and corner radii.

To see through a window to the scene behind it, build the window from a
`WindowFrame` holding a `SidebarPanel` and a `DetailPanel`, and place a
`BackBufferCopy` (copy mode *Viewport*) between the background and the window.
Without a backdrop the translucent sidebar simply shows the window fill.

## Showcase

Run the project to browse the themes. It starts on the theme for the system
it runs on, in its light or dark mode: Windows 11 on Windows, Adwaita on
Linux, Material 3 on Android and macOS 27 elsewhere (`--theme=<id>` picks
another). There are two independent
selectors, plus the demo screens:

- **Theme**: which `.tres` styles the controls.
- **OS style**: macOS or Windows window chrome and layouts. Settings becomes
  System Settings or Windows Settings, Files becomes Finder or File Explorer,
  and Dialogs switches between macOS alerts and Windows content dialogs.

On Windows the selectors are a small control panel beside the showcase window,
with buttons that open the three apps in the theme and OS style picked there.
Whatever the Settings app then changes, the showcase follows too.

Any theme can be combined with either OS style. The demo screens are: **Controls** (every control), **Settings**, **Files**,
**Dialogs** (menus, alerts, real embedded windows, file and colour pickers) and
**States** (normal / hover / pressed / disabled / focus side by side).

On Windows the showcase is two windows. A small control panel, in the system
title bar and the Windows theme that matches the system's light or dark mode,
holds the selectors. It drives the showcase window, whose frame is the demo
itself: the theme's window with a real title bar and real buttons where the
OS style puts them, which resizes, maximises and snaps like any other window
(`showcase/stage.gd`, using the frame in `addons/desktop_ui/native/window_chrome.gd`). A
wallpaper fills that window behind everything so that glass has something to
blur; it shows only through translucent panels. Closing either window ends
the app.

The Files screen is a mock with fixed contents. The panel's **Open File
Explorer** button opens the real one (below) in a window of its own, in the
theme and OS style chosen in the panel, and it follows the panel when they
change. Opened this way it does not save its settings, and closing it leaves
the showcase running.

The window frame is not part of the themes: a project that uses a `.tres`
gets no title bar from it, and Windows draws this window's corners and
shadow, not the theme. Elsewhere, for captures, and with `--single-window`,
the showcase is one window with the selectors floating over the wallpaper
above a mock window.

Screenshots can be captured from the command line:

```
godot --path . -- --shot-all=<dir>
godot --path . -- --theme=macos27_dark --screen=files --shot=<file.png>
godot --path . -- --theme=macos27_dark --os=win --screen=files --shot=<file.png>
```

Add `--hover=x,y` (and `--click`) to move the pointer over a control first,
`--scale=1.5` for a high-DPI capture, or `--size=900x600` for another window
size.

### Web version

A browser gives the showcase one canvas, so the web build uses a scene of its
own, `showcase/web.tscn`: the control panel sits beside a mock of the theme's
window, both over the wallpaper. The panel is always its natural size. The
window is too where there is room, up to 1280 by 800, and is scaled down to
fit smaller pages. On a narrow page, such as a phone held upright, the panel
becomes a compact bar above the window. It is the main scene of web exports
only (`run/main_scene.web` in `project.godot`); to try it on the desktop:

```
godot --path . res://showcase/web.tscn
```

Below the demo screens the panel lists the apps. The text editor, the
calculator and the settings app run in the page for real, each inside the
mock window (`embedded` in `apps/app.gd`), and Settings restyles the whole
page. The editor opens files through the browser's file picker and saves
them as downloads. Code is set in
[JetBrains Mono](https://github.com/JetBrains/JetBrainsMono)
(`fonts/JetBrainsMono-Regular.ttf`, SIL Open Font License,
`fonts/JetBrainsMono-OFL.txt`), as a browser has no fixed-width system font
to offer.

The file explorer is not offered in the web build, as it needs a real file
system. The Windows 11 themes ask for the system's Segoe UI, which a browser
can't supply, so on the web they are set in
[Selawik](https://github.com/microsoft/Selawik), Microsoft's open stand-in for
it (`fonts/Selawik-*.ttf`, SIL Open Font License, `fonts/Selawik-OFL.txt`).

The page it is served in is `web/shell.html`, which replaces Godot's default
loading screen with one in the showcase's look: a small card with a progress
bar over the wallpaper's colours, light or dark to match the visitor.

To export it yourself, with Godot's web export templates installed:

```
godot --headless --path . --export-release "Web" build/web/index.html
```

Serve `build/web` from a local web server to try it; opening `index.html`
from disk won't work. The export uses the single-threaded build, so it needs
no special server headers.

`.github/workflows/pages.yml` does this on every push to `main` and publishes
the result with GitHub Pages. It needs one setting on GitHub, once: under
Settings, Pages, set the source to "GitHub Actions".

## File explorer

`explorer/` is a working file manager built on the themes: the Files demo
screen, but on the real filesystem.

```
godot --path . res://explorer/explorer.tscn
```

![File Explorer](screenshots/explorer_win.png)
![File Explorer, icons with the preview pane](screenshots/explorer_mac.png)

It starts in your home folder, in the layout and light or dark theme that match
your system, and remembers what you change (theme, layout, view, sorting,
pinned folders) in `user://explorer.cfg`.

| Area | What it does |
| --- | --- |
| Getting around | Back, forward and up (also the mouse side buttons), a clickable breadcrumb, typed paths (Ctrl+L or click the empty part of the address box), network places (`\\server\share`), places, pinned folders and drives in the sidebar, tabs |
| Views | Details list with sortable columns, icon grid with image thumbnails, a preview pane with file facts, pictures and the start of text files, hidden items |
| Search | Filters the folder as you type; turn on *Search subfolders* in the `…` menu to search everything below it |
| Selection | Click, Ctrl+click, Shift+click, Ctrl+A; the status bar totals what is selected |
| File actions | Open, cut, copy, paste, rename, new folder, new text document, move to the bin, delete permanently, undo and redo, compress to a ZIP file and extract one, copy path, show in the system file manager, open a terminal here |
| Drag and drop | Drag onto a folder or a sidebar place to move, hold Ctrl to copy; files dropped from other programs are copied in; on Windows, drag files out to other programs or to another of the explorer's windows |

Tabs work as they do in File Explorer and in a browser. Each keeps its own
folder, history, search, selection and scroll position. Middle-click a folder,
or pick *Open in new tab*, to open it in the background; drag a tab to reorder
it, and it follows the cursor while the others slide aside; middle-click a tab or use its × to close it; right-click a tab for close
others, close to the right, duplicate and move to a new window. Files held
over a tab bring it forward. Closing the last tab closes the window.

In the Windows layout a tab can be pulled out of the strip: drag it up or
down and it becomes a window that follows the cursor. Hold that window over
another window's tabs and it joins them, where it can be placed or pulled out
again. A window with a single tab is dragged whole the same way. Windows share
the clipboard, the undo history, the theme and the pinned folders. The macOS
layout has *Move to new window* in a tab's menu instead.

The app lives in its first window. Closing that one while others are open
moves it to where another window is, with that window's tabs, so what you
see is the window you closed going away.

Copying, moving and deleting run in the background with a progress bar and a
Cancel button. Nothing is ever overwritten: a clashing name becomes
`name (2)`, and a copy beside its original becomes `name - Copy`. Both deletes
ask first. The folder refreshes by itself when another program changes it.

| Key | Action |
| --- | --- |
| Alt+Left / Alt+Right / Alt+Up, Backspace | Back / forward / up |
| Enter, F2, Delete, Shift+Delete | Open, rename, move to bin, delete permanently |
| Ctrl+C / X / V / A | Copy, cut, paste, select all |
| Ctrl+Shift+N | New folder |
| Ctrl+Z, Ctrl+Y, Alt+Enter | Undo, redo, properties |
| Ctrl+T, Ctrl+W | New tab (at Home), close tab |
| Ctrl+Tab, Ctrl+Shift+Tab, Ctrl+1…9 | Next tab, previous tab, tab by position (9 is the last) |
| Ctrl+L, Ctrl+F, F5 | Type a path, search, refresh |

On Windows the explorer draws its own window frame, so the tabs sit in the
title bar as they do in File Explorer (in the macOS layout: working traffic
lights, and the toolbar moves the window). `addons/desktop_ui/native/window_frame.c`, a small
extension taken from Locus, tells Windows where that title bar is, so moving,
snapping, double-click to maximise, the right-click window menu, edge resizing
and the snap layouts over maximise all behave as on a native window. It also
carries a drag of files out of the window. Rebuild
it with `addons/desktop_ui/native/build.ps1` (needs Zig). Without the DLL the explorer falls back
to moving and resizing the window itself; `--native-frame` keeps the system
title bar. Other platforms and the editor's embedded window keep theirs too.

Options after `--`: `--dir=<folder>`, `--theme=<id>`, `--os=mac|win`,
`--view=details|icons`, `--preview`, `--select=<name,name>`, `--no-prefs`,
`--native-frame`,
`--shot=<file.png>`.

Two tests, each taking a new or empty sandbox folder after `--`:
`tools/test_explorer.gd` (headless) checks the file actions, and
`tools/test_explorer_input.gd` (needs a window) drives the explorer with
simulated clicks and key presses. Both create, move and delete files inside
that folder, so never point them at a folder you care about; the input test
refuses a folder that is not empty and stops if it ever finds itself outside it.

Ctrl+Z takes back the last rename, new item, copy, move, compress, extract or
move to the bin, up to 50 steps, and Ctrl+Y (or Ctrl+Shift+Z) does it again.
It never overwrites: if something has taken an item's old place, the item
stays where it is. An undone copy that has contents goes to the bin rather
than being deleted. A move to the bin is undone by finding the item in the
Recycle Bin (on Linux, the trash in the home folder) and moving it back; on
macOS, restore it from the Trash yourself. Deleting permanently is not undone.

*Compress to ZIP file* packs the selection into an archive named after its
first item, and *Extract all* unpacks an archive into a new folder beside it.
Both run in the background. An archive entry that points outside that folder
is left out.

On Windows, type `\\server\share` in the address box to open a shared folder
on another computer; `\\server` lists what that computer shares (hidden
shares show with hidden items). Pin one to keep it in the sidebar. A computer
that is switched off can take a few seconds to say so. Network places and most
removable drives have no Recycle Bin: deleting there warns that it is for
good, and is not undone.

On Windows, a drag of files that leaves the window carries on in other
programs: drop them on the desktop, in a File Explorer window, in an e-mail.
What happens to them is up to where they land (File Explorer moves within a
drive and copies between drives). Dropped on another of the explorer's own
windows they are moved, or copied with Ctrl held. This goes through the native
extension, so it needs the DLL.

Alt+Enter, or *Properties* in a menu, shows an item's type, location, size and
date, adds up a folder's contents in the background, and on Windows and macOS
sets the read-only and hidden attributes.

On Windows, cut and copy go to the system clipboard, so files copied here
paste in File Explorer and the other way round. This runs PowerShell in the
background, so the first paste after copying elsewhere can take a moment.
On other systems the clipboard is the explorer's own.

Each place in the sidebar opens into its folders with the arrow beside it,
read as they are opened. Pinned folders carry a pin mark; right-click any
folder in the tree to pin it.

Not there yet: permissions, archives other than ZIP, browsing the network for
computers, and dragging files out on macOS and Linux.

## Text Editor

`apps/editor/` is a text editor with tabs.

```
godot --path . res://apps/editor/editor.tscn -- notes.txt main.gd
```

![Text Editor](screenshots/editor_fluent_light.png)
![Text Editor, finding and replacing](screenshots/editor_macos27_dark.png)

- Each file is in a tab; a dot marks one with unsaved changes. Closing a tab
  or the window asks before anything is lost.
- With **Reopen tabs** on (the default), the open documents come back next
  time, unsaved changes and untitled notes included.
- Find and replace: matches are highlighted and counted as you type, with
  match case, whole words, and Replace all as one step to undo.
- Code is coloured for GDScript, Python, the C family, JSON, shell, SQL, CSS,
  markup and config files, in colours for light and for dark themes.
- A file is saved in the encoding and line endings it came in (UTF-8 with or
  without BOM, UTF-16, Latin-1; CRLF or LF). Both are shown in the status
  bar and can be changed there.
- A file changed by another program is read again when the window gets the
  focus, unless it has unsaved changes here.
- Word wrap, line numbers, a fixed-width or the theme's own font, zoom, go to
  line, recent files, and dropping files on the window to open them.
- The file explorer opens text and code here on a double-click, and has
  **Open in Text Editor** for any other file.

| Key | Action |
| --- | --- |
| Ctrl+T / Ctrl+W | New tab / close tab |
| Ctrl+O, Ctrl+S, Ctrl+Shift+S | Open, save, save as |
| Ctrl+Tab / Ctrl+Shift+Tab | Next / previous tab |
| Ctrl+F / Ctrl+H | Find / replace |
| F3 / Shift+F3 | Next / previous match |
| Ctrl+G | Go to line |
| Ctrl + / Ctrl - / Ctrl+0 | Zoom in, out, actual size |
| Alt+Z | Word wrap |
| F5 | Insert the time and date |

`tools/test_editor.gd` (needs a window) drives it with simulated input,
writing only inside the empty folder it is given.

## Calculator

`apps/calculator/` is a calculator with a standard and a scientific keypad.

```
godot --path . res://apps/calculator/calculator.tscn
```

![Calculator, scientific with history](screenshots/calculator_macos27_light.png)
![Calculator](screenshots/calculator_fluent_dark.png)

- It works out the whole line with the usual order of operations, and shows
  what the line comes to so far while you type.
- Scientific adds brackets, powers, roots, factorials, logarithms, π, e and
  the trigonometric functions with their inverses (**2nd**), in degrees or
  radians.
- Percentages work as on a desk calculator: `200 + 10 %` is 220.
- Memory (MC, MR, M+, M−, MS) and a history of past calculations; click one
  to use its result. Both are kept between runs.
- The window grows and shrinks with the keypad and the history panel, and a
  long line shrinks its text to fit.

| Key | Action |
| --- | --- |
| 0–9 . + - * / ^ % ! ( ) | Type |
| Enter or = | Work it out |
| Backspace | Delete the last key |
| Esc or Delete | Clear |
| p, e, s, c, t, l, r | π, e, sin, cos, tan, ln, √ |
| Ctrl+C / Ctrl+V | Copy the result / paste a number or a sum |
| Ctrl+H | History |

`tools/test_calculator.gd` (headless) checks the arithmetic.

## Settings

`apps/settings/` is a settings app whose settings are real.

```
godot --path . res://apps/settings/settings.tscn
```

![Settings](screenshots/settings_app_fluent_light.png)
![Settings, with another accent colour](screenshots/settings_app_macos27_dark.png)

- **Appearance** changes the look every app here shares, while they are open:
  the theme, light, dark or following the system, where the window buttons
  sit, the accent colour and the text size.
- **Calculator**, **File Explorer** and **Text Editor** hold those apps'
  options and open them.
- **System** lists this machine's details and **About** this project's.
- The search box finds a setting on any page.

The look is saved in `user://look.cfg`. An accent colour or text size other
than a theme's own is not a saved `.tres`: the theme is built again from its
spec in `tools/theme_gen/specs.gd`, at run time, with that colour and size.
Material 3 moves its whole palette to the new hue; the other themes change
their accent and what derives from it.

### Building an app on the themes

`apps/app.gd` is what the calculator, the text editor and the settings app
extend. It gives an
app a window in the shared look, with its own title bar and buttons on
Windows in either layout, and redraws it when the look changes:

```gdscript
extends "res://apps/app.gd"

func _init() -> void:
	app_title = "Notes"
	app_glyph = "pencil"

func build(ctx: Dictionary) -> Control:
	return UI.margin(TextEdit.new(), 12, 4, 12, 12)
```

`tools/test_apps.gd` (needs a window) drives both apps with simulated mouse
and keyboard input.

## Editing themes

The `.tres` files are generated. Change the design tokens in
`tools/theme_gen/specs.gd` (colours, radii, paddings) or the control styling in
`tools/theme_gen/builder.gd`, then rebuild:

```
godot --headless --path . --script tools/build_themes.gd
```

Edits made to the `.tres` files in the editor are overwritten by the next build.

NOTE: Still work in progress. Feel free to contribute!
