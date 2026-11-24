# Restaura um backup criado por backup.ps1.
# O banco atual e preservado em data\backups\pre-restore-<horario>.
param(
    [Parameter(Mandatory = $true)][string]$Backup
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
if (Test-ServicesRunning) {
    throw "Servicos em execucao. Execute .\scripts\stop.ps1 antes de restaurar."
}

$source = Resolve-Path -LiteralPath $Backup
$dbSrc = Join-Path $source "rf4server.db"
if (-not (Test-Path -LiteralPath $dbSrc)) {
    throw "O diretorio de backup nao contem rf4server.db: $source"
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$safety = Join-Path $root "data\backups\pre-restore-$stamp"
New-Item -ItemType Directory -Force -Path (Join-Path $root "data") | Out-Null
New-Item -ItemType Directory -Force -Path $safety | Out-Null

$live = Join-Path $root "data\rf4server.db"
foreach ($suffix in @("", "-wal", "-shm")) {
    $path = "$live$suffix"
    if (Test-Path -LiteralPath $path) {
        Move-Item -LiteralPath $path -Destination (Join-Path $safety (Split-Path -Leaf $path)) -Force
    }
}

foreach ($suffix in @("", "-wal", "-shm")) {
    $src = Join-Path $source ("rf4server.db" + $suffix)
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination ($live + $suffix) -Force
    }
}
Write-Host "Banco restaurado a partir de $source"
Write-Host "Copia anterior em $safety"
