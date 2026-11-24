# Funcoes compartilhadas pelos scripts locais da RF4 Sandbox Edition.
# Nao altera hosts, firewall, loja de certificados do Windows nem o cliente do jogo.
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Get-RepoRoot {
    return (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
}

function Get-GoExe {
    $root = Get-RepoRoot
    $local = Join-Path $root ".toolchain\go\bin\go.exe"
    if (Test-Path -LiteralPath $local) {
        return $local
    }
    $cmd = Get-Command go -ErrorAction SilentlyContinue
    if ($cmd) {
        return $cmd.Source
    }
    return $null
}

function Test-GoVersionAtLeast {
    param(
        [Parameter(Mandatory = $true)][string]$GoExe,
        [int]$Major = 1,
        [int]$Minor = 27,
        [int]$Patch = 3
    )
    $out = & $GoExe version 2>&1 | Out-String
    if ($out -notmatch 'go(\d+)\.(\d+)(?:\.(\d+))?') {
        return $false
    }
    $maj = [int]$Matches[1]
    $min = [int]$Matches[2]
    $pat = 0
    if ($Matches[3]) { $pat = [int]$Matches[3] }
    if ($maj -ne $Major) { return $maj -gt $Major }
    if ($min -ne $Minor) { return $min -gt $Minor }
    return $pat -ge $Patch
}

function Add-GoToPath {
    param([Parameter(Mandatory = $true)][string]$GoExe)
    $bin = Split-Path -Parent $GoExe
    if (($env:PATH -split ';') -notcontains $bin) {
        $env:PATH = "$bin;$env:PATH"
    }
}

function Get-RunDir {
    $dir = Join-Path (Get-RepoRoot) "data\run"
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
    return $dir
}

function Get-ManagedExeNames {
    return @("gameserver.exe", "gateway.exe", "launcher.exe", "admin.exe", "seed.exe")
}

function Get-ManagedProcesses {
    $rootBin = (Join-Path (Get-RepoRoot) "bin").TrimEnd('\')
    $names = Get-ManagedExeNames
    $found = @()
    foreach ($name in $names) {
        $procs = @(Get-CimInstance Win32_Process -Filter "Name = '$name'" -ErrorAction SilentlyContinue)
        foreach ($proc in $procs) {
            if (-not $proc.ExecutablePath) { continue }
            $exeDir = (Split-Path -Parent $proc.ExecutablePath).TrimEnd('\')
            if ($exeDir -eq $rootBin) {
                $found += $proc
            }
        }
    }
    return $found
}

function Test-ServicesRunning {
    return @((Get-ManagedProcesses)).Count -gt 0
}

function Get-ListenPorts {
    # Portas documentadas em docs/deploy.md e config.example.yaml.
    return @(
        @{ Name = "gateway-login"; Port = 443 },
        @{ Name = "gateway-login-compat"; Port = 7515 },
        @{ Name = "gateway-realtime"; Port = 9341 },
        @{ Name = "gameserver-tunnel"; Port = 9401 },
        @{ Name = "launcher"; Port = 9500 },
        @{ Name = "gateway-obs"; Port = 9501 },
        @{ Name = "gameserver-obs"; Port = 9502 },
        @{ Name = "admin-http"; Port = 8080 },
        @{ Name = "admin-obs"; Port = 9503 }
    )
}

function Test-TcpPort {
    param([Parameter(Mandatory = $true)][int]$Port)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $iar = $client.BeginConnect("127.0.0.1", $Port, $null, $null)
        $ok = $iar.AsyncWaitHandle.WaitOne(400, $false)
        if (-not $ok) { return $false }
        $client.EndConnect($iar)
        return $true
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Get-HttpText {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [int]$TimeoutSec = 3
    )
    try {
        $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec $TimeoutSec
        return @{ Ok = $true; Status = [int]$resp.StatusCode; Body = [string]$resp.Content }
    } catch {
        $status = 0
        if ($_.Exception.Response) {
            $status = [int]$_.Exception.Response.StatusCode
        }
        return @{ Ok = $false; Status = $status; Body = $_.Exception.Message }
    }
}

function Stop-ManagedProcess {
    param([Parameter(Mandatory = $true)]$Process)
    try {
        Stop-Process -Id $Process.ProcessId -Force -ErrorAction Stop
        return $true
    } catch {
        Write-Warning ("Nao foi possivel encerrar PID {0}: {1}" -f $Process.ProcessId, $_.Exception.Message)
        return $false
    }
}
