# Self-check for dot_config/aether-theme/yapfast.ps1: pwsh -NoProfile -File tests/yapfast-theme.ps1
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot '..\dot_config\aether-theme\yapfast.ps1'
$dir = Join-Path ([IO.Path]::GetTempPath()) "yapfast-theme-$PID"
$layout = Join-Path $dir 'layout.json'
$theme = Join-Path $dir 'yapfast.json'
$plum = '{"id":"custom:2","name":"Plum","base":"yap","dark":true,"colours":{}}'
$fixture = '{"theme":null,"zoom":null,"pinned":[],"first_version":"0.4.1","custom_themes":[' + $plum + ']}'

function Assert-That($condition, [string]$message) { if (-not $condition) { throw "FAIL: $message" } }
function Set-Theme([string]$chat) { Set-Content $theme ('{"name":"Aether","base":"yap","dark":true,"colours":{"chat":"' + $chat + '"}}') }
function Invoke-Merge([string]$process = 'no-such-process') {
    pwsh -NoProfile -File $script -ThemePath $theme -LayoutPath $layout -ProcessName $process 2>&1 | Out-Null
    $LASTEXITCODE
}
function Get-Layout { Get-Content -Raw $layout | ConvertFrom-Json -AsHashtable }

New-Item -ItemType Directory -Force $dir | Out-Null
try {
    # First run
    Set-Content $layout $fixture
    Set-Theme '#101010'
    Assert-That ((Invoke-Merge) -eq 0) 'first run exits 0'
    $result = Get-Layout
    Assert-That ($result.theme -eq 'custom:3') 'theme is selected with the next free id'
    Assert-That ((Get-Content -Raw $layout).Contains($plum)) 'other custom themes are unchanged'
    Assert-That (($result.custom_themes | Where-Object name -EQ 'Aether').colours.chat -eq '#101010') 'colours are merged'
    Assert-That ((Get-Content -Raw $layout).Contains('"zoom":null')) 'null settings survive'
    Assert-That ((Get-Content -Raw $layout).Contains('"pinned":[]')) 'empty arrays survive'

    # Second run
    Set-Theme '#202020'
    Assert-That ((Invoke-Merge) -eq 0) 'second run exits 0'
    $aether = @((Get-Layout).custom_themes | Where-Object name -EQ 'Aether')
    Assert-That ($aether.Count -eq 1) 'only one Aether theme'
    Assert-That ($aether[0].id -eq 'custom:3') 'the id is kept'
    Assert-That ($aether[0].colours.chat -eq '#202020') 'the colours are updated'

    # No custom themes
    Set-Content $layout '{"theme":null,"custom_themes":[]}'
    Assert-That ((Invoke-Merge) -eq 0) 'empty list exits 0'
    Assert-That ((Get-Content -Raw $layout) -match '"custom_themes":\[\{') 'custom_themes stays an array'
    Assert-That ((Get-Layout).theme -eq 'custom:1') 'first id is custom:1'

    # Broken layout
    Set-Content $layout '{broken'
    $hash = (Get-FileHash $layout).Hash
    Assert-That ((Invoke-Merge) -ne 0) 'broken layout fails'
    Assert-That ((Get-FileHash $layout).Hash -eq $hash) 'broken layout is untouched'

    # Broken theme
    Set-Content $layout $fixture
    $hash = (Get-FileHash $layout).Hash
    Set-Content $theme '{broken'
    Assert-That ((Invoke-Merge) -ne 0) 'broken theme fails'
    Assert-That ((Get-FileHash $layout).Hash -eq $hash) 'layout is untouched by a broken theme'

    # Missing theme
    Remove-Item $theme
    Assert-That ((Invoke-Merge) -eq 0) 'missing theme exits 0'
    Assert-That ((Get-FileHash $layout).Hash -eq $hash) 'layout is untouched without a theme'

    # Missing layout
    Remove-Item $layout
    Set-Theme '#101010'
    Assert-That ((Invoke-Merge) -eq 0) 'missing layout exits 0'
    Assert-That (-not (Test-Path $layout)) 'missing layout is not created'

    # Waits for the app to exit
    Set-Content $layout $fixture
    $app = Start-Process ping -ArgumentList '-n', '5', '127.0.0.1' -WindowStyle Hidden -PassThru
    Assert-That ((Invoke-Merge 'ping') -eq 0) 'waiting run exits 0'
    Assert-That $app.HasExited 'returns only after the app exits'
    Assert-That ((Get-Layout).theme -eq 'custom:3') 'applies after waiting'

    'PASS'
} finally {
    Remove-Item -Recurse -Force $dir
}
