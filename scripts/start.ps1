# Sobe os servicos locais.
# Padrao: gameserver e depois gateway, sem launcher e sem alterar hosts.
# -Launcher usa o supervisor grafico do upstream (bin\launcher.exe).
param(
    [switch]$Launcher
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
Set-Location -LiteralPath $root

if (-not (Test-Path -LiteralPath (Join-Path $root "config.yaml"))) {
    throw "config.yaml ausente. Execute .\scripts\setup.ps1"
}
foreach ($name in @("gameserver.exe", "gateway.exe")) {
    if (-not (Test-Path -LiteralPath (Join-Path $root "bin\$name"))) {
        throw "bin\$name ausente. Execute .\scripts\build.ps1"
    }
}
if (Test-ServicesRunning) {
    throw "Ja existe um processo deste repositorio em bin\. Execute .\scripts\status.ps1 ou .\scripts\stop.ps1"
}

New-Item -ItemType Directory -Force -Path (Join-Path $root "logs") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $root "data") | Out-Null

if ($Launcher) {
    if (-not (Test-Path -LiteralPath (Join-Path $root "bin\launcher.exe"))) {
        throw "bin\launcher.exe ausente. Execute .\scripts\build.ps1"
    }
    Write-Host "Iniciando bin\launcher.exe"
    Write-Host "O launcher do upstream consulta version.json em servidores externos."
    Write-Host "hosts_switch no config.yaml local permanece false; o hosts nao sera alterado."
    $proc = Start-Process -FilePath (Join-Path $root "bin\launcher.exe") -WorkingDirectory $root -PassThru
    Set-Content -LiteralPath (Join-Path (Get-RunDir) "launcher.pid") -Value $proc.Id -Encoding ascii
    Write-Host "launcher PID $($proc.Id)"
    Write-Host "Painel esperado: http://127.0.0.1:9500/"
    return
}

function Start-ServiceProcess {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$HealthUrl
    )
    $exe = Join-Path $root "bin\$Name.exe"
    $stdout = Join-Path $root "logs\$Name.stdout.log"
    $stderr = Join-Path $root "logs\$Name.stderr.log"
    $proc = Start-Process -FilePath $exe `
        -ArgumentList @("-config", "config.yaml") `
        -WorkingDirectory $root `
        -RedirectStandardOutput $stdout `
        -RedirectStandardError $stderr `
        -WindowStyle Hidden `
        -PassThru
    Set-Content -LiteralPath (Join-Path (Get-RunDir) "$Name.pid") -Value $proc.Id -Encoding ascii
    Write-Host "$Name PID $($proc.Id); aguardando $HealthUrl"
    $deadline = (Get-Date).AddSeconds(25)
    do {
        Start-Sleep -Milliseconds 400
        if ($proc.HasExited) {
            $tail = ""
            if (Test-Path -LiteralPath $stderr) {
                $tail = (Get-Content -LiteralPath $stderr -Tail 20 -ErrorAction SilentlyContinue) -join "`n"
            }
            throw "$Name encerrou com codigo $($proc.ExitCode). stderr:`n$tail"
        }
        $health = Get-HttpText -Url $HealthUrl
        if ($health.Ok -and $health.Status -eq 200) {
            Write-Host "$Name healthz ok"
            return
        }
    } while ((Get-Date) -lt $deadline)
    throw "$Name nao ficou saudavel em 25s. Veja logs\$Name.stderr.log"
}

# Ordem do supervisor upstream: gameserver (tunel) e depois gateway.
try {
    Start-ServiceProcess -Name "gameserver" -HealthUrl "http://127.0.0.1:9502/healthz"
    Start-ServiceProcess -Name "gateway" -HealthUrl "http://127.0.0.1:9501/healthz"
} catch {
    Write-Host "Falha na inicializacao. Encerrando processos deste repositorio."
    & (Join-Path $PSScriptRoot "stop.ps1")
    throw
}

$readyGame = Get-HttpText -Url "http://127.0.0.1:9502/readyz"
$readyGw = Get-HttpText -Url "http://127.0.0.1:9501/readyz"
Write-Host ("gameserver readyz: {0} {1}" -f $readyGame.Status, ($readyGame.Body -replace '\s+$', ''))
Write-Host ("gateway readyz: {0} {1}" -f $readyGw.Status, ($readyGw.Body -replace '\s+$', ''))
if (-not $readyGame.Ok -or -not $readyGw.Ok) {
    throw "Um servico respondeu ao healthz, mas nao ficou ready. Veja .\scripts\diagnostics.ps1"
}
Write-Host "Servicos locais prontos. O cliente do jogo nao foi iniciado."
Write-Host "O painel em :9500 nao sobe neste modo. Use -Launcher para o controle grafico do upstream."
