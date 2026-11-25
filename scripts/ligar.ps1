# Abre o launcher local. Se ele ja estiver no ar, so mostra o painel.
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
$exe = Join-Path $root "bin\launcher.exe"
if (-not (Test-Path -LiteralPath $exe)) {
    throw "Nao achei bin\launcher.exe. Rode antes .\scripts\build.ps1"
}

$running = @(Get-CimInstance Win32_Process -Filter "Name = 'launcher.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.ExecutablePath -eq $exe })
if ($running.Count -eq 0) {
    Start-Process -FilePath $exe -WorkingDirectory $root | Out-Null
    Write-Host "Servidor ligado. O icone fica na bandeja, ao lado do relogio."
} else {
    Write-Host "O servidor ja estava ligado."
}

Start-Process "http://127.0.0.1:9500/" | Out-Null
Write-Host "Painel: http://127.0.0.1:9500/"
Write-Host "Para entrar no jogo, use o botao Comecar o jogo nesse painel."
