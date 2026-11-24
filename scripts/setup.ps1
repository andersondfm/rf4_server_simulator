# Prepara o ambiente local da RF4 Sandbox Edition.
# Instala o Go apenas em .toolchain/, gera config.yaml local e nao toca em
# hosts, firewall, loja de certificados do Windows nem nos binarios do cliente.
param(
    [string]$GoVersion = "1.27.4",
    [string]$GoSha256 = "178ab98950ac69ab25069307dc6ade79f3816e414cce95b4da166a115cde1e7e"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "_common.ps1")

$root = Get-RepoRoot
Set-Location -LiteralPath $root

function New-UrlSecret {
    $buf = New-Object byte[] 32
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($buf) } finally { $rng.Dispose() }
    return ([Convert]::ToBase64String($buf)).TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

Write-Host "RF4 Sandbox Edition - setup"
Write-Host "Repositorio: $root"
Write-Host "Commit: $((git rev-parse --short HEAD).Trim())"

$static = Join-Path $root "server_data\static.sqlite3"
if (-not (Test-Path -LiteralPath $static)) {
    throw "Biblioteca estatica ausente: server_data\static.sqlite3"
}

$goExe = Get-GoExe
$needDownload = $true
if ($goExe -and (Test-GoVersionAtLeast -GoExe $goExe)) {
    $needDownload = $false
    Write-Host "Go encontrado: $(& $goExe version)"
}

if ($needDownload) {
    $tool = Join-Path $root ".toolchain"
    New-Item -ItemType Directory -Force -Path $tool | Out-Null
    $zip = Join-Path $tool "go$GoVersion.windows-amd64.zip"
    if (-not (Test-Path -LiteralPath $zip)) {
        $url = "https://go.dev/dl/go$GoVersion.windows-amd64.zip"
        Write-Host "Baixando $url"
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    }
    $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
    if ($hash -ne $GoSha256.ToLower()) {
        throw "SHA256 do Go nao confere. Esperado $GoSha256, obtido $hash"
    }
    $expected = Join-Path $tool "go\bin\go.exe"
    if (-not (Test-Path -LiteralPath $expected)) {
        Write-Host "Extraindo toolchain em .toolchain\go"
        Expand-Archive -LiteralPath $zip -DestinationPath $tool -Force
    }
    $goExe = $expected
    if (-not (Test-GoVersionAtLeast -GoExe $goExe)) {
        throw "A toolchain local nao atende Go >= 1.27.3: $(& $goExe version)"
    }
    Write-Host "Go local: $(& $goExe version)"
}

foreach ($dir in @("data", "data\run", "data\backups", "logs", "certs", "bin")) {
    New-Item -ItemType Directory -Force -Path (Join-Path $root $dir) | Out-Null
}

$configPath = Join-Path $root "config.yaml"
if (Test-Path -LiteralPath $configPath) {
    Write-Host "config.yaml ja existe; segredos nao foram regenerados."
} else {
    $psk = New-UrlSecret
    $jwt = New-UrlSecret
    $password = New-UrlSecret
    $yaml = @"
# Configuracao local da RF4 Sandbox Edition.
# Gerada por scripts/setup.ps1. Este arquivo esta no .gitignore.
# Escuta apenas em 127.0.0.1. hosts_switch permanece desligado.

env: dev
log:
  level: info
  format: text

launcher:
  game_path: ""
  game_region: "CN"
  hosts_switch: false

sqlite:
  path: "data/rf4server.db"
  static_path: "server_data/static.sqlite3"

gateway:
  login_addr: "127.0.0.1:443"
  login_compat_addr: "127.0.0.1:7515"
  realtime_addr: "127.0.0.1:9341"
  cert_file: "certs/server.crt"
  key_file: "certs/server.key"
  advertise_host: "127.0.0.1"
  advertise_port: 9341
  region: "CN"
  server_name: "RF4_566"
  login_domain: "api.rf4game.ru"
  max_conns: 512
  ack_client_frames: true
  transport_keepalive_sec: 5.0
  obs_addr: "127.0.0.1:9501"
  tunnel:
    addr: "127.0.0.1:9401"
    psk: "$psk"
  token_ttl_days: 365
  userid_start: 1000001
  bite_probability: 1.0
  bite_delay_scale: 1.0
  bite_delay_fixed: 0
  keepalive_interval_sec: 5.0

game:
  tunnel:
    addr: "127.0.0.1:9401"
    psk: "$psk"
  obs_addr: "127.0.0.1:9502"
  default_userid: 1000001
  keepalive_interval_sec: 5.0

admin:
  http_addr: "127.0.0.1:8080"
  jwt_secret: "$jwt"
  obs_addr: "127.0.0.1:9503"
  username: "admin"
  password: "$password"
"@
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($configPath, $yaml, $utf8)
    $cred = Join-Path $root "data\admin-credentials.txt"
    $credText = @"
username=admin
password=$password
painel_padrao=http://127.0.0.1:9500/admin/  (somente com launcher)
painel_debug=http://127.0.0.1:8080/         (somente com cmd/admin)
"@
    [System.IO.File]::WriteAllText($cred, $credText, $utf8)
    Write-Host "config.yaml criado. Credencial do painel gravada em data\admin-credentials.txt"
}

Write-Host ""
Write-Host "Nenhuma alteracao global foi aplicada."
Write-Host "Ainda nao feito, e so deve ser feito com a sua confirmacao:"
Write-Host "  1. Apontar api.rf4game.ru e api.rf4game.com para 127.0.0.1 no arquivo hosts."
Write-Host "  2. Confiar no certificado local certs\server.crt na loja de raizes."
Write-Host "  3. Liberar a porta 443, se o Windows recusar o bind sem elevacao."
Write-Host "O cliente do jogo nao foi procurado nem modificado."
Write-Host "Proximo passo: .\scripts\build.ps1"
