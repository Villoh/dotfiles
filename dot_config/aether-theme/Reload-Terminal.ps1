# Windows Terminal reads its fragments (the "Aether" scheme) only when it loads settings, and it watches nothing but
# settings.json. Aether's mod mods/WindowsTerminal.qml runs this when the fragment changes: it bumps the timestamp of
# settings.json itself, not of the file it links to, which makes the terminal reload. Nothing in the file changes.
# Windows PowerShell 5.1.
param([int]$DelaySeconds = 1)   # let Aether finish writing the fragment

Start-Sleep -Seconds $DelaySeconds
$settings = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
if (-not (Test-Path -LiteralPath $settings)) { return }

Add-Type -Namespace AetherTheme -Name Link -MemberDefinition @'
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern Microsoft.Win32.SafeHandles.SafeFileHandle CreateFileW(string name, uint access, uint share,
    IntPtr security, uint disposition, uint flags, IntPtr template);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool SetFileTime(Microsoft.Win32.SafeHandles.SafeFileHandle file, IntPtr created, IntPtr read,
    ref long written);
'@
# FILE_WRITE_ATTRIBUTES, share all, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT (the link, not its target)
$handle = [AetherTheme.Link]::CreateFileW($settings, 0x100, 7, [IntPtr]::Zero, 3, 0x00200000, [IntPtr]::Zero)
if ($handle.IsInvalid) { throw "cannot open $settings" }
try {
    $now = [DateTime]::UtcNow.ToFileTimeUtc()
    if (-not [AetherTheme.Link]::SetFileTime($handle, [IntPtr]::Zero, [IntPtr]::Zero, [ref]$now)) {
        throw "cannot touch $settings"
    }
} finally {
    $handle.Close()
}
