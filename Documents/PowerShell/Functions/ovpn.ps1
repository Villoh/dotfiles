# OpenVPN selector for Windows (NordVPN downloads on demand, other providers bring their .ovpn); counterpart of dot_local/bin/ovpn (Linux, NetworkManager).
# Backends: gui (OpenVPN GUI stores the credentials) and direct (elevated openvpn.exe window).

function Get-OvpnOptions([string[]]$Arguments) {
    $backend = if ($env:OVPN_BACKEND) { $env:OVPN_BACKEND } else { 'gui' }
    $limit = 20
    $positional = @()
    $import = @{}
    $provider = $null
    # Help wins over whatever else was typed.
    if ($Arguments -match '^(-h|--help)$') { $Arguments = @('help') }
    for ($i = 0; $i -lt $Arguments.Count; $i++) {
        switch -Regex ($Arguments[$i]) {
            # "break": otherwise the option also matches '^-' below.
            '^--backend$' { $backend = $Arguments[++$i]; break }
            '^--provider$' { $provider = $Arguments[++$i]; break }
            '^--limit$' {
                $value = $Arguments[++$i]
                if ($value -notmatch '^[1-9]\d{0,3}$') { throw '--limit needs a positive integer.' }
                $limit = [int]$value
                break
            }
            # An unquoted es,de arrives as "es de".
            '^--(countries|servers)$' { $import[$_.Substring(2)] = @($Arguments[++$i].ToLower() -split '[,\s]+' -ne ''); break }
            '^--(protocol|per-country)$' { $import[$_.Substring(2)] = $Arguments[++$i]; break }
            '^--yes$' { $import['yes'] = $true; break }
            '^-' { throw "Unknown option: $($Arguments[$i])" }
            default { $positional += $Arguments[$i] }
        }
    }
    $command, $server, $protocol, $extra = $positional
    if (-not $command) { $command = 'help' }
    if ($command -notin 'help', 'start', 'stop', 'status', 'list', 'import', 'login', 'logout', 'delete') { throw "Unknown command: $command" }
    $profileName = $null
    if ($command -eq 'delete') {
        # The name becomes a path: no separators, wildcards or "..".
        if ("$server" -notmatch '^[a-z0-9]+-[a-z0-9._-]+-(udp|tcp)$' -or $server.Contains('..')) { throw 'Give a profile name, as ovpn list prints it.' }
        $profileName, $server = $server.ToLower(), $null
    }
    # A full profile name, as list prints it.
    if ($command -eq 'start' -and "$server" -match '^([a-z0-9]+)-(.+)-(udp|tcp)$') {
        if ($protocol -or $provider) { throw "$server already has its protocol and provider." }
        $provider, $server, $protocol = $Matches[1..3]
    }
    # start <server> <protocol> <provider>; login and logout take the provider alone.
    $positionalProvider = $null
    if ($command -in 'login', 'logout') { $positionalProvider, $server = $server, $null }
    elseif ($command -eq 'start') { $positionalProvider, $extra = $extra }
    if ($extra -or ($server -and $command -ne 'start')) { throw "Too many arguments for $command." }
    if ($provider -and $positionalProvider) { throw 'Give the provider only once.' }
    if ($positionalProvider) { $provider = $positionalProvider }
    if ($provider -and $command -notin 'start', 'login', 'logout') { throw "--provider does not work with $command." }
    if (-not $provider) { $provider = 'nordvpn' }
    # No hyphen: profiles are <provider>-<server>-<protocol>.ovpn.
    if ($provider -notmatch '^[a-z0-9]+$') { throw "Invalid provider: $provider" }
    if ($backend -notin 'gui', 'direct') { throw "Invalid backend: $backend (use gui or direct)." }
    if (-not $protocol) { $protocol = 'tcp' }
    if ($protocol -notin 'udp', 'tcp') { throw "Invalid protocol: $protocol" }
    # The name ends up in a URL, a file name and an elevated command line.
    $serverPattern = if ($provider -eq 'nordvpn') { '^[a-z]{2}(-[a-z]+)?\d+$' } else { '^[a-z0-9]([a-z0-9._-]*[a-z0-9])?$' }
    if ($server -and ($server -notmatch $serverPattern -or $server.Contains('..'))) { throw "Invalid server: $server" }
    $protocols = @($protocol.ToLower())
    $perCountry = 1
    if ($command -eq 'import') {
        if (-not $import.countries -and -not $import.servers) { throw 'Give --countries es,de|all and/or --servers es114,de920.' }
        $protocols = switch ("$($import.protocol)") { '' { , 'udp' } 'both' { 'udp', 'tcp' } 'udp' { , 'udp' } 'tcp' { , 'tcp' } default { throw "Invalid protocol: $_" } }
        foreach ($code in $import.countries) { if ($code -notmatch '^([a-z]{2}|all)$') { throw "Invalid country code: $code" } }
        foreach ($name in $import.servers) { if ($name -notmatch '^[a-z]{2}(-[a-z]+)?\d+$') { throw "Invalid server: $name" } }
        if ($import['per-country']) {
            if ($import['per-country'] -notmatch '^[1-9]\d{0,2}$') { throw '--per-country needs a positive integer.' }
            $perCountry = [int]$import['per-country']
        }
    } elseif ($import.Count) { throw "These options only work with import: --$($import.Keys -join ', --')" }
    [pscustomobject]@{
        Countries  = @($import.countries)
        Servers    = @($import.servers)
        Protocols  = @($protocols)
        PerCountry = $perCountry
        Yes        = [bool]$import.yes
        Command  = $command.ToLower()
        Profile  = $profileName
        Provider = $provider.ToLower()
        Server   = "$server".ToLower()
        Protocol = $protocol.ToLower()
        Limit    = $limit
        Backend  = $backend.ToLower()
    }
}

