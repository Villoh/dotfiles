# Self-check for nordwg: pwsh -NoProfile -File tests/nordwg.tests.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Documents\PowerShell\Functions\nordwg.ps1')

function Assert-Equal($actual, $expected) {
    if ("$actual" -cne "$expected") { throw "Expected '$expected', got '$actual'" }
}
function Assert-Rejected([scriptblock]$action) {
    try { $null = & $action } catch { return }
    throw "Accepted: $action"
}

# Like the real cmdlet, a JSON array arrives as one object.
function Invoke-RestMethod($Uri) {
    if ($Uri -match '/countries$') { $data = @([pscustomobject]@{ id = 202; code = 'ES' }, [pscustomobject]@{ id = 227; code = 'GB' }) }
    else {
        $script:uri = $Uri
        $data = @(1, 2 | ForEach-Object {
            [pscustomobject]@{
                hostname = "es$_.nordvpn.com"; station = "10.0.0.$_"
                technologies = @(@{ identifier = 'wireguard_udp'; metadata = @(@{ name = 'public_key'; value = ('B' * 43) + '=' }) })
            }
        })
    }
    Write-Output -NoEnumerate $data
}

Assert-Equal (Get-NordWgServer '').Name 'es1'
Assert-Equal (Get-NordWgServer 'ES2').Endpoint '10.0.0.2'
Assert-Equal ($script:uri -match 'country_id%5D=202&') $true
# NordVPN names the United Kingdom "uk", the API calls it GB.
Assert-Rejected { Get-NordWgServer 'uk9' }
Assert-Equal ($script:uri -match 'country_id%5D=227&') $true
foreach ($bad in 'es1;calc', '..\x', 'spain', 'zz') { Assert-Rejected { Get-NordWgServer $bad } }

$key = ('A' * 43) + '='
$conf = New-NordWgConfig $key (Get-NordWgServer 'es1')
foreach ($line in '# es1', "PrivateKey = $key", "PublicKey = $(('B' * 43) + '=')", 'Endpoint = 10.0.0.1:51820', 'AllowedIPs = 0.0.0.0/0', 'Address = 10.5.0.2/32') {
    Assert-Equal (($conf -split "`n") -contains $line) $true
}
Assert-Rejected { New-NordWgConfig "$key`nPostUp = calc" (Get-NordWgServer 'es1') }

'nordwg: ok'
