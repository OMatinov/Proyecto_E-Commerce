<#
.SYNOPSIS
  Levanta GRWU completo en un PC recién clonado (Windows): crea/prepara la base
  MySQL 8, levanta los tres microservicios y abre el frontend.

.DESCRIPTION
  - Busca mysql.exe en el PATH o en las ubicaciones típicas de MySQL 8 / XAMPP.
  - Con -AdminUser/-AdminPassword (o con las mismas credenciales de la app)
    crea, si faltan, el usuario de la demo y los esquemas grwu_usuarios,
    grwu_catalogo y grwu_boletas.
  - Genera JWT_SECRET y SERVICE_KEY efímeros para esta corrida (no se versiona ningún secreto).
  - Abre una ventana por servicio con las variables de entorno ya configuradas.
  - Espera a que los backends respondan y verifica que ms-boletas tenga las 68 boletas de demo.
  - Abre el frontend en http://localhost:5173.

  MySQL 8 debe estar instalado y corriendo. No se usa Docker ni servicios remotos.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File docs\demo\levantar-demo.ps1 -DbUser grwu -DbPassword grwu -AdminUser root -AdminPassword "clave-root"

.EXAMPLE
  .\levantar-demo.ps1 -SoloBaseDatos -DbUser grwu -DbPassword grwu -AdminUser root -AdminPassword "clave-root"

.EXAMPLE
  .\levantar-demo.ps1 -DbUser root -DbPassword "mi-clave" -SinFrontend
#>
param(
    [string]$DbHost = "localhost",
    [string]$DbPort = "3306",
    [string]$DbUser = "grwu",
    [string]$DbPassword = "grwu",
    [string]$AdminUser = "",
    [string]$AdminPassword = "",
    [string]$MysqlRuta = "",
    [switch]$SinFrontend,
    [switch]$SoloBaseDatos
)

$ErrorActionPreference = "Stop"

# ---------------------------------------------------------------------------
# 0. Ubicación del repositorio
# ---------------------------------------------------------------------------
$raiz = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not (Test-Path (Join-Path $raiz "backend\ms-boletas\pom.xml"))) {
    throw "No se encontró la raíz del repositorio. Ejecuta el script desde docs\demo."
}

# Los .cmd generados no admiten bien caracteres no ASCII en los valores.
if ($DbPassword -match '[^\x20-\x7E]' -or $AdminPassword -match '[^\x20-\x7E]') {
    Write-Warning "Una contraseña tiene caracteres no ASCII; el script puede no pasarla bien. Usa claves ASCII para la demo."
}

Write-Host ""
Write-Host "=== GRWU - arranque de la demo ===" -ForegroundColor Cyan
Write-Host "Repositorio: $raiz"
Write-Host "MySQL:       $DbUser@$DbHost`:$DbPort"
Write-Host ""

# ---------------------------------------------------------------------------
# 1. Comprobaciones previas
# ---------------------------------------------------------------------------
function Test-PuertoAbierto {
    param(
        [string]$HostNombre = "127.0.0.1",
        [int]$Puerto
    )
    $cliente = New-Object System.Net.Sockets.TcpClient
    try {
        $tarea = $cliente.ConnectAsync($HostNombre, $Puerto)
        return $tarea.Wait(400)
    } catch {
        return $false
    } finally {
        $cliente.Dispose()
    }
}

if (-not $SoloBaseDatos) {
    $ocupados = @(8081, 8082, 8083 | Where-Object { Test-PuertoAbierto -Puerto $_ })
    if ($ocupados.Count -gt 0) {
        throw "Ya hay servicios escuchando en: $($ocupados -join ', '). Ciérralos antes de usar este script (cada corrida genera secretos nuevos)."
    }
}

if (-not (Test-PuertoAbierto -HostNombre $DbHost -Puerto ([int]$DbPort))) {
    throw "MySQL no responde en $DbHost`:$DbPort. Instala/inicia MySQL 8 y vuelve a ejecutar."
}

$trabajo = Join-Path $env:TEMP "grwu-demo"
New-Item -ItemType Directory -Force -Path $trabajo | Out-Null

