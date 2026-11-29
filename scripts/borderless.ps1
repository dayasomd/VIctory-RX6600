# Makes the game's window borderless fullscreen once it is there (play-rx6600.ps1 -Fullscreen starts it hidden).
# The title (or the layer) sizes and frames its window itself after making it, so the style is set from outside:
# no frame, the whole primary screen. AMD Fluid Motion Frames needs a fullscreen window.
Add-Type @'
using System; using System.Runtime.InteropServices;
public class Borderless {
  [DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
'@
[Borderless]::SetProcessDPIAware() | Out-Null
$until = (Get-Date).AddMinutes(10)
while ((Get-Date) -lt $until) {
    Start-Sleep 2
    $p = Get-Process victory -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
    if (-not $p) { continue }
    $h = $p.MainWindowHandle
    # Done when it has no caption and covers the screen; checked again for a while in case the title restyles it.
    if (([Borderless]::GetWindowLong($h, -16) -band 0x00C00000) -ne 0) {
        [Borderless]::SetWindowLongPtr($h, -16, [IntPtr]([int64]0x90000000)) | Out-Null   # WS_POPUP | WS_VISIBLE
        [Borderless]::SetWindowPos($h, [IntPtr]::Zero, 0, 0, [Borderless]::GetSystemMetrics(0), [Borderless]::GetSystemMetrics(1), 0x0060) | Out-Null
    }
}
