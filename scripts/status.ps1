# Mostra processos locais, portas e saude HTTP. Nao altera nada.
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
Write-Host "Repositorio: $root"

$procs = @(Get-ManagedProcesses)
if ($procs.Count -eq 0) {
    Write-Host "Processos: nenhum executavel de bin\ em execucao."
} else {
    Write-Host "Processos:"
    foreach ($proc in $procs) {
        Write-Host ("  {0} PID {1} {2}" -f $proc.Name, $proc.ProcessId, $proc.ExecutablePath)
    }
}

Write-Host "Portas em 127.0.0.1:"
foreach ($item in (Get-ListenPorts)) {
    $open = Test-TcpPort -Port $item.Port
    $state = $(if ($open) { "aberta" } else { "fechada" })
    Write-Host ("  {0,-22} {1,-5} {2}" -f $item.Name, $item.Port, $state)
}

$checks = @(
    "http://127.0.0.1:9502/healthz",
    "http://127.0.0.1:9502/readyz",
    "http://127.0.0.1:9501/healthz",
    "http://127.0.0.1:9501/readyz",
    "http://127.0.0.1:9500/api/status"
)
Write-Host "HTTP:"
foreach ($url in $checks) {
    $result = Get-HttpText -Url $url
    $body = ($result.Body -replace '\s+', ' ')
    if ($body.Length -gt 180) { $body = $body.Substring(0, 180) }
    Write-Host ("  {0} -> {1} {2}" -f $url, $result.Status, $body)
}
