<#
.SYNOPSIS
  Levanta una segunda instancia de MySQL 8 para la demo, sin usar la clave del
  MySQL que ya está instalado en el PC.

.DESCRIPTION
  - Busca mysqld.exe entre las instalaciones de MySQL 8 (PATH, Program Files, XAMPP, WAMP).
  - Crea una carpeta de datos propia (por defecto C:\Users\Public\GRWU\mysql-demo-data).
  - La inicializa con root sin clave y la arranca en 127.0.0.1:3307.
  - Usa --no-defaults, un puerto distinto y desactiva named pipe / shared memory
    para no chocar con el MySQL del instituto.
  - Crea el usuario grwu y los esquemas grwu_usuarios, grwu_catalogo y grwu_boletas.
  - Finalmente llama a levantar-demo.ps1 apuntando a esta instancia.

  El MySQL instalado no se modifica: no se toca su servicio, su data dir ni su clave.

.EXAMPLE
  .\mysql-demo.ps1

.EXAMPLE
  .\mysql-demo.ps1 -SinDemo

.EXAMPLE
  .\mysql-demo.ps1 -Reiniciar

.EXAMPLE
  .\mysql-demo.ps1 -Port 3308 -MysqlxPort 33080
#>
param(
    [string]$MysqlRuta = "",
    [string]$DataDir = "",
    [int]$Port = 3307,
    [int]$MysqlxPort = 33070,
    [string]$DbUser = "grwu",
    [string]$DbPassword = "grwu",
    [switch]$Reiniciar,
    [switch]$SinDemo,
    [switch]$SinFrontend
)

$ErrorActionPreference = "Stop"

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------
function Write-Paso {
    param([string]$Texto)
    Write-Host "  $Texto" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Texto)
    Write-Host "  $Texto" -ForegroundColor Green
}

