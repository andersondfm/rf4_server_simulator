# Relatorio de ambiente. Nao altera hosts, certificados, firewall nem o cliente.
param(
    [string]$GamePath = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
Set-Location -LiteralPath $root
$problems = New-Object System.Collections.Generic.List[string]

Write-Host "=== RF4 Sandbox Edition - diagnostico ==="
Write-Host ("Commit: " + (git rev-parse HEAD).Trim())
try {
    Write-Host ("Tag: " + (git describe --tags --exact-match HEAD).Trim())
} catch {
    Write-Host "Tag: este HEAD nao e uma tag exata"
}

$goExe = Get-GoExe
if (-not $goExe) {
    $problems.Add("Go ausente. Execute .\scripts\setup.ps1")
    Write-Host "Go: ausente"
} else {
    Write-Host ("Go: " + $(& $goExe version))
    if (-not (Test-GoVersionAtLeast -GoExe $goExe)) {
        $problems.Add("Go abaixo de 1.27.3")
    }
}

$static = Join-Path $root "server_data\static.sqlite3"
if (Test-Path -LiteralPath $static) {
    $len = (Get-Item -LiteralPath $static).Length
    Write-Host "Estatico: server_data\static.sqlite3 ($len bytes)"
} else {
    $problems.Add("server_data\static.sqlite3 ausente")
    Write-Host "Estatico: ausente"
}

$configPath = Join-Path $root "config.yaml"
if (-not (Test-Path -LiteralPath $configPath)) {
    $problems.Add("config.yaml ausente")
    Write-Host "config.yaml: ausente"
} else {
    $text = Get-Content -LiteralPath $configPath -Raw
    Write-Host "config.yaml: presente"
    foreach ($marker in @(
            "replace-with-shared-random-secret",
            "replace-with-long-random-secret",
            "replace-with-strong-password",
            "change-me",
            "admin123"
        )) {
        if ($text.Contains($marker)) {
            $problems.Add("config.yaml ainda contem o marcador inseguro: $marker")
        }
    }
    if ($text -match '(?m)^  hosts_switch:\s*true\s*$') {
        $problems.Add("launcher.hosts_switch esta true; o launcher pode alterar o arquivo hosts")
    }
    if ($text -match 'login_addr:\s*":443"' -or $text -match 'realtime_addr:\s*":9341"') {
        $problems.Add("login ou realtime escuta em todas as interfaces, nao apenas em 127.0.0.1")
    }
    if ($GamePath -eq "" -and $text -match 'game_path:\s*[''"]([^''"]+)[''"]') {
        $GamePath = $Matches[1]
    }
}

Write-Host "Binarios:"
foreach ($name in @("gateway.exe", "gameserver.exe", "seed.exe", "launcher.exe")) {
    $path = Join-Path $root "bin\$name"
    if (Test-Path -LiteralPath $path) {
        Write-Host ("  ok {0}" -f $path)
    } else {
        Write-Host ("  ausente {0}" -f $name)
    }
}

if ($GamePath) {
    Write-Host "Cliente informado: $GamePath"
    if (Test-Path -LiteralPath $GamePath) {
        $info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($GamePath)
        $ver = $info.FileVersion
        if (-not $ver) { $ver = $info.ProductVersion }
        Write-Host "Versao do arquivo: $ver"
        Write-Host "Versao compativel documentada: 4.0.25034"
        if ($ver -and ($ver -notlike "4.0.25034*")) {
            $problems.Add("A versao lida do executavel ($ver) nao e 4.0.25034. O launcher upstream nao faz esta checagem.")
        }
    } else {
        $problems.Add("Caminho do cliente nao existe: $GamePath")
    }
} else {
    Write-Host "Cliente: caminho nao configurado. Nenhum executavel do jogo foi aberto."
}

Write-Host ""
& (Join-Path $PSScriptRoot "status.ps1")

$db = Join-Path $root "data\rf4server.db"
if (Test-Path -LiteralPath $db) {
    Write-Host ("Banco: data\rf4server.db ({0} bytes)" -f (Get-Item -LiteralPath $db).Length)
} else {
    Write-Host "Banco: ainda nao criado"
}

foreach ($logName in @("gameserver.stderr.log", "gateway.stderr.log")) {
    $log = Join-Path $root "logs\$logName"
    if (Test-Path -LiteralPath $log) {
        Write-Host ""
        Write-Host "---- ultimas linhas de logs\$logName ----"
        Get-Content -LiteralPath $log -Tail 15 -ErrorAction SilentlyContinue
    }
}

Write-Host ""
if ($problems.Count -eq 0) {
    Write-Host "Diagnostico: sem problemas bloqueantes detectados."
    exit 0
}
Write-Host "Problemas:"
foreach ($item in $problems) { Write-Host "  - $item" }
exit 1