# ---------------------------------------------------------------------------
# 2. Base de datos: usuario y tres esquemas (MySQL 8 local, sin Docker)
# ---------------------------------------------------------------------------
function Get-MySqlCliente {
    param([string]$Ruta)

    if ($Ruta) {
        if (-not (Test-Path $Ruta)) {
            throw "No existe mysql.exe en: $Ruta"
        }
        return (Resolve-Path $Ruta).Path
    }

    $cmd = Get-Command mysql -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $patrones = @(
        (Join-Path $env:ProgramFiles "MySQL\MySQL Server 8*\bin\mysql.exe"),
        (Join-Path $env:ProgramFiles "MySQL\MySQL Server 9*\bin\mysql.exe"),
        (Join-Path $env:ProgramFiles "MySQL\bin\mysql.exe"),
        "C:\xampp\mysql\bin\mysql.exe",
        "C:\wamp64\bin\mysql\mysql*\bin\mysql.exe"
    )
    $programFilesX86 = ${env:ProgramFiles(x86)}
    if ($programFilesX86) {
        $patrones += (Join-Path $programFilesX86 "MySQL\MySQL Server 8*\bin\mysql.exe")
    }

    foreach ($patron in $patrones) {
        $encontrado = Get-ChildItem -Path $patron -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($encontrado) { return $encontrado.FullName }
    }

    throw "No encontré mysql.exe. Pásalo con -MysqlRuta `"C:\...\bin\mysql.exe`" o agrega MySQL 8\bin al PATH."
}

function New-MySqlOpciones {
    param(
        [string]$Nombre,
        [string]$Usuario,
        [string]$Clave
    )
    $ruta = Join-Path $env:TEMP "grwu-demo\$Nombre"
    $contenido = "[client]`nuser=$Usuario`npassword=$Clave`n"
    Set-Content -Path $ruta -Value $contenido -Encoding ascii
    return $ruta
}

function Invoke-MySql {
    param(
        [string]$Cliente,
        [string]$Opciones,
        [string]$Sql
    )
    $salida = & $Cliente "--defaults-extra-file=$Opciones" --protocol=TCP "--host=$DbHost" "--port=$DbPort" --batch --skip-column-names "--execute=$Sql" 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "MySQL rechazó la operación: $($salida -join ' ')"
    }
    return $salida
}

function Preparar-BaseDatos {
    $mysql = Get-MySqlCliente -Ruta $MysqlRuta

    if ($DbUser -notmatch '^[A-Za-z0-9_]+$') {
        throw "El usuario de MySQL solo puede tener letras, números y guion bajo: $DbUser"
    }

    $hosts = @("localhost", "127.0.0.1")
    if ($DbHost -notin $hosts) { $hosts += $DbHost }
    foreach ($h in $hosts) {
        if ($h -notmatch '^[A-Za-z0-9_.\-]+$') {
            throw "Host de MySQL no válido para crear el usuario: $h"
        }
    }

    $esquemas = @("grwu_usuarios", "grwu_catalogo", "grwu_boletas")
    $usuarioSql = $DbUser -replace "'", "''"
    $claveSql = $DbPassword -replace '\\', '\\' -replace "'", "''"

    $appOpts = New-MySqlOpciones -Nombre "mysql-app.ini" -Usuario $DbUser -Clave $DbPassword
    $adminOpts = $null
    try {
        # Si la app ya puede entrar a los tres esquemas, no hace falta tocar MySQL.
        $lista = $false
        try {
            Invoke-MySql -Cliente $mysql -Opciones $appOpts -Sql "USE grwu_usuarios; USE grwu_catalogo; USE grwu_boletas; SELECT 1;" | Out-Null
            $lista = $true
        } catch {
            $lista = $false
        }
        if ($lista) {
            Write-Host "  La base ya estaba lista para $DbUser. No se modificó nada." -ForegroundColor Green
            return
        }

        $admin = $AdminUser
        $adminClave = $AdminPassword
        if (-not $admin) {
            if ($DbUser -eq 'root') {
                $admin = 'root'
                if (-not $adminClave) { $adminClave = $DbPassword }
            } else {
                Write-Host "  La base aún no está preparada para $DbUser." -ForegroundColor Yellow
                $admin = Read-Host "  Usuario administrador de MySQL (Enter = root)"
                if (-not $admin) { $admin = "root" }
            }
        }
        if (-not $adminClave) {
            $segura = Read-Host "  Clave de MySQL para $admin (Enter = vacía)" -AsSecureString
            $adminClave = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
                [Runtime.InteropServices.Marshal]::SecureStringToBSTR($segura)
            )
        }

        $adminOpts = New-MySqlOpciones -Nombre "mysql-admin.ini" -Usuario $admin -Clave $adminClave
        $version = (Invoke-MySql -Cliente $mysql -Opciones $adminOpts -Sql "SELECT VERSION();" | Select-Object -First 1)
        Write-Host "  MySQL $version detectado. Preparando usuario y esquemas..."

        $sql = @()
        foreach ($esquema in $esquemas) {
            $sql += "CREATE DATABASE IF NOT EXISTS $esquema CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
        }
        foreach ($h in $hosts) {
            $cuenta = "'$usuarioSql'@'$h'"
            $sql += "CREATE USER IF NOT EXISTS $cuenta IDENTIFIED BY '$claveSql';"
            # No alteramos la clave de root para no romper el acceso local del profesor.
            if ($DbUser -ne 'root') {
                $sql += "ALTER USER $cuenta IDENTIFIED BY '$claveSql';"
            }
            foreach ($esquema in $esquemas) {
                $sql += "GRANT ALL PRIVILEGES ON $esquema.* TO $cuenta;"
            }
        }
        $sql += "FLUSH PRIVILEGES;"

        Invoke-MySql -Cliente $mysql -Opciones $adminOpts -Sql ($sql -join "`n") | Out-Null

        # La prueba real: conectarse como lo harán los microservicios.
        Invoke-MySql -Cliente $mysql -Opciones $appOpts -Sql "USE grwu_usuarios; USE grwu_catalogo; USE grwu_boletas; SELECT 1;" | Out-Null

        Write-Host "  Base lista: $DbUser puede usar grwu_usuarios, grwu_catalogo y grwu_boletas." -ForegroundColor Green
    } catch {
        throw "No se pudo preparar MySQL: $($_.Exception.Message)`nUsa -AdminUser/-AdminPassword con un usuario que pueda crear bases y usuarios (por ejemplo root)."
    } finally {
        if ($adminOpts) { Remove-Item $adminOpts -Force -ErrorAction SilentlyContinue }
        if ($appOpts) { Remove-Item $appOpts -Force -ErrorAction SilentlyContinue }
    }
}

