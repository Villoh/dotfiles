# NordLynx (WireGuard) from the terminal with the official WireGuard client.
# Unsupported by NordVPN: the private key comes from the API of their own apps and may stop working.

function Get-NordWgPaths {
    $dir = Join-Path $env:LOCALAPPDATA 'nordwg'
    [pscustomobject]@{
        Exe    = Join-Path $env:ProgramFiles 'WireGuard\wireguard.exe'
        # Private key encrypted with DPAPI: only this Windows user can read it.
        Key    = Join-Path $dir 'key'
        # Plain text while connected, because the tunnel service has to read it. The name is the tunnel name.
        Config = Join-Path $dir 'nordwg.conf'
    }
}

function Test-NordWgKey([string]$Key) { $Key -cmatch '\A[A-Za-z0-9+/]{43}=\z' }

# Empty target: the recommended server. Otherwise a country (es) or a server (es155).
function Get-NordWgServer([string]$Target) {
    $api = 'https://api.nordvpn.com/v1'
    $Target = $Target.ToLower()
    if ($Target -and $Target -notmatch '\A[a-z]{2}((-[a-z]+)?\d+)?\z') { throw "Give a country (es) or a server (es155), not: $Target" }
    $query = 'filters%5Bservers_technologies%5D%5Bidentifier%5D=wireguard_udp'
    if ($Target) {
        $code = $Target.Substring(0, 2)
        if ($code -eq 'uk') { $code = 'gb' }
        $country = (Invoke-RestMethod "$api/servers/countries" -TimeoutSec 15) | Where-Object code -EQ $code
        if (-not $country) { throw "No NordVPN country: $code" }
        $query += "&filters%5Bcountry_id%5D=$($country.id)"
    }
    # The API has no filter by host name, so a named server is searched in its whole country.
    $servers = (Invoke-RestMethod "$api/servers/recommendations?$query&limit=$(if ($Target.Length -gt 2) { 2000 } else { 1 })" -TimeoutSec 30) |
        ForEach-Object { $_ }
    if ($Target.Length -gt 2) { $servers = $servers | Where-Object hostname -EQ "$Target.nordvpn.com" }
    $server = $servers | Select-Object -First 1
    if (-not $server) { throw "No WireGuard server found for '$Target'." }
    $publicKey = (($server.technologies | Where-Object identifier -EQ 'wireguard_udp').metadata | Where-Object name -EQ 'public_key').value
    # These values go into a configuration that runs as SYSTEM: check them.
    $address = $null
    if (-not (Test-NordWgKey $publicKey) -or -not [ipaddress]::TryParse("$($server.station)", [ref]$address) -or
        $server.hostname -notmatch '\A[a-z0-9-]+\.nordvpn\.com\z') { throw 'Unexpected answer from the NordVPN API.' }
    [pscustomobject]@{ Name = $server.hostname -replace '\.nordvpn\.com$'; Endpoint = "$address"; PublicKey = $publicKey }
}

function New-NordWgConfig([string]$PrivateKey, $Server) {
    if (-not (Test-NordWgKey $PrivateKey)) { throw 'Invalid private key; run: nordwg login' }
    @(
        "# $($Server.Name)"
        '[Interface]'
        "PrivateKey = $PrivateKey"
        'Address = 10.5.0.2/32'
        'DNS = 103.86.96.100, 103.86.99.100'
        ''
        '[Peer]'
        "PublicKey = $($Server.PublicKey)"
        "Endpoint = $($Server.Endpoint):51820"
        # /0 also makes WireGuard block any traffic outside the tunnel.
        'AllowedIPs = 0.0.0.0/0'
        'PersistentKeepalive = 25'
    ) -join "`n"
}

function Save-NordWgLogin {
    $token = Read-Host 'NordVPN access token' -AsSecureString | ConvertFrom-SecureString -AsPlainText
    if (-not $token) { throw 'No token given.' }
    $basic = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("token:$token"))
    try { $answer = Invoke-RestMethod 'https://api.nordvpn.com/v1/users/services/credentials' -Headers @{ Authorization = "Basic $basic" } -TimeoutSec 20 }
    catch { throw "NordVPN rejected the request: $($_.Exception.Message)" }
    if (-not (Test-NordWgKey $answer.nordlynx_private_key)) { throw 'The answer carries no NordLynx private key.' }
    $key = (Get-NordWgPaths).Key
    $null = New-Item -ItemType Directory -Force (Split-Path $key)
    ConvertTo-SecureString $answer.nordlynx_private_key -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $key
    'Private key saved (encrypted). The token was not stored.'
}

function Get-NordWgService { Get-Service -Name 'WireGuardTunnel$nordwg' -ErrorAction SilentlyContinue }

