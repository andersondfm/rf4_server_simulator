# Encerra somente os processos cujo executavel esta em bin\ deste repositorio.
# O proprio supervisor do upstream usa Process.Kill e considera o WAL do SQLite seguro.
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
$procs = @(Get-ManagedProcesses)
if ($procs.Count -eq 0) {
    Write-Host "Nenhum processo deste repositorio esta em execucao."
} else {
    # gateway primeiro, gameserver por ultimo: o processo que grava o mundo sai depois.
    $order = @("launcher.exe", "admin.exe", "gateway.exe", "gameserver.exe", "seed.exe")
    foreach ($name in $order) {
        foreach ($proc in ($procs | Where-Object { $_.Name -eq $name })) {
            Write-Host ("Encerrando {0} PID {1}" -f $proc.Name, $proc.ProcessId)
            Stop-ManagedProcess -Process $proc | Out-Null
        }
    }
}

$deadline = (Get-Date).AddSeconds(10)
do {
    Start-Sleep -Milliseconds 300
    $left = @(Get-ManagedProcesses)
} while ($left.Count -gt 0 -and (Get-Date) -lt $deadline)

$left = @(Get-ManagedProcesses)
if ($left.Count -gt 0) {
    $ids = ($left | ForEach-Object { $_.ProcessId }) -join ", "
    throw "Ainda em execucao: $ids"
}

Get-ChildItem -LiteralPath (Join-Path $root "data\run") -Filter "*.pid" -ErrorAction SilentlyContinue |
    Remove-Item -Force -ErrorAction SilentlyContinue
Write-Host "Servicos encerrados."