function Get-OvpnPaths {
    $openvpn = Join-Path $env:ProgramFiles 'OpenVPN\bin'
    [pscustomobject]@{
        Exe    = Join-Path $openvpn 'openvpn.exe'
        Gui    = Join-Path $openvpn 'openvpn-gui.exe'
        Config = Join-Path $HOME 'OpenVPN\config'
        Log    = Join-Path $HOME 'OpenVPN\log'
        State  = Join-Path $env:LOCALAPPDATA 'ovpn\direct.json'
    }
}

# Plain text: OpenVPN has to read it. Outside the repository, readable by this user only.
function Get-OvpnAuthFile([string]$Provider) {
    $suffix = if ($Provider -ne 'nordvpn') { "-$Provider" }
    Join-Path $HOME "OpenVPN\credentials$suffix"
}

# Points the profile to the credentials file, or back to asking when there is none.
function Set-OvpnAuthLine([string]$Content, [string]$File) {
    $line = if ($File) { "auth-user-pass `"$($File -replace '\\', '/')`"" } else { 'auth-user-pass' }
    [regex]::Replace($Content, '(?m)^auth-user-pass[^\r\n]*', { $line })
}

function Update-OvpnAuth([string]$Config) {
    $auth = Get-OvpnAuthFile ((Split-Path $Config -Leaf) -split '-')[0]
    $content = Get-Content -LiteralPath $Config -Raw
    # Without stored credentials, leave a file reference the profile brought by itself.
    if (-not (Test-Path $auth) -and $content -notmatch '(?m)^auth-user-pass "[^"]*/OpenVPN/credentials(-[a-z0-9]+)?"') { return }
    $updated = Set-OvpnAuthLine $content $(if (Test-Path $auth) { $auth })
    if ($updated -cne $content) { Set-Content -LiteralPath $Config -Value $updated -NoNewline }
}

function Get-OvpnProfiles([string]$Provider = '[a-z0-9]+') {
    Get-ChildItem (Join-Path (Get-OvpnPaths).Config '*.ovpn') -ErrorAction SilentlyContinue |
        Where-Object BaseName -Match "^$Provider-[a-z0-9._-]+-(udp|tcp)$"
}

function Save-OvpnLogin([string]$Provider) {
    $auth = Get-OvpnAuthFile $Provider
    $user = Read-Host "$Provider service username"
    $password = Read-Host 'Service password' -AsSecureString | ConvertFrom-SecureString -AsPlainText
    if ($user -notmatch '^[A-Za-z0-9._@+-]+$' -or -not $password) { throw 'Invalid username or password.' }
    $null = New-Item -ItemType Directory -Force (Split-Path $auth)
    # Restrict the file while it is still empty.
    Set-Content -LiteralPath $auth -Value '' -NoNewline
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $null = icacls $auth /inheritance:r /grant:r "*${sid}:F"
    if ($LASTEXITCODE) { Remove-Item -LiteralPath $auth; throw "Could not restrict $auth; nothing was saved." }
    Set-Content -LiteralPath $auth -Value "$user`n$password`n" -NoNewline
    Get-OvpnProfiles $Provider | ForEach-Object { Update-OvpnAuth $_.FullName }
    "Credentials saved in plain text in $auth (only your user can read it)."
}

function Remove-OvpnLogin([string]$Provider) {
    Remove-Item -LiteralPath (Get-OvpnAuthFile $Provider) -ErrorAction SilentlyContinue
    Get-OvpnProfiles $Provider | ForEach-Object { Update-OvpnAuth $_.FullName }
    "Stored $Provider credentials removed."
}

# Local .ovpn of a server; NordVPN ones are downloaded from its CDN the first time.
function Get-OvpnConfig([string]$Server, [string]$Protocol, [string]$Provider = 'nordvpn') {
    $paths = Get-OvpnPaths
    $file = Join-Path $paths.Config "$Provider-$Server-$Protocol.ovpn"
    if (Test-Path $file) { Update-OvpnAuth $file; return $file }
    if ($Provider -ne 'nordvpn') { throw "Profile not found: $file" }
    $url = "https://downloads.nordcdn.com/configs/files/ovpn_$Protocol/servers/$Server.nordvpn.com.$Protocol.ovpn"
    try { $content = Invoke-RestMethod $url -TimeoutSec 20 }
    catch { throw "Could not download the profile of $Server/$Protocol : $($_.Exception.Message)" }
    if ($content -notmatch '(?m)^client\r?$') { throw "The download for $Server/$Protocol is not an OpenVPN profile." }
    $null = New-Item -ItemType Directory -Force $paths.Config
    Set-Content -LiteralPath $file -Value $content -NoNewline
    Update-OvpnAuth $file
    $file
}

function Select-OvpnItem([string]$Prompt, [string[]]$Items) {
    if (-not (Get-Command fzf -ErrorAction SilentlyContinue)) { throw 'Missing fzf; pass the server: ovpn start es1 udp' }
    $choice = $Items | fzf --prompt "${Prompt}: " --height=50% --border --cycle
    if (-not $choice) { throw 'Selection cancelled.' }
    $choice
}

function Select-OvpnServer([int]$Limit, [string]$Provider) {
    $api = 'https://api.nordvpn.com/v1'
    $providers = @(@('nordvpn') + @(Get-OvpnProfiles | ForEach-Object { ($_.BaseName -split '-')[0] }) | Sort-Object -Unique)
    if ($Provider -eq 'nordvpn' -and $providers.Count -gt 1) { $Provider = Select-OvpnItem 'Provider' $providers }
    $protocol = Select-OvpnItem 'Protocol' 'udp', 'tcp'
    if ($Provider -ne 'nordvpn') {
        $names = @(Get-OvpnProfiles $Provider | Where-Object BaseName -Like "*-$protocol" |
            ForEach-Object { $_.BaseName -replace "^$Provider-" -replace "-$protocol$" })
        if (-not $names) { throw "No $Provider/$protocol profiles in $((Get-OvpnPaths).Config)." }
        return Get-OvpnOptions 'start', (Select-OvpnItem 'Server' $names), $protocol, $Provider
    }
    $countries = Invoke-RestMethod "$api/servers/countries" -TimeoutSec 10
    $name = Select-OvpnItem 'Country' ($countries.name | Sort-Object)
    $id = ($countries | Where-Object name -EQ $name).id
    $query = "filters%5Bcountry_id%5D=$id&filters%5Bservers_technologies%5D%5Bidentifier%5D=openvpn_$protocol&limit=$Limit"
    $servers = @((Invoke-RestMethod "$api/servers/recommendations?$query" -TimeoutSec 10) |
        Sort-Object load |
        ForEach-Object {
            [pscustomobject]@{ Load = $_.load; City = $_.locations[0].country.city.name; Host = $_.hostname -replace '\.nordvpn\.com$' }
        })
    if (-not $servers) { throw "No servers for $name/$protocol." }
    $cities = @($servers.City | Sort-Object -Unique)
    if ($cities.Count -gt 1) {
        $city = Select-OvpnItem 'City' (@('All') + $cities)
        if ($city -ne 'All') { $servers = @($servers | Where-Object City -EQ $city) }
    }
    $row = Select-OvpnItem 'Server' ($servers | ForEach-Object { "load: $($_.Load)%`t$($_.City)`t$($_.Host)" })
    # Same validation as a typed server: the API response is not trusted either.
    Get-OvpnOptions 'start', ($row -split "`t")[-1], $protocol
}

# Our running VPNs. The direct one is the cmd window of the state file with openvpn as its child:
# both survive a PID reused after a reboot, and neither needs elevation to check.
function Get-OvpnActive {
    $paths = Get-OvpnPaths
    $processes = @(Get-CimInstance Win32_Process -Filter "Name='openvpn.exe' OR Name='cmd.exe'")
    $directChild = $null
    if (Test-Path $paths.State) {
        $state = Get-Content $paths.State -Raw | ConvertFrom-Json
        $directChild = $processes | Where-Object { $_.Name -eq 'openvpn.exe' -and $_.ParentProcessId -eq $state.Pid } | Select-Object -First 1
        if ($directChild) { [pscustomobject]@{ Name = $state.Name; Backend = 'direct'; Event = $state.Event } }
    }
    foreach ($process in $processes) {
        if ($process.ProcessId -ne $directChild.ProcessId -and $process.Name -eq 'openvpn.exe' -and
            $process.CommandLine -match '(?<=["\s\\/])([a-z0-9]+-[a-z0-9._-]+-(udp|tcp))\.ovpn') {
            [pscustomobject]@{ Name = $Matches[1]; Backend = 'gui'; Event = $null }
        }
    }
}

function Stop-OvpnActive {
    $active = @(Get-OvpnActive)
    if (-not $active) { return $false }
    $paths = Get-OvpnPaths
    foreach ($vpn in $active) {
        if ($vpn.Backend -eq 'gui') {
            & $paths.Gui --command disconnect $vpn.Name
        } else {
            # Signalling the exit event lets OpenVPN restore routes and DNS; killing it would not.
            if ($vpn.Event -notmatch '^ovpn-exit-[0-9a-f]+$') { throw "Invalid state file: $($paths.State)" }
            $signal = "`$e = [Threading.EventWaitHandle]::OpenExisting('$($vpn.Event)'); `$null = `$e.Set()"
            Start-Process pwsh -Verb RunAs -WindowStyle Hidden -Wait -ArgumentList '-NoProfile', '-Command', "`"$signal`""
        }
    }
    foreach ($try in 1..30) {
        if (-not (Get-OvpnActive)) {
            Remove-Item $paths.State -ErrorAction SilentlyContinue
            $active | ForEach-Object { Write-Host "Disconnected: $($_.Name)" }
            return $true
        }
        Start-Sleep -Milliseconds 500
    }
    throw "Still connected: $((Get-OvpnActive).Name -join ', '). Disconnect it from the tray icon or close its window."
}

function Start-OvpnVpn($Options) {
    $paths = Get-OvpnPaths
    if (-not (Test-Path $paths.Exe)) { throw "OpenVPN not found in $($paths.Exe); install it with winget." }
    if (-not $Options.Server) {
        $picked = Select-OvpnServer $Options.Limit $Options.Provider
        $Options.Server, $Options.Protocol, $Options.Provider = $picked.Server, $picked.Protocol, $picked.Provider
    }
    if ((Get-Service -Name 'WireGuardTunnel$nordwg' -ErrorAction SilentlyContinue).Status -eq 'Running') { throw 'nordwg is connected; run: nordwg stop' }
    $config = Get-OvpnConfig $Options.Server $Options.Protocol $Options.Provider
    $name = [IO.Path]::GetFileNameWithoutExtension($config)
    $null = Stop-OvpnActive
    if ($Options.Backend -eq 'gui') {
        # With the GUI closed, "--command" calls race each other and the connect gets lost.
        if (Get-Process openvpn-gui -ErrorAction SilentlyContinue) {
            Start-Process $paths.Gui -ArgumentList '--command', 'rescan' -Wait
            & $paths.Gui --command connect $name
        } else {
            & $paths.Gui --connect $name
        }
        foreach ($try in 1..20) {
            if ((Get-OvpnActive).Name -contains $name) { break }
            Start-Sleep -Milliseconds 500
        }
        if ((Get-OvpnActive).Name -notcontains $name) { throw "OpenVPN GUI did not start $name; check its tray icon." }
        Write-Host "Connecting $name in OpenVPN GUI; check it with: ovpn status"
        return
    }
    $exitEvent = "ovpn-exit-$([guid]::NewGuid().ToString('N'))"
    # "|| pause" keeps the window open when OpenVPN fails, so the error can be read.
    $command = "/s /c `"`"$($paths.Exe)`" --cd `"$($paths.Config)`" --config `"$config`" --service $exitEvent 0 || pause`""
    $window = Start-Process cmd.exe -ArgumentList $command -Verb RunAs -PassThru
    $null = New-Item -ItemType Directory -Force (Split-Path $paths.State)
    @{ Pid = $window.Id; Name = $name; Event = $exitEvent } | ConvertTo-Json | Set-Content $paths.State
    if (Test-Path (Get-OvpnAuthFile $Options.Provider)) { Write-Host "Connecting $name in its OpenVPN window." }
    else { Write-Host "If it asks for service credentials, enter them in the OpenVPN window ($name)." }
}

# Downloads profiles without connecting, so the GUI tray menu lists them.
function Import-OvpnProfiles($Options) {
    $api = 'https://api.nordvpn.com/v1'
    $countries = @()
    if ($Options.Countries) {
        $countries = Invoke-RestMethod "$api/servers/countries" -TimeoutSec 10
        if ($Options.Countries -notcontains 'all') {
            foreach ($code in $Options.Countries) {
                if ($code -notin $countries.code) { Write-Warning "No NordVPN country: $code" }
            }
            $countries = @($countries | Where-Object code -In $Options.Countries)
        }
    }
    # The least loaded servers depend on the protocol.
    $plan = @(foreach ($protocol in $Options.Protocols) {
        $names = @($Options.Servers)
        foreach ($country in $countries) {
            $query = "filters%5Bcountry_id%5D=$($country.id)&filters%5Bservers_technologies%5D%5Bidentifier%5D=openvpn_$protocol&limit=$($Options.PerCountry)"
            $found = @((Invoke-RestMethod "$api/servers/recommendations?$query" -TimeoutSec 10) |
                ForEach-Object { $_.hostname -replace '\.nordvpn\.com$' } |
                # The API response is not trusted: the name ends up in a URL and a file name.
                Where-Object { $_ -match '^[a-z]{2}(-[a-z]+)?\d+$' })
            if (-not $found) { Write-Warning "No $protocol servers for $($country.name)." }
            $names += $found
        }
        $names | Where-Object { $_ } | Sort-Object -Unique | ForEach-Object { @{ Server = $_; Protocol = $protocol } }
    })
    if (-not $plan) { throw 'Nothing to import.' }
    if ($plan.Count -gt 20 -and -not $Options.Yes -and (Read-Host "Import $($plan.Count) profiles? [y/N]") -ne 'y') { throw 'Cancelled.' }

    $config = (Get-OvpnPaths).Config
    $imported = 0; $existing = 0; $failed = 0
    foreach ($item in $plan) {
        $name = "nordvpn-$($item.Server)-$($item.Protocol)"
        if (Test-Path (Join-Path $config "$name.ovpn")) { "$name (already there)"; $existing++; continue }
        try { $null = Get-OvpnConfig $item.Server $item.Protocol; "$name (new)"; $imported++ }
        catch { Write-Warning $_.Exception.Message; $failed++ }
    }
    $gui = (Get-OvpnPaths).Gui
    if ($imported -and (Test-Path $gui)) { & $gui --command rescan }
    "Imported: $imported, already existed: $existing, failed: $failed."
}

function Remove-OvpnProfile([string]$Name) {
    $file = Join-Path (Get-OvpnPaths).Config "$Name.ovpn"
    if (-not (Test-Path -LiteralPath $file)) { throw "Profile not found: $Name" }
    if ((Get-OvpnActive).Name -contains $Name) { throw "$Name is connected; run ovpn stop first." }
    Remove-Item -LiteralPath $file
    $gui = (Get-OvpnPaths).Gui
    if (Get-Process openvpn-gui -ErrorAction SilentlyContinue) { & $gui --command rescan }
    "Deleted: $Name"
}

function ovpn {
    try {
        $options = Get-OvpnOptions $args
        switch ($options.Command) {
            'start' { Start-OvpnVpn $options }
            'import' { Import-OvpnProfiles $options }
            'delete' { Remove-OvpnProfile $options.Profile }
            'login' { Save-OvpnLogin $options.Provider }
            'logout' { Remove-OvpnLogin $options.Provider }
            'stop' { if (-not (Stop-OvpnActive)) { Write-Host 'VPN disconnected.' } }
            'status' {
                $active = @(Get-OvpnActive)
                if (-not $active) { return 'VPN disconnected.' }
                foreach ($vpn in $active) {
                    if ($vpn.Backend -eq 'direct') { "$($vpn.Name): process running (direct; not tunnel state)"; continue }
                    $log = Join-Path (Get-OvpnPaths).Log "$($vpn.Name).log"
                    $up = (Test-Path $log) -and (Select-String -LiteralPath $log -SimpleMatch 'Initialization Sequence Completed' -Quiet)
                    "$($vpn.Name): $(if ($up) { 'connected' } else { 'connecting' }) (gui)"
                }
            }
            'list' {
                $active = @(Get-OvpnActive).Name
                Get-OvpnProfiles |
                    ForEach-Object { "$($_.BaseName)`t$(if ($_.BaseName -in $active) { 'active' } else { 'imported' })" }
            }
            default {
                @'
Usage: ovpn start [server [udp|tcp [provider]]] [--limit N] [--backend gui|direct]
       ovpn stop
       ovpn status
       ovpn list
       ovpn import [--countries es,de|all] [--servers es114,de920] [--protocol udp|tcp|both]
                   [--per-country N] [--yes]
       ovpn delete <profile>              (a name from ovpn list)
       ovpn login | logout [provider]     (or --provider NAME; default nordvpn)

Other providers: copy their profile to ~\OpenVPN\config as <provider>-<server>-<udp|tcp>.ovpn,
with any certificate files next to it.
import only downloads profiles (the least loaded server per country; default protocol udp).
Without a server, start opens the protocol, country, city and server picker.
--backend (or OVPN_BACKEND): gui (default) connects through OpenVPN GUI; direct runs
openvpn.exe in an elevated window. Both ask for the service credentials unless login stored
them (plain text, both backends, every profile of that provider); logout removes them.
No kill switch.
'@
            }
        }
    } catch {
        Write-Error $_.Exception.Message
    }
}
