# Shared by the scripts in this folder. Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$Project = Split-Path -Parent $PSScriptRoot

function Find-Godot([string]$Given) {
    $places = @($Given, $env:GODOT_CONSOLE, "$HOME\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe")
    foreach ($place in $places) { if ($place -and (Test-Path $place)) { return $place } }
    throw 'Godot was not found. Give the console build with -Godot <path>.'
}

# Runs a program, waits for it, and returns its exit code. Output goes to a file.
# -1 means that it had to be stopped.
function Invoke-Program([string]$File, [string[]]$Arguments, [string]$Output, [int]$Seconds, [string]$Folder = $Project) {
    $quoted = $Arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
    $process = Start-Process -FilePath $File -ArgumentList $quoted -WorkingDirectory $Folder -PassThru -NoNewWindow `
        -RedirectStandardOutput $Output -RedirectStandardError "$Output.err"
    # Without this the exit code is lost once the process has gone.
    $null = $process.Handle
    if (-not $process.WaitForExit($Seconds * 1000)) { $process.Kill(); return -1 }
    $process.WaitForExit()
    return $process.ExitCode
}
