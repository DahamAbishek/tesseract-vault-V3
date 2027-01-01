# Exports the Windows release and packs it. From the repository root:
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File godot\tools\build_release.ps1
#
# Needs the Godot 4.8 export templates. Everything goes to godot\build, which
# is not in git.
param([string]$Godot = '', [string]$Source = '', [string]$Out = '')
. "$PSScriptRoot\common.ps1"

$godotExe = Find-Godot $Godot
if (-not $Source) { $Source = $Project }
if (-not $Out) { $Out = Join-Path $Project 'build' }
$version = [regex]::Match((Get-Content "$Source\project.godot" -Raw), 'config/version="([^"]+)"').Groups[1].Value
$name = "TesseractVault-$version-windows-x64"
$folder = Join-Path $Out 'windows'
$zip = Join-Path $Out "$name.zip"

# Only what this script makes itself.
New-Item -ItemType Directory -Force $folder | Out-Null
foreach ($old in 'TesseractVault.exe', 'TesseractVault.console.exe', 'TesseractVault.pck', 'README.txt', 'THIRD_PARTY.txt') {
    if (Test-Path "$folder\$old") { Remove-Item "$folder\$old" }
}
if (Test-Path $zip) { Remove-Item $zip }

$began = Get-Date
$log = Join-Path $Out 'export.log'
# The engine's log goes to the build folder: by default it would land among the
# player's own files. With a window, not --headless: the shader baker needs the real renderer.
$code = Invoke-Program $godotExe @('--log-file', "$Out\engine.log", '--path', $Source, '--export-release', 'Windows Desktop', "$folder\TesseractVault.exe") $log 900
$seconds = [int]((Get-Date) - $began).TotalSeconds
$errors = @(Get-Content $log, "$log.err" | Select-String -Pattern 'ERROR' -CaseSensitive)
if ($code -ne 0 -or -not (Test-Path "$folder\TesseractVault.exe")) { throw "The export failed with code $code. See $log" }
$errors | Select-Object -First 10 | ForEach-Object { Write-Host "export log: $_" }

(Get-Content "$Source\tools\README_release.txt" -Raw).Replace('@VERSION@', $version) -replace "`r?`n", "`r`n" |
    Set-Content "$folder\README.txt" -Encoding ascii -NoNewline
$code = Invoke-Program $godotExe @('--log-file', "$Out\engine.log", '--headless', '--path', $Source, '-s', 'res://tools/make_notices.gd', '--', "--out=$folder\THIRD_PARTY.txt") "$Out\notices.log" 120
if ($code -ne 0) { throw 'THIRD_PARTY.txt could not be written.' }

# The console wrapper is for testing only.
$files = Get-ChildItem $folder -File | Where-Object { $_.Name -notlike '*.console.exe' }
Compress-Archive -Path $files.FullName -DestinationPath $zip -CompressionLevel Optimal
Write-Host ('EXPORT {0} s, {1}' -f $seconds, (($files | ForEach-Object { '{0} {1:n1} MB' -f $_.Name, ($_.Length / 1MB) }) -join ', '))
Write-Host ('ZIP    {0}' -f $zip)
Write-Host ('SIZE   {0:n1} MB' -f ((Get-Item $zip).Length / 1MB))
Write-Host ('SHA256 {0}' -f (Get-FileHash $zip -Algorithm SHA256).Hash)
