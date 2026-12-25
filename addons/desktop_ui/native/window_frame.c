// A tiny GDExtension, taken from Locus, for apps on Windows that draw their
// own title bar (here: the file explorer). The app draws its own title bar,
// so its window has no native frame, and Windows doesn't give such a window
// a few things it gives framed ones. This adds them back:
//
// - NativeWindowFrame.set_rounded(hwnd, rounded): Windows 11 leaves a frameless
//   window with square corners and no shadow; asking the compositor (DWM)
//   for rounded corners brings both back.
// - NativeWindowFrame.show_window_menu(hwnd, x, y, maximized): Windows' own window
//   menu (Restore, Move, Size, Minimise, Maximise, Close), as shown by
//   right-clicking a title bar. Returns the chosen SC_* command, or 0.
// - NativeWindowFrame.set_caption(hwnd, height, caption_x, buttons_x, maximize_x,
//   maximize_width, border): tells Windows where the app's title bar (from
//   caption_x to buttons_x; the app keeps what's either side), its maximise
//   button and the window's edges are (in pixels from the window's top-left),
//   so Windows
//   does what it does for those on a native window: dragging, snapping to
//   screen edges and Win+arrows, double-click to maximise, the right-click
//   window menu, resizing from the edges, and the snap layouts shown when
//   hovering over maximise. A height of 0 turns the title bar off (full screen).
// - NativeWindowFrame.set_maximized(hwnd, maximized): maximises or restores the
//   window the way Windows does (Godot's own way misbehaves without a frame).
// - NativeWindowFrame.caption_button_state(hwnd): whether the mouse is over the
//   maximise button (1) and pressing it (2), for drawing it; the app doesn't
//   get mouse events there any more.
//
// It also has Godot draw each new size while the window's edge is dragged
// (see WM_WINDOWPOSCHANGED below), and says when that is:
//
// - NativeWindowFrame.move_window(hwnd, x, y): moves a window without resizing
//   it, which Godot's own call does to a window framed this way.
// - NativeWindowFrame.place_window(hwnd, x, y, width, height): the same, with a size.
// - NativeWindowFrame.is_sizing(): whether Windows is moving or resizing the window
//   for the user (dragging its title bar or an edge).
//
// And one thing Godot has no call for at all:
//
// - NativeWindowFrame.drag_files(hwnd, only_count): drags files out of the app,
//   so that they can be dropped on the desktop, in another folder window, in
//   an e-mail and so on. The files are named in the environment variable
//   DESKTOP_UI_DRAG_FILES, separated by "|" (which no file name can hold;
//   everything else here passes numbers only). Call it while the left mouse
//   button is held: Windows then runs the drag until the button is let go.
//   Returns what the target did with them (1 copied, 2 moved, 4 linked), 0 if
//   nothing was dropped, -1 if the files could not be offered. With
//   only_count it starts no drag and returns how many files would be offered.
//
// GDScript calls them with ClassDB.class_call_static("NativeWindowFrame", ...), so
// the app still runs where this library isn't loaded.
//
// Plain C against Godot's gdextension_interface.h (no godot-cpp needed).
// Build with build.ps1 in this folder.

#include <stdint.h>
#include <string.h>
#include <windows.h>
#include <dwmapi.h>
#include <shlobj.h>
#include <shellapi.h>
#include <ole2.h>
#include "gdextension_interface.h"

#define DWMWA_WINDOW_CORNER_PREFERENCE_ 33
#define DWMWCP_DONOTROUND_ 1
#define DWMWCP_ROUND_ 2

// --- The functions -----------------------------------------------------------

// Rounded corners (with the shadow that comes with them) or square ones.
// Returns false where Windows doesn't support it (before Windows 11).
static int64_t set_rounded(const int64_t *args) {
	DWORD corner = args[1] ? DWMWCP_ROUND_ : DWMWCP_DONOTROUND_;
	return SUCCEEDED(DwmSetWindowAttribute((HWND)(intptr_t)args[0], DWMWA_WINDOW_CORNER_PREFERENCE_, &corner, sizeof corner));
}

