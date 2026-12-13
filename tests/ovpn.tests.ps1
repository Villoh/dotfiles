# Self-check for the argument parsing of ovpn: pwsh -NoProfile -File tests/ovpn.tests.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Documents\PowerShell\Functions\ovpn.ps1')

function Assert-Equal($actual, $expected) {
    if ("$actual" -cne "$expected") { throw "Expected '$expected', got '$actual'" }
}
function Assert-Rejected([string[]]$arguments) {
    try { $null = Get-OvpnOptions $arguments } catch { return }
    throw "Accepted: $arguments"
}

$env:OVPN_BACKEND = $null
$o = Get-OvpnOptions @('start')
Assert-Equal "$($o.Command)|$($o.Server)|$($o.Protocol)|$($o.Limit)|$($o.Backend)" 'start||tcp|20|gui'
$o = Get-OvpnOptions @('start', 'ES169', 'UDP', '--backend', 'direct', '--limit', '5')
Assert-Equal "$($o.Server)|$($o.Protocol)|$($o.Limit)|$($o.Backend)" 'es169|udp|5|direct'
Assert-Equal (Get-OvpnOptions @('start', 'ch-fr12')).Server 'ch-fr12'
$env:OVPN_BACKEND = 'direct'
Assert-Equal (Get-OvpnOptions @('stop')).Backend 'direct'
$env:OVPN_BACKEND = $null
Assert-Equal (Get-OvpnOptions @()).Command 'help'

Assert-Rejected @('start', '..\evil')
Assert-Rejected @('start', 'es1&calc')
Assert-Rejected @('start', 'es1', 'sctp')
Assert-Rejected @('start', '--limit', '0')
Assert-Rejected @('start', '--backend', 'nm')
$o = Get-OvpnOptions @('start', 'Madrid', 'udp', 'vpnd')
Assert-Equal "$($o.Server)|$($o.Protocol)|$($o.Provider)" 'madrid|udp|vpnd'
foreach ($form in @('login', 'vpnd'), @('login', '--provider', 'vpnd'), @('logout', 'vpnd')) {
    Assert-Equal (Get-OvpnOptions $form).Provider 'vpnd'
}
Assert-Equal (Get-OvpnOptions @('login')).Provider 'nordvpn'
Assert-Rejected @('start', 'es1', 'udp', 'my-vpn')
Assert-Rejected @('start', '..\evil', 'udp', 'vpnd')
Assert-Rejected @('start', 'a&calc', 'udp', 'vpnd')
Assert-Rejected @('login', '..\evil')
Assert-Rejected @('login', 'vpnd', '--provider', 'other')
Assert-Rejected @('stop', '--provider', 'vpnd')
Assert-Rejected @('stop', 'es1')
Assert-Rejected @('bogus')
# PowerShell turns an unquoted es,de into an array argument.
$o = Get-OvpnOptions @('import', '--countries', @('ES', 'de'), '--per-country', '2', '--yes')
Assert-Equal "$($o.Countries)|$($o.Protocols)|$($o.PerCountry)|$($o.Yes)" 'es de|udp|2|True'
$o = Get-OvpnOptions @('import', '--servers', 'es114,de920', '--protocol', 'both')
Assert-Equal "$($o.Servers)|$($o.Protocols)" 'es114 de920|udp tcp'
Assert-Rejected @('import')
Assert-Rejected @('import', '--countries', 'esp')
Assert-Rejected @('import', '--servers', '..\evil')
Assert-Rejected @('import', '--countries', 'es', '--protocol', 'sctp')
Assert-Rejected @('start', '--countries', 'es')
Assert-Equal (Get-OvpnOptions @('login')).Command 'login'
Assert-Equal (Get-OvpnOptions @('logout')).Command 'logout'
$profileText = "client`nauth-user-pass`nverb 3`n"
$withFile = Set-OvpnAuthLine $profileText 'C:\Users\a$1\OpenVPN\credentials'
Assert-Equal $withFile "client`nauth-user-pass `"C:/Users/a`$1/OpenVPN/credentials`"`nverb 3`n"
Assert-Equal (Set-OvpnAuthLine $withFile '') $profileText
foreach ($form in @('import', '--help'), @('import', '--countries', 'es', '-h'), @('start', '--help')) {
    Assert-Equal (Get-OvpnOptions $form).Command 'help'
}

Assert-Equal (Get-OvpnOptions @('delete', 'nordvpn-es260-udp')).Profile 'nordvpn-es260-udp'
Assert-Rejected @('delete')
Assert-Rejected @('delete', '..\credentials')
Assert-Rejected @('delete', 'nordvpn-..\x-udp')
Assert-Rejected @('delete', 'nordvpn-*-udp')

# start takes the names that list prints.
$o = Get-OvpnOptions @('start', 'nordvpn-es212-udp')
Assert-Equal "$($o.Provider)|$($o.Server)|$($o.Protocol)" 'nordvpn|es212|udp'
$o = Get-OvpnOptions @('start', 'vpnd-new-york-tcp')
Assert-Equal "$($o.Provider)|$($o.Server)|$($o.Protocol)" 'vpnd|new-york|tcp'
Assert-Rejected @('start', 'nordvpn-es212-udp', 'tcp')
Assert-Rejected @('start', 'nordvpn-es212-udp', '--provider', 'vpnd')
Assert-Rejected @('start', 'nordvpn-..\evil-udp')

# Invoke-RestMethod hands a JSON array over as one object; the picker needs one row per server.
function Invoke-RestMethod($Uri) {
    if ($Uri -match '/countries$') { $data = @([pscustomobject]@{ id = 1; code = 'ES'; name = 'Spain' }) }
    else {
        $data = @(2, 1 | ForEach-Object {
            [pscustomobject]@{ hostname = "es$_.nordvpn.com"; load = $_; locations = @(@{ country = @{ city = @{ name = 'Madrid' } } }) }
        })
    }
    Write-Output -NoEnumerate $data
}
function Get-OvpnProfiles { }
function Select-OvpnItem($Prompt, $Items) {
    if ($Prompt -eq 'Server') { Assert-Equal @($Items).Count 2 }
    @($Items)[0]
}
Assert-Equal (Select-OvpnServer 20 'nordvpn').Server 'es1'

'ovpn: ok'
