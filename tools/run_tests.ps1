# Roda os testes headless do Godot. Sai com codigo != 0 se algo falhar.
# Uso: .\tools\run_tests.ps1   (defina $env:GODOT_BIN se o Godot estiver em outro lugar)
$ErrorActionPreference = 'Continue'  # stderr do Godot nao pode virar excecao no PS 5.1
$root = Split-Path -Parent $PSScriptRoot
$godot = $env:GODOT_BIN
if (-not $godot) {
    $godot = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
}
if (-not (Test-Path $godot)) { Write-Error "Godot nao encontrado: $godot"; exit 2 }
$project = Join-Path $root 'godot'

# Importa recursos (necessario na primeira vez e depois de arquivos novos).
& $godot --headless --path $project --import 2>&1 | Out-Null

$out = & $godot --headless --path $project -s res://tests/run_tests.gd 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
$out | ForEach-Object { Write-Host $_ }
if ($out -match 'SCRIPT ERROR|Parse Error') {
    Write-Host 'Erro de script encontrado na saida.' -ForegroundColor Red
    if ($code -eq 0) { $code = 1 }
}
exit $code