// Shows the window menu at screen point (x, y) and returns the command picked.
// Windows doesn't know the app maximises the window itself, so which items
// are available is set here. Move and Size start Windows' keyboard move and
// resize right away; the app carries out the others.
static UINT track_window_menu(HWND hwnd, int x, int y, BOOL maximized) {
	HMENU menu = GetSystemMenu(hwnd, FALSE);
	if (!menu)
		return 0;
	const UINT on = MF_BYCOMMAND | MF_ENABLED, off = MF_BYCOMMAND | MF_GRAYED;
	EnableMenuItem(menu, SC_RESTORE, maximized ? on : off);
	EnableMenuItem(menu, SC_MOVE, maximized ? off : on);
	EnableMenuItem(menu, SC_SIZE, maximized ? off : on);
	EnableMenuItem(menu, SC_MINIMIZE, on);
	EnableMenuItem(menu, SC_MAXIMIZE, maximized ? off : on);
	EnableMenuItem(menu, SC_CLOSE, on);
	SetMenuDefaultItem(menu, SC_CLOSE, FALSE);
	return (UINT)TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY, x, y, 0, hwnd, NULL);
}

static int64_t show_window_menu(const int64_t *args) {
	HWND hwnd = (HWND)(intptr_t)args[0];
	UINT command = track_window_menu(hwnd, (int)args[1], (int)args[2], args[3] != 0);
	if (command == SC_MOVE || command == SC_SIZE)
		PostMessageW(hwnd, WM_SYSCOMMAND, command, 0);
	return command;
}

static DWORD framed_style(DWORD style) {
	return (style & WS_SYSMENU) ? style | WS_THICKFRAME : style;
}

// Each framed window's own title bar, given by set_caption (pixels in client
// space). The app can have several windows, so there is one of these each.
typedef struct {
	HWND hwnd;
	WNDPROC godot_proc;  // Godot's window procedure, which ours wraps
	int caption_height, caption_x, buttons_x, maximize_x, maximize_width, border;
	BOOL maximize_pressed, was_maximized, sizing;
} Frame;
#define MAX_FRAMES 32
static Frame frames[MAX_FRAMES];
// The timer Godot draws from while Windows runs its loop for moving or
// sizing a window (TIMER_ID_MOVE_REDRAW in display_server_windows.h).
#define GODOT_MOVE_TIMER 1
#define WM_REMEASURE (WM_APP + 0x4C)

static Frame *frame_for(HWND hwnd) {
	for (int i = 0; i < MAX_FRAMES; i++)
		if (frames[i].hwnd == hwnd)
			return &frames[i];
	return NULL;
}

static POINT client_point(HWND hwnd, LPARAM lparam) {
	POINT p = {(short)LOWORD(lparam), (short)HIWORD(lparam)};
	ScreenToClient(hwnd, &p);
	return p;
}

static BOOL over_maximize(const Frame *f, POINT p) {
	return p.y >= 0 && p.y < f->caption_height && p.x >= f->maximize_x && p.x < f->maximize_x + f->maximize_width;
}

// What part of the window a point is on, as Windows sees it.
static LRESULT hit_test(const Frame *f, POINT p) {
	RECT r;
	GetClientRect(f->hwnd, &r);
	int border = f->border;
	if (!IsZoomed(f->hwnd) && border > 0) {
		int corner = border * 12 / 5;
		BOOL top = p.y < border, bottom = p.y >= r.bottom - border;
		BOOL left = p.x < border, right = p.x >= r.right - border;
		BOOL near_top = p.y < corner, near_bottom = p.y >= r.bottom - corner;
		BOOL near_left = p.x < corner, near_right = p.x >= r.right - corner;
		if ((top && near_left) || (left && near_top)) return HTTOPLEFT;
		if ((top && near_right) || (right && near_top)) return HTTOPRIGHT;
		if ((bottom && near_left) || (left && near_bottom)) return HTBOTTOMLEFT;
		if ((bottom && near_right) || (right && near_bottom)) return HTBOTTOMRIGHT;
		if (top) return HTTOP;
		if (bottom) return HTBOTTOM;
		if (left) return HTLEFT;
		if (right) return HTRIGHT;
	}
	if (over_maximize(f, p)) return HTMAXBUTTON;
	if (p.y < f->caption_height && p.x >= f->caption_x && p.x < f->buttons_x) return HTCAPTION;
	return HTCLIENT;
}

