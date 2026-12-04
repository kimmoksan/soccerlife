# Run Godot with no visible window (console window hidden) and print its output.
# Usage: powershell -NoProfile -File tools/run_godot.ps1 --headless --path . --script res://tests/test_city.gd
param([Parameter(ValueFromRemainingArguments = $true)] [string[]] $GodotArgs)
$exe = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_win64_console.exe" -ErrorAction SilentlyContinue |
    Select-Object -First 1 -ExpandProperty FullName
if (-not $exe) { throw "Godot console exe not found" }
$out = [IO.Path]::GetTempFileName(); $err = [IO.Path]::GetTempFileName()
$quoted = $GodotArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
# No -Wait: it waits for the whole child tree (console exe spawns the GUI exe) and can hang.
$p = Start-Process $exe -ArgumentList $quoted -WindowStyle Hidden -PassThru -WorkingDirectory (Get-Location) -RedirectStandardOutput $out -RedirectStandardError $err
# Time limit (seconds): env RUN_GODOT_TIMEOUT, default 1800. Long lab runs set it higher.
$limit = if ($env:RUN_GODOT_TIMEOUT) { [int]$env:RUN_GODOT_TIMEOUT } else { 1800 }
if (-not $p.WaitForExit($limit * 1000)) {
    taskkill /PID $p.Id /T /F | Out-Null  # kill the whole tree (console exe + GUI exe)
    Get-Content $out, $err
    Remove-Item $out, $err -ErrorAction SilentlyContinue
    Write-Output "run_godot: TIMEOUT after $limit s (killed)"
    exit 124
}
Get-Content $out, $err
Remove-Item $out, $err -ErrorAction SilentlyContinue
exit $p.ExitCode