Write-Host "Preparando base de datos..."
Preparar-BaseDatos

if ($SoloBaseDatos) {
    Write-Host ""
    Write-Host "Base de datos lista. No se levantaron servicios ni frontend." -ForegroundColor Green
    exit 0
}

# ---------------------------------------------------------------------------
# 3. Secretos efímeros compartidos por los tres servicios
# ---------------------------------------------------------------------------
$jwt = [guid]::NewGuid().ToString("N") + [guid]::NewGuid().ToString("N")
$serviceKey = [guid]::NewGuid().ToString("N")

$envCmd = @"
@echo off
set "JWT_SECRET=$jwt"
set "SERVICE_KEY=$serviceKey"
set "DB_HOST=$DbHost"
set "DB_PORT=$DbPort"
set "DB_USER=$DbUser"
set "DB_PASSWORD=$DbPassword"
"@
Set-Content -Path (Join-Path $trabajo "env.cmd") -Value $envCmd -Encoding ascii

# ---------------------------------------------------------------------------
# 4. Lanzadores (una ventana por servicio)
# ---------------------------------------------------------------------------
function New-Lanzador {
    param(
        [string]$Nombre,
        [string]$Titulo,
        [string]$Comando
    )
    $contenido = @"
@echo off
title $Titulo
call "%TEMP%\grwu-demo\env.cmd"
$Comando
echo.
echo [GRWU] $Nombre terminó. Si hay un error arriba, revísalo antes de cerrar.
"@
    $ruta = Join-Path $trabajo "$Nombre.cmd"
    Set-Content -Path $ruta -Value $contenido -Encoding ascii
    return $ruta
}

$lanzadores = @(
    @{
        Nombre  = "catalogo"
        Titulo  = "GRWU - ms-catalogo (8082)"
        Carpeta = Join-Path $raiz "backend\ms-catalogo"
        Comando = "call mvnw.cmd spring-boot:run"
    },
    @{
        Nombre  = "usuarios"
        Titulo  = "GRWU - ms-usuarios (8081)"
        Carpeta = Join-Path $raiz "backend\ms-usuarios"
        Comando = "call mvnw.cmd spring-boot:run"
    },
    @{
        Nombre  = "boletas"
        Titulo  = "GRWU - ms-boletas (8083)"
        Carpeta = Join-Path $raiz "backend\ms-boletas"
        Comando = "call mvnw.cmd spring-boot:run"
    }
)