static LRESULT CALLBACK frame_proc(HWND hwnd, UINT msg, WPARAM wparam, LPARAM lparam) {
	Frame *f = frame_for(hwnd);
	if (!f)
		return DefWindowProcW(hwnd, msg, wparam, lparam);
	WNDPROC godot_proc = f->godot_proc;
	switch (msg) {
	case WM_NCDESTROY:
		// The window is going: free its place for another.
		memset(f, 0, sizeof *f);
		return CallWindowProcW(godot_proc, hwnd, msg, wparam, lparam);
	case WM_STYLECHANGING:
		// Windows only snaps windows with a resizable frame. Godot leaves it
		// off windows without a frame, so keep putting it back (except in
		// full screen, the only style without a window menu).
		if (wparam == (WPARAM)GWL_STYLE) {
			STYLESTRUCT *style = (STYLESTRUCT *)lparam;
			style->styleNew = framed_style(style->styleNew);
		}
		break;
	case WM_NCCALCSIZE:
		// ...but they take no room: the app draws all of the window.
		// Maximised, Windows may hang the frame off the screen's edges, so
		// keep the app inside the screen's work area.
		if (wparam && f->caption_height > 0) {
			RECT *r = ((NCCALCSIZE_PARAMS *)lparam)->rgrc;
			if (IsZoomed(hwnd)) {
				MONITORINFO monitor = {sizeof monitor};
				if (GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &monitor))
					IntersectRect(&r[0], &r[0], &monitor.rcWork);
			}
			// Until the app draws its new size, Windows shows its old picture
			// in the new window, at its new corner. While an edge is dragged
			// that is what's wanted; otherwise (maximising, restoring) keep
			// the old picture where it was on the screen.
			// (r[2] is where the app was; r[1] and r[2] say what to keep.)
			RECT keep;
			if (f->sizing)
				return 0;
			if (IntersectRect(&keep, &r[0], &r[2])) {
				r[1] = keep;
				r[2] = keep;
				return WVR_VALIDRECTS;
			}
			return 0;
		}
		break;
	case WM_ENTERSIZEMOVE:
	case WM_EXITSIZEMOVE:
		f->sizing = msg == WM_ENTERSIZEMOVE;
		break;
	case WM_WINDOWPOSCHANGED: {
		// Godot works out the size of a window without a frame itself, using
		// whether it was maximised *before* this change, so it's 2 pixels out
		// right after maximising or restoring. Measuring again puts it right.
		LRESULT result = CallWindowProcW(godot_proc, hwnd, msg, wparam, lparam);
		BOOL maximized = IsZoomed(hwnd);
		if (maximized != f->was_maximized && !IsIconic(hwnd)) {
			f->was_maximized = maximized;
			PostMessageW(hwnd, WM_REMEASURE, 0, 0);
		}
		// While an edge is dragged, Godot draws only when its timer fires,
		// and Windows holds timers back while the mouse keeps moving, so the
		// app would wait for the mouse to stop before showing the new size.
		// Firing it now draws each size as it comes.
		if (f->sizing && !(((WINDOWPOS *)lparam)->flags & SWP_NOSIZE))
			CallWindowProcW(godot_proc, hwnd, WM_TIMER, GODOT_MOVE_TIMER, 0);
		return result;
	}
	case WM_REMEASURE:
		SetWindowPos(hwnd, NULL, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
		return 0;
	case WM_NCHITTEST:
		if (f->caption_height > 0) {
			LRESULT hit = hit_test(f, client_point(hwnd, lparam));
			if (hit != HTCLIENT)
				return hit;
		}
		break;
	// Windows would draw an old-style button of its own when the maximise
	// button is pressed, so press it here instead.
	case WM_NCLBUTTONDOWN:
	case WM_NCLBUTTONDBLCLK:
		if (wparam == HTMAXBUTTON) {
			f->maximize_pressed = TRUE;
			return 0;
		}
		break;
	// Right-clicking the bar: Windows' window menu. Windows shows it by itself
	// only for windows with a native caption, so show it here, and let
	// Windows carry out what's picked.
	case WM_NCRBUTTONUP:
		if (wparam == HTCAPTION) {
			UINT command = track_window_menu(hwnd, (short)LOWORD(lparam), (short)HIWORD(lparam), IsZoomed(hwnd));
			if (command)
				PostMessageW(hwnd, WM_SYSCOMMAND, command, 0);
			return 0;
		}
		break;
	case WM_NCLBUTTONUP:
		if (wparam == HTMAXBUTTON) {
			if (f->maximize_pressed)
				ShowWindow(hwnd, IsZoomed(hwnd) ? SW_RESTORE : SW_MAXIMIZE);
			f->maximize_pressed = FALSE;
			return 0;
		}
		break;
	}
	return CallWindowProcW(godot_proc, hwnd, msg, wparam, lparam);
}

