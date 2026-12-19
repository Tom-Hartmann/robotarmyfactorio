# Run from a checkout with Windows PowerShell or pwsh.
param(
    [switch]$NoRadar,
    [string]$FactorioRoot = 'C:\Program Files (x86)\Steam\steamapps\common\Factorio',
    [string]$Repo = (Split-Path -Parent $PSScriptRoot)
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $FactorioRoot 'bin\x64\factorio.exe'
$work = Join-Path ([IO.Path]::GetTempPath()) ("robotarmy-" + [guid]::NewGuid())
Write-Host "Test files and logs in $work"
$mod = "$work\mods\robotarmy"
New-Item -ItemType Directory -Path $mod,"$work\write" -Force | Out-Null
Get-ChildItem $Repo -Exclude .git,tests | Copy-Item -Destination $mod -Recurse
if ($NoRadar) {
    # Remove even the droids' own radar in the isolated test copy.
    Add-Content "$mod\data.lua" -Value "`ndata.raw.unit['terminator'].radar_range = 0"
    Add-Content "$mod\control.lua" -Value "`nlocal testNoRadar = true"
}
$config = "$work\config.ini"
"[path]`nread-data=$FactorioRoot\data`nwrite-data=$work\write" | Set-Content $config -Encoding ascii
$options = @('--config',$config,'--mod-directory',"$work\mods")
$save = "$work\test.zip"
& $exe @options --create $save --map-gen-seed 12345 | Out-Host
if ($LASTEXITCODE -ne 0 -or !(Test-Path $save)) { throw "Map creation failed" }

# A generated benchmark save has no players. Substitute only the follow target lookup.
$engine = "$mod\robolib\ManualOrders.lua"
(Get-Content $engine -Raw).Replace('game.get_player(order.player_index)', 'get_test_player(order.player_index)') |
    Set-Content $engine -Encoding utf8
Add-Content "$mod\control.lua" -Value ("`n" + (Get-Content "$PSScriptRoot\manual-orders.lua" -Raw))
& $exe @options --benchmark $save --benchmark-ticks 16600 --benchmark-runs 1 |
    Tee-Object -FilePath "$work\benchmark.log" | Out-Host
if ($LASTEXITCODE -ne 0 -or !(Select-String -Quiet -Path "$work\benchmark.log" -Pattern 'TEST completed')) {
    throw "Manual order tests failed"
}
