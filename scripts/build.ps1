# Compila os binarios oficiais a partir do codigo desta arvore.
# Delega ao build.ps1 da raiz, que e o caminho documentado do upstream.
param(
    [switch]$OfflineTools
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
Set-Location -LiteralPath $root

$goExe = Get-GoExe
if (-not $goExe) {
    throw "Go nao encontrado. Execute .\scripts\setup.ps1"
}
if (-not (Test-GoVersionAtLeast -GoExe $goExe)) {
    throw "Go insuficiente ($(& $goExe version)). O projeto exige 1.27.3 ou superior."
}
Add-GoToPath -GoExe $goExe
Write-Host "Usando $(& go version)"

if ($OfflineTools) {
    $missing = @()
    foreach ($cmd in @("import-character", "local-membership", "local-launcher")) {
        if (-not (Test-Path -LiteralPath (Join-Path $root "cmd\$cmd"))) {
            $missing += $cmd
        }
    }
    if ($missing.Count -gt 0) {
        throw ("-OfflineTools pedido, mas estes comandos nao existem nesta tag: " + ($missing -join ", "))
    }
}

$build = Join-Path $root "build.ps1"
if ($OfflineTools) {
    & $build -OfflineTools
} else {
    & $build
}
if ($LASTEXITCODE -ne 0) {
    throw "build.ps1 da raiz terminou com codigo $LASTEXITCODE"
}

$required = @("gateway.exe", "gameserver.exe", "seed.exe", "launcher.exe")
foreach ($name in $required) {
    $path = Join-Path $root "bin\$name"
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Binario ausente apos a compilacao: bin\$name"
    }
    Write-Host "ok $path"
}
