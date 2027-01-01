# Tests the packed release the way a stranger gets it: unzipped into a new
# folder, started from somewhere else, with no Godot around and no saved data.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File godot\tools\check_release.ps1
#
# Leave the computer alone meanwhile, on mains power: it measures speed. About
# three minutes. With -Plant it also builds a broken release (without the
# levels) and requires that this check finds it out.
param([string]$Zip = '', [string]$Godot = '', [switch]$Plant)
. "$PSScriptRoot\common.ps1"

# tier: average ms standing still, fps in the worst second, worst frame in ms,
# video memory in MB. From the Phase 2 prompt, with the 15% that run_quality.gd allows.
$Budget = @{ low = 3.5, 120, 20, 2048; medium = 6.0, 90, 25, 2048; high = 10.0, 60, 30, 3072 }
$Tolerance = 0.15
$script:Checks = 0
$script:Failures = 0

function Test-That([bool]$IsRight, [string]$What) {
    $script:Checks++
    if (-not $IsRight) { $script:Failures++; Write-Host "FAIL: $What" }
}

# One self-test with its own Windows profile folder, so that the real one is
# neither read nor changed. Returns the report and the log.
function Start-SelfTest([string]$Game, [string]$Profile, [string]$Name) {
    $elsewhere = Join-Path $Profile 'somewhere else'
    New-Item -ItemType Directory -Force $elsewhere | Out-Null
    $before = $env:APPDATA, $env:Path, $env:TEMP, $env:TMP
    try {
        $env:APPDATA = $Profile
        $env:TEMP = $Profile; $env:TMP = $Profile
        $env:Path = "$env:SystemRoot\System32;$env:SystemRoot"
        $code = Invoke-Program $Game @('--', '--selftest') "$Profile\$Name.out" 240 $elsewhere
    } finally { $env:APPDATA, $env:Path, $env:TEMP, $env:TMP = $before }
    $log = "$Profile\TesseractVault\logs\godot.log"
    $report = Get-ChildItem $Profile -Recurse -Filter selftest.json | Select-Object -First 1
    $text = ''
    if (Test-Path $log) { $text = Get-Content $log -Raw }
    $numbers = $null
    if ($report) { $numbers = Get-Content $report.FullName -Raw | ConvertFrom-Json; Remove-Item $report.FullName }
    return @{ Code = $code; Log = $text; Report = $numbers }
}

function Test-Run($Run, [string]$Name) {
    Test-That ($Run.Code -eq 0) "$Name run: exit code $($Run.Code)"
    Test-That ($Run.Log -ne '') "$Name run: no log file"
    $bad = @($Run.Log -split "`n" | Where-Object { $_ -cmatch 'ERROR|WARNING|FAIL' })
    Test-That ($bad.Count -eq 0) "$Name run: the log has $($bad.Count) problems, first: $($bad | Select-Object -First 1)"
    Test-That ($Run.Log -match 'D3D12') "$Name run: not on D3D12"
    Test-That ($Run.Log -match 'NVIDIA') "$Name run: not on the NVIDIA GPU"
    Test-That ($null -ne $Run.Report) "$Name run: no selftest.json"
    if ($null -eq $Run.Report) { return }
    Test-That ($Run.Report.failures.Count -eq 0) "$Name run: $($Run.Report.failures -join '; ')"
    Test-That ($Run.Report.build -eq 'release') "$Name run: this is a $($Run.Report.build) build"
    Write-Host ('{0}: first menu after {1} ms, worst frame of the first game {2:n1} ms' -f $Name, $Run.Report.first_menu_ms, $Run.Report.first_play_worst_frame_ms)
    foreach ($tier in 'low', 'medium', 'high', 'cinematic') {
        $n = $Run.Report.tiers.$tier
        Write-Host ('{0}: {1,-9} average {2:n2} ms, worst second {3} fps, worst frame {4:n1} ms, memory {5:n0} MB' -f $Name, $tier, $n.average_ms, $n.worst_second_fps, $n.worst_frame_ms, $n.video_memory_mb)
        if (-not $Budget.ContainsKey($tier)) { continue }
        $limit = $Budget[$tier]
        Test-That ($n.average_ms -le $limit[0] * (1 + $Tolerance)) "$Name run: $tier takes $($n.average_ms) ms"
        Test-That ($n.worst_second_fps -ge $limit[1] * (1 - $Tolerance)) "$Name run: $tier has $($n.worst_second_fps) fps in its worst second"
        Test-That ($n.worst_frame_ms -le $limit[2] * (1 + $Tolerance)) "$Name run: $tier has a frame of $($n.worst_frame_ms) ms"
        Test-That ($n.video_memory_mb -le $limit[3]) "$Name run: $tier takes $($n.video_memory_mb) MB"
    }
}