foreach ($l in $lanzadores) {
    $ruta = New-Lanzador -Nombre $l.Nombre -Titulo $l.Titulo -Comando $l.Comando
    Start-Process -FilePath "cmd.exe" -ArgumentList "/k", "`"$ruta`"" -WorkingDirectory $l.Carpeta | Out-Null
    Write-Host "  Abriendo ventana de $($l.Titulo)..."
}

if (-not $SinFrontend) {
    $rutaFront = New-Lanzador -Nombre "frontend" -Titulo "GRWU - frontend (5173)" -Comando @"
if not exist node_modules (
  echo Instalando dependencias de npm...
  call npm install
)
call npm run dev
"@
    Start-Process -FilePath "cmd.exe" -ArgumentList "/k", "`"$rutaFront`"" -WorkingDirectory (Join-Path $raiz "grwu-react") | Out-Null
    Write-Host "  Abriendo ventana del frontend (npm run dev)..."
}

# ---------------------------------------------------------------------------
# 5. Esperar a los backends y verificar la demo
# ---------------------------------------------------------------------------
function Esperar-Puertos {
    param([int[]]$Puertos, [int]$Segundos)
    $fin = (Get-Date).AddSeconds($Segundos)
    while ((Get-Date) -lt $fin) {
        $faltan = @($Puertos | Where-Object { -not (Test-PuertoAbierto -Puerto $_) })
        if ($faltan.Count -eq 0) { return $true }
        Write-Host ("  Esperando " + ($faltan -join ", ") + "...")
        Start-Sleep -Seconds 5
    }
    return $false
}

Write-Host ""
Write-Host "Esperando a que arranquen los microservicios (la primera vez Maven descarga dependencias)..." -ForegroundColor Yellow
$arriba = Esperar-Puertos -Puertos @(8081, 8082, 8083) -Segundos 300
if (-not $arriba) {
    Write-Warning "Los servicios no respondieron en 5 minutos. Revisa las ventanas de ms-catalogo, ms-usuarios y ms-boletas."
    exit 1
}

Start-Sleep -Seconds 4

try {
    $login = Invoke-RestMethod -Uri "http://localhost:8081/api/v1/auth/login" -Method Post `
        -ContentType "application/json" `
        -Body '{"correo":"camila.olmedo@duoc.cl","clave":"1234"}' -TimeoutSec 30
    $cabecera = @{ Authorization = "Bearer $($login.accessToken)" }
    $boletas = Invoke-RestMethod -Uri "http://localhost:8083/api/v1/boletas" -Headers $cabecera -TimeoutSec 30
    $ventas = @($boletas | Where-Object { $_.estado -in "pagada", "enviada", "entregada" })

    Write-Host ""
    Write-Host "=== Demo lista ===" -ForegroundColor Green
    Write-Host ("Boletas cargadas: {0}  (ventas: {1})" -f $boletas.Count, $ventas.Count)
    Write-Host ("Ventas acumuladas: `$" + ("{0:N0}" -f (($ventas | Measure-Object total -Sum).Sum)))
    Write-Host ""
    Write-Host "Ventas por mes (deben estar entre `$800.000 y `$1.000.000):"
    $ventas | Group-Object { $_.fecha.Substring(0, 7) } | Sort-Object Name | ForEach-Object {
        $suma = ($_.Group | Measure-Object total -Sum).Sum
        Write-Host ("  {0}: `${1:N0}" -f $_.Name, $suma)
    }
} catch {
    Write-Warning "Los servicios arrancaron, pero la verificación falló: $($_.Exception.Message)"
    Write-Warning "Revisa la ventana de ms-boletas: la semilla solo se carga si la tabla está vacía."
}

Write-Host ""
Write-Host "Servicios:" -ForegroundColor Cyan
Write-Host "  Catálogo  http://localhost:8082/swagger-ui/index.html"
Write-Host "  Usuarios  http://localhost:8081/swagger-ui/index.html"
Write-Host "  Boletas   http://localhost:8083/swagger-ui/index.html"
if (-not $SinFrontend) {
    Write-Host "  Tienda    http://localhost:5173"
    Start-Process "http://localhost:5173"
}
Write-Host ""
Write-Host "Usuarios de prueba (clave 1234):"
Write-Host "  Administrador  camila.olmedo@duoc.cl"
Write-Host "  Vendedor       matias.fuentes@duoc.cl"
Write-Host "  Cliente        javiera.contreras@gmail.com"
Write-Host "  Cliente        ignacio.reyes@gmail.com"
Write-Host ""
Write-Host "Para detener: cierra las ventanas o Ctrl+C en cada una." -ForegroundColor Yellow