// Returns false when there is no room for another framed window.
static int64_t set_caption(const int64_t *args) {
	HWND hwnd = (HWND)(intptr_t)args[0];
	if (!hwnd)
		return 0;
	Frame *f = frame_for(hwnd);
	BOOL install = f == NULL;
	if (install) {
		f = frame_for(NULL);  // a free place
		if (!f)
			return 0;
		memset(f, 0, sizeof *f);
	}
	BOOL had_caption = f->caption_height > 0;
	f->caption_height = (int)args[1];
	f->caption_x = (int)args[2];
	f->buttons_x = (int)args[3];
	f->maximize_x = (int)args[4];
	f->maximize_width = (int)args[5];
	f->border = (int)args[6];
	if (install) {
		f->godot_proc = (WNDPROC)GetWindowLongPtrW(hwnd, GWLP_WNDPROC);
		f->hwnd = hwnd;
		SetWindowLongPtrW(hwnd, GWLP_WNDPROC, (LONG_PTR)frame_proc);
		SetWindowLongPtrW(hwnd, GWL_STYLE, framed_style((DWORD)GetWindowLongPtrW(hwnd, GWL_STYLE)));
	}
	// Have Windows measure the frame again, only when that changes (doing it
	// while the window is being snapped would undo the snap).
	if (install || had_caption != (f->caption_height > 0))
		SetWindowPos(hwnd, NULL, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
	return 1;
}

static int64_t set_maximized(const int64_t *args) {
	ShowWindow((HWND)(intptr_t)args[0], args[1] ? SW_MAXIMIZE : SW_RESTORE);
	return 1;
}

// Puts the window's corner at screen point (x, y), keeping its size. Godot's
// own call measures a frame the window doesn't show, and so resizes it.
static int64_t move_window(const int64_t *args) {
	return SetWindowPos((HWND)(intptr_t)args[0], NULL, (int)args[1], (int)args[2], 0, 0,
		SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE) != 0;
}

// Puts the window at a rectangle on the screen, for the same reason.
static int64_t place_window(const int64_t *args) {
	return SetWindowPos((HWND)(intptr_t)args[0], NULL, (int)args[1], (int)args[2], (int)args[3], (int)args[4],
		SWP_NOZORDER | SWP_NOACTIVATE) != 0;
}

// True while any framed window is being moved or resized.
static int64_t is_sizing(const int64_t *args) {
	(void)args;
	for (int i = 0; i < MAX_FRAMES; i++)
		if (frames[i].hwnd && frames[i].sizing)
			return 1;
	return 0;
}

static int64_t caption_button_state(const int64_t *args) {
	HWND hwnd = (HWND)(intptr_t)args[0];
	Frame *f = hwnd ? frame_for(hwnd) : NULL;
	if (!f)
		return 0;
	POINT cursor;
	GetCursorPos(&cursor);
	BOOL over = WindowFromPoint(cursor) == hwnd && ScreenToClient(hwnd, &cursor) && over_maximize(f, cursor);
	if (f->maximize_pressed && !(GetAsyncKeyState(GetSystemMetrics(SM_SWAPBUTTON) ? VK_RBUTTON : VK_LBUTTON) & 0x8000))
		f->maximize_pressed = FALSE;  // let go somewhere else
	return (over ? 1 : 0) | (f->maximize_pressed && over ? 2 : 0);
}

// --- Dragging files out ------------------------------------------------------

#define MAX_DRAGGED 1024

// The files named in the environment variable, as the object the shell
// itself makes for files being dragged or copied: every program that takes
// files from Explorer takes them from this.
static IDataObject *files_object(void) {
	static WCHAR list[32767];
	static PIDLIST_ABSOLUTE ids[MAX_DRAGGED];
	DWORD length = GetEnvironmentVariableW(L"DESKTOP_UI_DRAG_FILES", list, 32767);
	if (length == 0 || length >= 32767)
		return NULL;
	UINT count = 0;
	WCHAR *start = list;
	for (WCHAR *c = list;; c++) {
		if (*c != L'|' && *c != 0)
			continue;
		BOOL last = *c == 0;
		*c = 0;
		if (*start && count < MAX_DRAGGED && SUCCEEDED(SHParseDisplayName(start, NULL, &ids[count], 0, NULL)))
			count++;
		if (last)
			break;
		start = c + 1;
	}
	IDataObject *object = NULL;
	if (count > 0) {
		IShellItemArray *items = NULL;
		if (SUCCEEDED(SHCreateShellItemArrayFromIDLists(count, (LPCITEMIDLIST *)ids, &items))) {
			items->lpVtbl->BindToHandler(items, NULL, &BHID_DataObject, &IID_IDataObject, (void **)&object);
			items->lpVtbl->Release(items);
		}
	}
	for (UINT i = 0; i < count; i++)
		CoTaskMemFree(ids[i]);
	return object;
}

static int64_t drag_files(const int64_t *args) {
	HWND hwnd = (HWND)args[0];
	HRESULT ole = OleInitialize(NULL);
	int64_t result = -1;
	IDataObject *object = files_object();
	if (object) {
		if (args[1]) {
			FORMATETC format = {CF_HDROP, NULL, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
			STGMEDIUM medium;
			if (SUCCEEDED(object->lpVtbl->GetData(object, &format, &medium))) {
				result = DragQueryFileW((HDROP)medium.hGlobal, 0xFFFFFFFF, NULL, 0);
				ReleaseStgMedium(&medium);
			}
		} else if (!(GetAsyncKeyState(GetSystemMetrics(SM_SWAPBUTTON) ? VK_RBUTTON : VK_LBUTTON) & 0x8000)) {
			// Without the button held Windows would drop at once, wherever
			// the mouse happens to be.
			result = 0;
		} else {
			DWORD effect = DROPEFFECT_NONE;
			HRESULT hr = SHDoDragDrop(hwnd, object, NULL, DROPEFFECT_COPY | DROPEFFECT_MOVE | DROPEFFECT_LINK, &effect);
			result = hr == DRAGDROP_S_DROP ? (int64_t)effect : 0;
		}
		object->lpVtbl->Release(object);
	}
	if (SUCCEEDED(ole))
		OleUninitialize();
	return result;
}

// --- Registering them with Godot ---------------------------------------------

// Arguments and return values are ints or bools; both are passed to the
// functions above as int64_t.
typedef struct {
	const char *name;
	int64_t (*function)(const int64_t *args);
	GDExtensionVariantType returns;
	int argument_count;
	const char *argument_names[7];
	GDExtensionVariantType argument_types[7];
} Method;

#define INT_ GDEXTENSION_VARIANT_TYPE_INT
#define BOOL_ GDEXTENSION_VARIANT_TYPE_BOOL

static const Method METHODS[] = {
	{"set_rounded", set_rounded, BOOL_, 2, {"hwnd", "rounded"}, {INT_, BOOL_}},
	{"show_window_menu", show_window_menu, INT_, 4, {"hwnd", "x", "y", "maximized"}, {INT_, INT_, INT_, BOOL_}},
	{"set_caption", set_caption, BOOL_, 7, {"hwnd", "height", "caption_x", "buttons_x", "maximize_x", "maximize_width", "border"},
		{INT_, INT_, INT_, INT_, INT_, INT_, INT_}},
	{"set_maximized", set_maximized, BOOL_, 2, {"hwnd", "maximized"}, {INT_, BOOL_}},
	{"caption_button_state", caption_button_state, INT_, 1, {"hwnd"}, {INT_}},
	{"is_sizing", is_sizing, BOOL_, 0, {NULL}, {0}},
	{"move_window", move_window, BOOL_, 3, {"hwnd", "x", "y"}, {INT_, INT_, INT_}},
	{"drag_files", drag_files, INT_, 2, {"hwnd", "only_count"}, {INT_, BOOL_}},
	{"place_window", place_window, BOOL_, 5, {"hwnd", "x", "y", "width", "height"}, {INT_, INT_, INT_, INT_, INT_}},
};
#define METHOD_COUNT (sizeof METHODS / sizeof METHODS[0])

typedef struct { uint8_t data[8]; } StringNameData;  // a StringName is one pointer
typedef struct { uint8_t data[8]; } StringData;  // so is a String

static GDExtensionInterfaceGetProcAddress get_proc;
static GDExtensionClassLibraryPtr library;
static StringNameData class_name, parent_name, no_name;
static StringNameData method_names[METHOD_COUNT], argument_names[METHOD_COUNT][7];
static StringData no_hint;

static void call(void *userdata, GDExtensionClassInstancePtr instance, const GDExtensionConstVariantPtr *args,
		GDExtensionInt count, GDExtensionVariantPtr r_return, GDExtensionCallError *r_error) {
	const Method *method = userdata;
	if (count != method->argument_count) {
		r_error->error = count < method->argument_count ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		r_error->expected = method->argument_count;
		return;
	}
	GDExtensionInterfaceGetVariantToTypeConstructor to_type =
		(GDExtensionInterfaceGetVariantToTypeConstructor)get_proc("get_variant_to_type_constructor");
	GDExtensionInterfaceGetVariantFromTypeConstructor from_type =
		(GDExtensionInterfaceGetVariantFromTypeConstructor)get_proc("get_variant_from_type_constructor");
	int64_t values[7] = {0};
	for (int i = 0; i < method->argument_count; i++) {
		if (method->argument_types[i] == GDEXTENSION_VARIANT_TYPE_BOOL) {
			GDExtensionBool b = 0;
			to_type(GDEXTENSION_VARIANT_TYPE_BOOL)(&b, (GDExtensionVariantPtr)args[i]);
			values[i] = b;
		} else {
			to_type(GDEXTENSION_VARIANT_TYPE_INT)(&values[i], (GDExtensionVariantPtr)args[i]);
		}
	}
	int64_t result = method->function(values);
	if (method->returns == GDEXTENSION_VARIANT_TYPE_BOOL) {
		GDExtensionBool b = result != 0;
		from_type(GDEXTENSION_VARIANT_TYPE_BOOL)(r_return, &b);
	} else {
		from_type(GDEXTENSION_VARIANT_TYPE_INT)(r_return, &result);
	}
	r_error->error = GDEXTENSION_CALL_OK;
}

static void ptrcall(void *userdata, GDExtensionClassInstancePtr instance, const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
	const Method *method = userdata;
	int64_t values[7] = {0};
	for (int i = 0; i < method->argument_count; i++)
		values[i] = method->argument_types[i] == GDEXTENSION_VARIANT_TYPE_BOOL ? *(const GDExtensionBool *)args[i] : *(const int64_t *)args[i];
	int64_t result = method->function(values);
	if (method->returns == GDEXTENSION_VARIANT_TYPE_BOOL)
		*(GDExtensionBool *)r_ret = result != 0;
	else
		*(int64_t *)r_ret = result;
}

static GDExtensionClassMethodArgumentMetadata metadata_for(GDExtensionVariantType type) {
	return type == GDEXTENSION_VARIANT_TYPE_INT ? GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64 : GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
}

static void free_instance(void *userdata, GDExtensionClassInstancePtr instance) {}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE)
		return;
	GDExtensionInterfaceStringNameNewWithLatin1Chars name =
		(GDExtensionInterfaceStringNameNewWithLatin1Chars)get_proc("string_name_new_with_latin1_chars");
	name(&class_name, "NativeWindowFrame", 1);
	name(&parent_name, "Object", 1);
	name(&no_name, "", 1);
	((GDExtensionInterfaceStringNewWithLatin1Chars)get_proc("string_new_with_latin1_chars"))(&no_hint, "");

	// An abstract class: it's only there to hold the static methods.
	GDExtensionClassCreationInfo6 info;
	memset(&info, 0, sizeof info);
	info.is_abstract = 1;
	info.is_exposed = 1;
	info.free_instance_func = free_instance;
	((GDExtensionInterfaceClassdbRegisterExtensionClass6)get_proc("classdb_register_extension_class6"))(
		library, &class_name, &parent_name, &info);

	const uint32_t usage = 6;  // PROPERTY_USAGE_DEFAULT
	for (int m = 0; m < (int)METHOD_COUNT; m++) {
		const Method *def = &METHODS[m];
		name(&method_names[m], def->name, 1);
		GDExtensionPropertyInfo args[7];
		GDExtensionClassMethodArgumentMetadata args_metadata[7];
		for (int i = 0; i < def->argument_count; i++) {
			name(&argument_names[m][i], def->argument_names[i], 1);
			GDExtensionPropertyInfo arg = {def->argument_types[i], &argument_names[m][i], &no_name, 0, &no_hint, usage};
			args[i] = arg;
			args_metadata[i] = metadata_for(def->argument_types[i]);
		}
		GDExtensionPropertyInfo returns = {def->returns, &no_name, &no_name, 0, &no_hint, usage};
		GDExtensionClassMethodInfo method;
		memset(&method, 0, sizeof method);
		method.name = &method_names[m];
		method.method_userdata = (void *)def;
		method.call_func = call;
		method.ptrcall_func = ptrcall;
		method.method_flags = GDEXTENSION_METHOD_FLAG_STATIC;
		method.has_return_value = 1;
		method.return_value_info = &returns;
		method.return_value_metadata = metadata_for(def->returns);
		method.argument_count = def->argument_count;
		method.arguments_info = args;
		method.arguments_metadata = args_metadata;
		((GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get_proc("classdb_register_extension_class_method"))(
			library, &class_name, &method);
	}
}

static void deinitialize(void *userdata, GDExtensionInitializationLevel level) {
	if (level == GDEXTENSION_INITIALIZATION_SCENE)
		((GDExtensionInterfaceClassdbUnregisterExtensionClass)get_proc("classdb_unregister_extension_class"))(library, &class_name);
}

__declspec(dllexport) GDExtensionBool window_frame_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
		GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	get_proc = p_get_proc_address;
	library = p_library;
	r_initialization->initialize = initialize;
	r_initialization->deinitialize = deinitialize;
	r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	return 1;
}