function New-TestFolder {
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('tv_release_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory $folder | Out-Null
    return $folder
}

# --- the release -----------------------------------------------------------------
if (-not $Zip) { $Zip = (Get-ChildItem "$Project\build\TesseractVault-*-windows-x64.zip" | Sort-Object LastWriteTime | Select-Object -Last 1).FullName }
Write-Host "ZIP    $Zip"
Write-Host ('POWER  {0}, {1}' -f $(if ((Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1).PowerOnline) { 'mains' } else { 'BATTERY, or unknown' }), ((powercfg /getactivescheme) -replace '.*\((.*)\).*', '$1'))
$folder = New-TestFolder
Expand-Archive $Zip "$folder\game"
$files = @(Get-ChildItem "$folder\game" -Recurse -File | ForEach-Object { $_.Name })
foreach ($wanted in 'TesseractVault.exe', 'README.txt', 'THIRD_PARTY.txt') { Test-That ($files -contains $wanted) "the zip has no $wanted" }
Test-That (-not ($files -like '*console*')) 'the console wrapper is in the zip'
# Whatever else the export made, such as the .pck or D3D12 files, must be packed too.
foreach ($made in Get-ChildItem (Join-Path (Split-Path $Zip) 'windows') -File) { Test-That ($files -contains $made.Name) "the zip has no $($made.Name)" }
$licences = Get-Content "$folder\game\THIRD_PARTY.txt" -Raw
foreach ($text in 'SIL OPEN FONT LICENSE', 'GODOT ENGINE', 'Permission is hereby granted', 'CC0 1.0') { Test-That ($licences -match $text) "THIRD_PARTY.txt does not hold '$text'" }
$exe = Get-Item "$folder\game\TesseractVault.exe"
Test-That ($exe.VersionInfo.ProductName -eq 'The Tesseract Vault') "the program calls itself '$($exe.VersionInfo.ProductName)'"

Test-Run (Start-SelfTest $exe.FullName "$folder\profile" 'first') 'first'
Test-Run (Start-SelfTest $exe.FullName "$folder\profile" 'second') 'second'

# --- a broken one ------------------------------------------------------------------
if ($Plant) {
    $broken = Join-Path $folder 'broken'
    robocopy $Project "$broken\godot" /E /XD "$Project\build" "$Project\docs" /NFL /NDL /NJH /NJS /NP | Out-Null
    $preset = "$broken\godot\export_presets.cfg"
    $changed = (Get-Content $preset -Raw).Replace('include_filter="data/*.json"', 'include_filter=""').Replace('exclude_filter="', 'exclude_filter="data/*.json, ')
    [IO.File]::WriteAllText($preset, $changed)
    & "$PSScriptRoot\build_release.ps1" -Godot $Godot -Source "$broken\godot" -Out "$broken\build" | Out-Null
    $run = Start-SelfTest "$broken\build\windows\TesseractVault.exe" "$folder\broken_profile" 'broken'
    $found = $run.Code -ne 0 -and ($run.Log -cmatch 'ERROR' -or $null -eq $run.Report)
    Write-Host "PLANTED a build without the levels: exit code $($run.Code), found out: $found"
    Test-That $found 'a build without its levels passes'
}

Remove-Item -Recurse -Force $folder
Write-Host "RELEASE RESULT: $script:Checks checks, $script:Failures failures"
exit [int]($script:Failures -gt 0)
