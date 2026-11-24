# Copia o banco do jogador. Recusa a copia com servicos ligados,
# porque nao ha sqlite3 CLI neste ambiente para um backup online.
param(
    [string]$Destination = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
if (Test-ServicesRunning) {
    throw "Servicos em execucao. Execute .\scripts\stop.ps1 antes do backup."
}

$db = Join-Path $root "data\rf4server.db"
if (-not (Test-Path -LiteralPath $db)) {
    throw "Banco ausente: data\rf4server.db. Rode seed ou .\scripts\start.ps1 uma vez."
}

if ($Destination -eq "") {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $Destination = Join-Path $root "data\backups\rf4server-$stamp"
}
New-Item -ItemType Directory -Force -Path $Destination | Out-Null

$copied = @()
foreach ($suffix in @("", "-wal", "-shm")) {
    $src = "$db$suffix"
    if (Test-Path -LiteralPath $src) {
        $name = Split-Path -Leaf $src
        Copy-Item -LiteralPath $src -Destination (Join-Path $Destination $name) -Force
        $copied += $name
    }
}

$manifest = @{
    created_at = (Get-Date).ToUniversalTime().ToString("o")
    commit     = (git -C $root rev-parse HEAD).Trim()
    files      = $copied
}
$manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Destination "manifest.json") -Encoding utf8
Write-Host "Backup em $Destination"
Write-Host ("Arquivos: " + ($copied -join ", "))
