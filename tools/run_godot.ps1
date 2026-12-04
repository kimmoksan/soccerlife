# Run Godot with no visible window (console window hidden) and print its output.
# Usage: powershell -NoProfile -File tools/run_godot.ps1 --headless --path . --script res://tests/test_city.gd
param([Parameter(ValueFromRemainingArguments = $true)] [string[]] $GodotArgs)
$exe = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_win64_console.exe" -ErrorAction SilentlyContinue |
    Select-Object -First 1 -ExpandProperty FullName
if (-not $exe) { throw "Godot console exe not found" }
$out = [IO.Path]::GetTempFileName(); $err = [IO.Path]::GetTempFileName()
$quoted = $GodotArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
$p = Start-Process $exe -ArgumentList $quoted -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
Get-Content $out, $err
Remove-Item $out, $err -ErrorAction SilentlyContinue
exit $p.ExitCode
