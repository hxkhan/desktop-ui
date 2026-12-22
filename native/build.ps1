# Builds bin/window_frame.dll with Zig's C compiler (https://ziglang.org).
# gdextension_interface.h comes from: godot --headless --dump-gdextension-interface
$here = $PSScriptRoot
zig cc -shared -O2 -target x86_64-windows-gnu -o "$here\bin\window_frame.dll" "$here\window_frame.c" -ldwmapi -lole32 -lshell32 -luuid
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
# Only the DLL is needed; a debug database next to it makes Godot warn.
Remove-Item "$here\bin\window_frame.pdb", "$here\bin\window_frame.lib" -ErrorAction SilentlyContinue