function Write-Aviso {
    param([string]$Texto)
    Write-Host "  $Texto" -ForegroundColor Yellow
}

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

    throw "No encontré $Nombre. Instala MySQL 8 o pásalo con -MysqlRuta `"C:\...\bin\$Nombre`"."
}

function Invoke-MySql {
    param(
        [string]$Cliente,
        [string]$Usuario,
        [string]$Clave,
        [int]$Puerto,
        [string]$Sql
    )

    $anterior = $env:MYSQL_PWD
    try {
        $env:MYSQL_PWD = $Clave
        $salida = & $Cliente --no-defaults --protocol=TCP --host=127.0.0.1 --port=$Puerto --user=$Usuario --batch --skip-column-names --raw --execute=$Sql 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "MySQL rechazó la operación: $($salida -join ' ')"
        }
        return $salida
    } finally {
        if ($null -eq $anterior) {
            Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue
        } else {
            $env:MYSQL_PWD = $anterior
        }
    }
}

function Get-DataDirMySql {
    param(
        [string]$Cliente,
        [int]$Puerto
    )
    try {
        $salida = Invoke-MySql -Cliente $Cliente -Usuario "root" -Clave "" -Puerto $Puerto -Sql "SELECT @@datadir;"
        $linea = @($salida | Where-Object { $_.ToString().Trim() -ne "" }) | Select-Object -First 1
        if ($linea) {
            return $linea.ToString().Trim()
        }
        return $null
    } catch {
        return $null
    }
}

function Test-MySqlListo {
    param(
        [string]$Cliente,
        [int]$Puerto
    )
    try {
        $salida = Invoke-MySql -Cliente $Cliente -Usuario "root" -Clave "" -Puerto $Puerto -Sql "SELECT 1;"
        return ((@($salida) -join "").Trim() -eq "1")
    } catch {
        return $false
    }
}

function Stop-InstanciaDemo {
    param(
        [string]$Cliente,
        [string]$CarpetaDatos,
        [int]$PuertoBase
    )

    for ($i = 0; $i -lt 5; $i++) {
        $p = $PuertoBase + $i
        if (-not (Test-PuertoAbierto -Puerto $p)) {
            continue
        }
        $datadirRemoto = Get-DataDirMySql -Cliente $Cliente -Puerto $p
        if (-not $datadirRemoto) {
            continue
        }
        if ($datadirRemoto.TrimEnd([char[]]@('\', '/')) -ine $CarpetaDatos.TrimEnd([char[]]@('\', '/'))) {
            continue
        }

        Write-Paso "Deteniendo la instancia de demo en 127.0.0.1:$p..."
        try {
            Invoke-MySql -Cliente $Cliente -Usuario "root" -Clave "" -Puerto $p -Sql "SHUTDOWN;" | Out-Null
        } catch {
            # SHUTDOWN cierra la conexión; se valida con el puerto.
        }

        $fin = (Get-Date).AddSeconds(15)
        while ((Get-Date) -lt $fin -and (Test-PuertoAbierto -Puerto $p)) {
            Start-Sleep -Milliseconds 500
        }
        if (Test-PuertoAbierto -Puerto $p) {
            throw "No se pudo detener MySQL en 127.0.0.1:$p. Ciérralo desde el Administrador de tareas."
        }
        return $true
    }

    return $false
}

# ---------------------------------------------------------------------------
# 0. Encabezado y validaciones básicas
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "=== GRWU - MySQL de la demo ===" -ForegroundColor Cyan

if ($DbUser -notmatch '^[A-Za-z0-9_]+$') {
    throw "El usuario de la app solo puede tener letras, números y guion bajo: $DbUser"
}
if ($DbUser -eq "root") {
    throw "Usa un usuario de app distinto de root (por defecto grwu)."
}

$publico = $env:PUBLIC
if (-not $publico) {
    $publico = "C:\Users\Public"
}
if (-not $DataDir) {
    $DataDir = Join-Path $publico "GRWU\mysql-demo-data"
}

# ---------------------------------------------------------------------------
# 1. Ubicar MySQL 8
# ---------------------------------------------------------------------------
$mysqld = Get-RutaHerramienta -Ruta $MysqlRuta -Nombre "mysqld.exe"
$bin = Split-Path -Parent $mysqld
$mysql = Join-Path $bin "mysql.exe"
if (-not (Test-Path $mysql)) {
    $mysql = Get-RutaHerramienta -Ruta $MysqlRuta -Nombre "mysql.exe"
}

$version = (& $mysqld --version 2>&1) -join " "
if ($version -match "MariaDB") {
    throw "Detecté MariaDB, no MySQL 8. La EV3 usa MySQL 8. Instala MySQL 8 o usa el MySQL portable. Detalle: $version"
}
if ($version -notmatch "Ver\s+8\.") {
    throw "Se requiere MySQL 8.x. Detectado: $version"
}

Write-Host "MySQL:      $mysqld"
Write-Host "Datos:      $DataDir"
Write-Host ""

# ---------------------------------------------------------------------------
# 2. Reinicio opcional de la base de demo
# ---------------------------------------------------------------------------
if ($Reiniciar) {
    Write-Paso "Reiniciando la base de demo..."
    Stop-InstanciaDemo -Cliente $mysql -CarpetaDatos $DataDir -PuertoBase $Port | Out-Null
    if (Test-Path $DataDir) {
        Remove-Item -Path $DataDir -Recurse -Force
    }
    Write-Ok "Carpeta de datos eliminada. Se creará de nuevo."
}

# ---------------------------------------------------------------------------
# 3. Elegir puerto (reutiliza la instancia si ya es la nuestra)
# ---------------------------------------------------------------------------
$puerto = 0
$reusar = $false

for ($i = 0; $i -lt 5; $i++) {
    $p = $Port + $i
    if (-not (Test-PuertoAbierto -Puerto $p)) {
        $puerto = $p
        break
    }

    $datadirRemoto = Get-DataDirMySql -Cliente $mysql -Puerto $p
    if ($datadirRemoto -and ($datadirRemoto.TrimEnd([char[]]@('\', '/')) -ieq $DataDir.TrimEnd([char[]]@('\', '/')))) {
        $puerto = $p
        $reusar = $true
        break
    }
}

if ($puerto -eq 0) {
    throw "No hay un puerto libre entre $Port y $($Port + 4). Cierra el programa que los usa o pasa -Port 3310."
}

$mysqlx = 0
if (-not $reusar) {
    for ($i = 0; $i -lt 5; $i++) {
        $p = $MysqlxPort + $i
        if (-not (Test-PuertoAbierto -Puerto $p)) {
            $mysqlx = $p
            break
        }
    }
    if ($mysqlx -eq 0) {
        throw "No hay un puerto libre para el X Plugin de MySQL entre $MysqlxPort y $($MysqlxPort + 4). Pasa -MysqlxPort 33100."
    }
}

# ---------------------------------------------------------------------------
# 4. Inicializar y arrancar la instancia
# ---------------------------------------------------------------------------
$inicializada = $false
if (Test-Path $DataDir) {
    $tieneEsquemaMysql = Test-Path (Join-Path $DataDir "mysql")
    $tieneIbdata = Test-Path (Join-Path $DataDir "ibdata1")
    if ($tieneEsquemaMysql -and $tieneIbdata) {
        $inicializada = $true
    } elseif (@(Get-ChildItem -Force $DataDir -ErrorAction SilentlyContinue).Count -gt 0) {
        throw "La carpeta $DataDir existe pero no parece una base MySQL válida. Usa -Reiniciar para recrearla."
    }
}

if ($reusar) {
    Write-Ok "Reutilizando la instancia de demo que ya estaba corriendo en 127.0.0.1:$puerto."
} else {
    if (-not $inicializada) {
        Write-Paso "Inicializando una base nueva en $DataDir..."
        New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
        $basedir = Split-Path -Parent $bin
        $salida = & $mysqld --no-defaults --basedir="$basedir" --initialize-insecure --datadir="$DataDir" 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "No se pudo inicializar MySQL: $($salida -join ' ')"
        }
        Write-Ok "Base nueva creada (root sin clave, solo en esta instancia)."
    } else {
        Write-Ok "Usando la base de demo existente en $DataDir."
    }

    Write-Paso "Arrancando MySQL demo en 127.0.0.1:$puerto (X Plugin en $mysqlx)..."
    $basedir = Split-Path -Parent $bin
    $trabajo = Join-Path $env:TEMP "grwu-demo"
    New-Item -ItemType Directory -Force -Path $trabajo | Out-Null
    $lanzador = Join-Path $trabajo "mysql-demo.cmd"
    $contenido = @"
@echo off
title GRWU - MySQL demo (puerto $puerto)
"$mysqld" --no-defaults --basedir="$basedir" --datadir="$DataDir" --port=$puerto --bind-address=127.0.0.1 --mysqlx-port=$mysqlx --mysqlx-bind-address=127.0.0.1 --skip-named-pipe --skip-shared-memory --pid-file="$DataDir\mysqld.pid" --console
echo.
echo [GRWU] MySQL demo termino. Codigo: %ERRORLEVEL%
pause
"@
    Set-Content -Path $lanzador -Value $contenido -Encoding ascii
    Start-Process -FilePath "cmd.exe" -ArgumentList "/k", "`"$lanzador`"" -WindowStyle Minimized | Out-Null

    $fin = (Get-Date).AddSeconds(60)
    $listo = $false
    while ((Get-Date) -lt $fin) {
        if (Test-MySqlListo -Cliente $mysql -Puerto $puerto) {
            $listo = $true
            break
        }
        Start-Sleep -Milliseconds 500
    }

    if (-not $listo) {
        throw "MySQL no respondió en 127.0.0.1:$puerto. Restaura la ventana 'GRWU - MySQL demo (puerto $puerto)' para ver el error."
    }
    Write-Ok "MySQL demo escuchando en 127.0.0.1:$puerto."
}