# One UAC prompt: installing and removing a tunnel service needs administrator rights.
function Invoke-NordWgElevated([string]$Script) {
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("`$ErrorActionPreference = 'Stop'`n$Script"))
    $process = Start-Process pwsh -Verb RunAs -WindowStyle Hidden -Wait -PassThru -ArgumentList '-NoProfile', '-EncodedCommand', $encoded
    if ($process.ExitCode) { throw "The elevated step failed (exit code $($process.ExitCode))." }
}

function Get-NordWgRemoveScript {
    $exe = (Get-NordWgPaths).Exe -replace "'", "''"
    @"
if (Get-Service -Name 'WireGuardTunnel`$nordwg' -ErrorAction SilentlyContinue) {
    Start-Process '$exe' -ArgumentList '/uninstalltunnelservice', 'nordwg' -Wait
    foreach (`$try in 1..40) {
        if (-not (Get-Service -Name 'WireGuardTunnel`$nordwg' -ErrorAction SilentlyContinue)) { break }
        Start-Sleep -Milliseconds 500
    }
}
"@
}

function Start-NordWg([string]$Target) {
    $paths = Get-NordWgPaths
    if (-not (Test-Path $paths.Exe)) { throw 'WireGuard not found; install it: winget install WireGuard.WireGuard' }
    if (-not (Test-Path $paths.Key)) { throw 'No private key; run: nordwg login' }
    if ((Get-Command Get-OvpnActive -ErrorAction SilentlyContinue) -and (Get-OvpnActive)) { throw 'An ovpn VPN is connected; run: ovpn stop' }
    $key = Get-Content -LiteralPath $paths.Key | ConvertTo-SecureString | ConvertFrom-SecureString -AsPlainText
    $server = Get-NordWgServer $Target
    $config = New-NordWgConfig $key $server

    # Restrict the file while it is still empty: this user, SYSTEM and Administrators.
    Set-Content -LiteralPath $paths.Config -Value '' -NoNewline
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $null = icacls $paths.Config /inheritance:r /grant:r "*${sid}:F" '*S-1-5-18:F' '*S-1-5-32-544:F'
    if ($LASTEXITCODE) { Remove-Item -LiteralPath $paths.Config; throw 'Could not restrict the configuration file.' }
    Set-Content -LiteralPath $paths.Config -Value $config

    $exe, $file = ($paths.Exe, $paths.Config) -replace "'", "''"
    # "demand": like ovpn, do not reconnect by itself after a reboot.
    Invoke-NordWgElevated @"
$(Get-NordWgRemoveScript)
`$install = Start-Process '$exe' -ArgumentList '/installtunnelservice', '"$file"' -Wait -PassThru
if (`$install.ExitCode) { exit `$install.ExitCode }
sc.exe config 'WireGuardTunnel`$nordwg' start= demand | Out-Null
"@
    # The service is still starting when the installer returns.
    foreach ($try in 1..30) {
        if ((Get-NordWgService).Status -eq 'Running') { break }
        Start-Sleep -Milliseconds 500
    }
    if ((Get-NordWgService).Status -ne 'Running') { throw 'The tunnel service did not start; see the log in the WireGuard app.' }
    "Tunnel up: $($server.Name). Check it with: nordwg status"
}

function Stop-NordWg {
    if (Get-NordWgService) {
        Invoke-NordWgElevated (Get-NordWgRemoveScript)
        if (Get-NordWgService) { throw 'The tunnel is still there; remove it from the WireGuard app.' }
        'Disconnected.'
    } else { 'VPN disconnected.' }
    Remove-Item -LiteralPath (Get-NordWgPaths).Config -ErrorAction SilentlyContinue
}

function nordwg {
    $command, $target, $extra = $args
    try {
        if ($extra -or ($target -and $command -ne 'start')) { throw 'Too many arguments.' }
        switch ($command) {
            'login' { Save-NordWgLogin }
            'logout' { Remove-Item -LiteralPath (Get-NordWgPaths).Key -ErrorAction SilentlyContinue; 'Private key removed.' }
            'start' { Start-NordWg "$target" }
            'stop' { Stop-NordWg }
            'status' {
                if ((Get-NordWgService).Status -ne 'Running') { return 'VPN disconnected.' }
                $name = (Get-Content -LiteralPath (Get-NordWgPaths).Config -TotalCount 1 -ErrorAction SilentlyContinue) -replace '^# '
                "$name`: tunnel service running (not a handshake check)"
            }
            { $_ -in $null, 'help', '-h', '--help' } {
                @'
Usage: nordwg login              (asks for a NordVPN access token once)
       nordwg start [es|es155]   (no argument: the recommended server)
       nordwg stop
       nordwg status
       nordwg logout

NordLynx with the official WireGuard client; unsupported by NordVPN. All traffic goes through
the tunnel and the rest is blocked, the local network included, until nordwg stop.
'@
            }
            default { throw "Unknown command: $command" }
        }
    } catch {
        Write-Error $_.Exception.Message
    }
}
