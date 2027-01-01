# Runs every test and prints one line for each. From the repository root:
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File godot\tools\run_tests.ps1
#
# Keep the windows that open in peace. The speed tests are not part of it: they
# need the computer for themselves (see docs\TESTING.md).
param([string]$Godot = '', [int]$AtOnce = 4)
. "$PSScriptRoot\common.ps1"

$godotExe = Find-Godot $Godot
$out = Join-Path ([IO.Path]::GetTempPath()) ('tv_tests_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $out | Out-Null
$picture = @('--fixed-fps', '60', '--resolution', '1920x1080', '--', '--deterministic')
# name, runner, needs a window, arguments. The slowest first.
$tests = @(
    @('ui_screens', 'ui', $true, ($picture + '--part=screens')), @('readability_low', 'readability', $true, ($picture + '--tiers=low,medium')),
    @('readability_high', 'readability', $true, ($picture + '--tiers=high,cinematic')), @('quality', 'quality', $true, $picture),
    @('ui_flow', 'ui', $true, ($picture + '--part=flow')), @('play_high', 'play', $true, @('--', '--quality=high')),
    @('lighting', 'lighting', $false, @('--')),
    @('save', 'save', $false, @('--fixed-fps', '60', '--', '--deterministic')), @('audio', 'audio', $false, @('--fixed-fps', '60', '--', '--deterministic')),
    @('kit', 'kit', $false, @('--')), @('vision', 'vision', $false, @('--')), @('parity', 'parity', $false, @('--')), @('unit', 'unit', $false, @('--')),
    @('smoke', 'scene_smoke', $false, @('--')), @('orbit', 'orbit', $false, @('--')), @('assets', 'assets', $false, @('--')), @('anim', 'anim', $false, @('--')))
# These look at the real window or at single frames, or write the same pictures
# as a test above (play), and run alone.
$alone = @(@('play_low', 'play', $true, @('--', '--quality=low')), @('settings', 'settings', $true, @('--', '--deterministic')), @('gi', 'gi', $true, $picture))
$script:Failed = 0

# The tests' own profile folder: the real one must not change.
$env:APPDATA = Join-Path $out 'appdata'
New-Item -ItemType Directory $env:APPDATA | Out-Null

function Start-Test($Test) {
    $arguments = @('--path', "`"$Project`"", '-s', "res://tests/run_$($Test[1]).gd")
    if (-not $Test[2]) { $arguments = @('--headless') + $arguments }
    $arguments += $Test[3] + "`"--data-dir=$out\data_$($Test[0])`""
    $process = Start-Process $godotExe $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput "$out\$($Test[0]).txt" -RedirectStandardError "$out\$($Test[0]).err"
    return @{ Name = $Test[0]; Process = $process }
}

function Show-Result($Running) {
    $lines = @(Get-Content "$out\$($Running.Name).txt")
    $result = $lines | Where-Object { $_ -match 'RESULT: \d+ checks, \d+ failures' } | Select-Object -Last 1
    if (-not $result) { $result = 'no result: it crashed or was stopped' }
    if ($result -notmatch ' 0 failures') { $script:Failed++; $lines | Where-Object { $_ -match '^FAIL' } | Select-Object -First 5 | ForEach-Object { Write-Host "    $_" } }
    Write-Host ('{0,-17} {1}' -f $Running.Name, $result)
}

function Invoke-Tests($Tests, [int]$Width) {
    $waiting = [Collections.Queue]::new($Tests)
    $running = @()
    while ($waiting.Count -or $running.Count) {
        while ($waiting.Count -and $running.Count -lt $Width) { $running += Start-Test $waiting.Dequeue() }
        Start-Sleep -Milliseconds 300
        $running | Where-Object { $_.Process.HasExited } | ForEach-Object { Show-Result $_ }
        $running = @($running | Where-Object { -not $_.Process.HasExited })
    }
}

Invoke-Tests $tests $AtOnce
Invoke-Tests $alone 1
Write-Host "Output: $out"
Write-Host "TESTS RESULT: $($tests.Count + $alone.Count) runners, $script:Failed failed"
exit [int]($script:Failed -gt 0)