# ---------------------------------------------------------------------------
# 5. Crear usuario y esquemas de la demo
# ---------------------------------------------------------------------------
$usuarioSql = $DbUser -replace "'", "''"
$claveSql = $DbPassword -replace '\\', '\\' -replace "'", "''"

$sql = @"
CREATE DATABASE IF NOT EXISTS grwu_usuarios CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS grwu_catalogo CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS grwu_boletas CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$usuarioSql'@'localhost' IDENTIFIED BY '$claveSql';
ALTER USER '$usuarioSql'@'localhost' IDENTIFIED BY '$claveSql';
CREATE USER IF NOT EXISTS '$usuarioSql'@'127.0.0.1' IDENTIFIED BY '$claveSql';
ALTER USER '$usuarioSql'@'127.0.0.1' IDENTIFIED BY '$claveSql';
GRANT ALL PRIVILEGES ON grwu_usuarios.* TO '$usuarioSql'@'localhost';
GRANT ALL PRIVILEGES ON grwu_catalogo.* TO '$usuarioSql'@'localhost';
GRANT ALL PRIVILEGES ON grwu_boletas.* TO '$usuarioSql'@'localhost';
GRANT ALL PRIVILEGES ON grwu_usuarios.* TO '$usuarioSql'@'127.0.0.1';
GRANT ALL PRIVILEGES ON grwu_catalogo.* TO '$usuarioSql'@'127.0.0.1';
GRANT ALL PRIVILEGES ON grwu_boletas.* TO '$usuarioSql'@'127.0.0.1';
FLUSH PRIVILEGES;
"@

Write-Paso "Preparando el usuario $DbUser y los tres esquemas..."
Invoke-MySql -Cliente $mysql -Usuario "root" -Clave "" -Puerto $puerto -Sql $sql | Out-Null
Invoke-MySql -Cliente $mysql -Usuario $DbUser -Clave $DbPassword -Puerto $puerto -Sql "USE grwu_usuarios; USE grwu_catalogo; USE grwu_boletas; SELECT 1;" | Out-Null
Write-Ok "Usuario $DbUser listo para grwu_usuarios, grwu_catalogo y grwu_boletas."

Write-Host ""
Write-Host "=== MySQL de la demo listo ===" -ForegroundColor Green
Write-Host "Instancia: 127.0.0.1:$puerto"
Write-Host "Datos:     $DataDir"
Write-Host "root:      sin clave (solo esta instancia)"
Write-Host ""

if ($SinDemo) {
    Write-Host "No se levantaron los microservicios ni el frontend." -ForegroundColor Green
    return
}

# ---------------------------------------------------------------------------
# 6. Levantar la demo contra esta instancia
# ---------------------------------------------------------------------------
$scriptDemo = Join-Path $PSScriptRoot "levantar-demo.ps1"
if (-not (Test-Path $scriptDemo)) {
    throw "No encontré levantar-demo.ps1 junto a este script."
}

$parametros = @{
    DbHost     = "127.0.0.1"
    DbPort     = [string]$puerto
    MysqlRuta  = $mysql
    DbUser     = $DbUser
    DbPassword = $DbPassword
}
if ($SinFrontend) {
    $parametros.SinFrontend = $true
}

$global:LASTEXITCODE = 0
& $scriptDemo @parametros
$codigo = $LASTEXITCODE
if ($codigo -ne 0) {
    exit $codigo
}
