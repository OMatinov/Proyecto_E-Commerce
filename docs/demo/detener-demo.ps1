<#
.SYNOPSIS
  Detiene la instancia de MySQL que usa la demo (la del puerto 3307).

.DESCRIPTION
  Busca mysqladmin.exe, se conecta como root sin clave a 127.0.0.1:3307 y
  ejecuta shutdown. No toca el MySQL instalado en el puerto 3306.

  Las ventanas de los microservicios y del frontend se cierran a mano.
#>
param(
    [string]$MysqlRuta = "",
    [int]$Port = 3307
)

$ErrorActionPreference = "Stop"

function Test-PuertoAbierto {
    param([int]$Puerto)
    $cliente = New-Object System.Net.Sockets.TcpClient
    try {
        $tarea = $cliente.ConnectAsync("127.0.0.1", $Puerto)
        return $tarea.Wait(300)
    } catch {
        return $false
    } finally {
        $cliente.Dispose()
    }
}

function Get-RutaHerramienta {
    param(
        [string]$Ruta,
        [string]$Nombre
    )

    if ($Ruta) {
        if (Test-Path $Ruta -PathType Container) {
            $candidato = Join-Path $Ruta $Nombre
            if (Test-Path $candidato) {
                return (Resolve-Path $candidato).Path
            }
        } elseif (Test-Path $Ruta) {
            $item = Get-Item $Ruta
            if ($item.Name -ieq $Nombre) {
                return $item.FullName
            }
            $candidato = Join-Path $item.DirectoryName $Nombre
            if (Test-Path $candidato) {
                return $candidato
            }
        }
        throw "No encontré $Nombre en: $Ruta"
    }

    $cmd = Get-Command ($Nombre -replace '\.exe$', '') -ErrorAction SilentlyContinue
    if ($cmd) {
        return $cmd.Source
    }

    $patrones = @(
        (Join-Path $env:ProgramFiles "MySQL\MySQL Server 8*\bin\$Nombre"),
        (Join-Path $env:ProgramFiles "MySQL\MySQL Server 9*\bin\$Nombre"),
        (Join-Path $env:ProgramFiles "MySQL\bin\$Nombre"),
        "C:\xampp\mysql\bin\$Nombre",
        "C:\wamp64\bin\mysql\mysql*\bin\$Nombre"
    )

    $programFilesX86 = ${env:ProgramFiles(x86)}
    if ($programFilesX86) {
        $patrones += (Join-Path $programFilesX86 "MySQL\MySQL Server 8*\bin\$Nombre")
    }

    foreach ($patron in $patrones) {
        $encontrado = Get-ChildItem -Path $patron -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($encontrado) {
            return $encontrado.FullName
        }
    }

    throw "No encontré $Nombre. Pásalo con -MysqlRuta `"C:\...\bin\$Nombre`"."
}

function Get-ProcesosHijos {
    param([int]$Padre)
    return @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$Padre" -ErrorAction SilentlyContinue)
}

function Stop-ArbolProceso {
    param([int]$Id)
    foreach ($hijo in (Get-ProcesosHijos -Padre $Id)) {
        Stop-ArbolProceso -Id $hijo.ProcessId
    }
    Stop-Process -Id $Id -Force -ErrorAction SilentlyContinue
}

function Stop-VentanasDemo {
    param([switch]$IncluirMySql)

    if ($IncluirMySql) {
        $marcas = @("mysql-demo.cmd")
    } else {
        $marcas = @("catalogo.cmd", "usuarios.cmd", "boletas.cmd", "frontend.cmd")
    }

    $trabajo = Join-Path $env:TEMP "grwu-demo"
    $detenidos = 0
    $procesos = @(Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" -ErrorAction SilentlyContinue)

    foreach ($proceso in $procesos) {
        if (-not $proceso.CommandLine) {
            continue
        }
        foreach ($marca in $marcas) {
            $ruta = Join-Path $trabajo $marca
            if ($proceso.CommandLine -like "*$ruta*") {
                Stop-ArbolProceso -Id $proceso.ProcessId
                $detenidos++
                break
            }
        }
    }

    return $detenidos
}

Write-Host ""
Write-Host "=== GRWU - detener la demo ===" -ForegroundColor Cyan

$mysqladmin = Get-RutaHerramienta -Ruta $MysqlRuta -Nombre "mysqladmin.exe"

# 1) Cerrar microservicios y frontend.
$ventanas = Stop-VentanasDemo
if ($ventanas -gt 0) {
    Write-Host "  Ventanas de microservicios/frontend cerradas: $ventanas." -ForegroundColor Green
} else {
    Write-Host "  No encontré ventanas de microservicios/frontend abiertas por el lanzador." -ForegroundColor Yellow
}

# 2) Detener MySQL de forma limpia.
$anterior = $env:MYSQL_PWD
$detenido = $false

try {
    $env:MYSQL_PWD = ""

    for ($i = 0; $i -lt 5; $i++) {
        $p = $Port + $i
        if (-not (Test-PuertoAbierto -Puerto $p)) {
            continue
        }

        Write-Host "  Deteniendo MySQL demo en 127.0.0.1:$p..." -ForegroundColor Cyan
        & $mysqladmin --no-defaults --protocol=TCP --host=127.0.0.1 --port=$p --user=root --connect-timeout=5 shutdown 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
            continue
        }

        $fin = (Get-Date).AddSeconds(15)
        while ((Get-Date) -lt $fin -and (Test-PuertoAbierto -Puerto $p)) {
            Start-Sleep -Milliseconds 500
        }

        if (-not (Test-PuertoAbierto -Puerto $p)) {
            Write-Host "  MySQL demo detenido en 127.0.0.1:$p." -ForegroundColor Green
            $detenido = $true
            break
        }
    }
} finally {
    if ($null -eq $anterior) {
        Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue
    } else {
        $env:MYSQL_PWD = $anterior
    }
}

if (-not $detenido) {
    Write-Host "  No encontré una instancia de demo corriendo entre $Port y $($Port + 4)." -ForegroundColor Yellow
}

# 3) Cerrar la ventana que quedó del proceso de MySQL.
Stop-VentanasDemo -IncluirMySql | Out-Null

Start-Sleep -Seconds 1
$ocupados = @(8081, 8082, 8083, 5173 | Where-Object { Test-PuertoAbierto -Puerto $_ })
if ($ocupados.Count -gt 0) {
    Write-Host ""
    Write-Host "Aún hay puertos abiertos: $($ocupados -join ', '). Cierra esas ventanas a mano." -ForegroundColor Yellow
} else {
    Write-Host ""
    Write-Host "Demo detenida. El MySQL del sistema (3306) no se tocó." -ForegroundColor Green
}
