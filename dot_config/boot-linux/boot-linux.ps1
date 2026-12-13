# Restart into the internal disk's Linux once (UEFI BootNext). The Windows side of `boot-windows` in nixos-config.
# -EnumFile <saved `bcdedit /enum firmware` output> only prints the entry it would boot (no admin, no reboot).
param([string]$EnumFile)

function Stop-WithError($message) {
    Write-Host $message -ForegroundColor Red
    Read-Host 'Enter to close'
    exit 1
}

if (-not $EnumFile) {
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')
    if (-not $admin) {
        Start-Process pwsh -Verb RunAs -ArgumentList '-NoProfile', '-File', "`"$PSCommandPath`""
        exit
    }
}

$text = if ($EnumFile) { Get-Content $EnumFile -Raw } else { (bcdedit /enum firmware) -join "`n" }
# Matched by loader path, not labels (localised) or GUID (changes when the entry is recreated).
# Entries without a device are stale leftovers.
$ids = @($text -split '(\r?\n){2,}' |
    Where-Object { $_ -match 'partition=' -and $_ -match '\\EFI\\systemd\\systemd-bootx64\.efi' } |
    ForEach-Object { [regex]::Match($_, '\{[0-9a-f-]{36}\}').Value })
if ($ids.Count -ne 1) { Stop-WithError "Expected one systemd-boot firmware entry, found $($ids.Count)." }

if ($EnumFile) { $ids[0]; exit }

bcdedit /set '{fwbootmgr}' bootsequence $ids[0]
if ($LASTEXITCODE) { Stop-WithError 'bcdedit failed; not restarting.' }
shutdown /r /t 0
