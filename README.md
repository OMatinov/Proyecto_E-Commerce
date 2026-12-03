# 🛍️ Get Ready With Us (GRWU) - E-Commerce de Moda Urbana

Proyecto de comercio electrónico especializado en moda urbana femenina y masculina. Originalmente desarrollado en tecnologías web estándar, esta versión representa la **migración completa a React**, incorporando enrutamiento, manejo de estados globales (Context API) y una suite de pruebas unitarias (Karma + Jasmine).

## 📋 Tabla de Contenidos

- [Características](#-características)
- [Tecnologías](#-tecnologías)
- [Estructura del Proyecto](#-estructura-del-proyecto)
- [Instalación y Uso](#-instalación-y-uso)
- [Panel Administrativo](#-panel-administrativo)
- [Testing](#-testing)
- [Backend y Base de Datos](#backend-y-base-de-datos)
- [Créditos](#-créditos)

---

## ✨ Características

### 👤 Para Clientes
- **Catálogo de productos** con filtros por categoría, género y búsqueda en tiempo real.
- **Ficha de producto** detallada con selección de cantidad y stock en tiempo real.
- **Carrito de compras** global y persistente (`useReducer` + localStorage).
- **Checkout completo** con validación de RUT, cálculo de envíos y pago simulado.
- **Sistema de usuarios** con registro, inicio de sesión y control de sesión (`Context API`).
- **Blog de moda** con 9 artículos reales, filtros por categoría y sistema de compartir.
- **Formulario de contacto** con validaciones puras y contador de caracteres.
- **Diseño responsive** adaptado a móviles y desktop utilizando **Bootstrap 5**.

### 🔐 Para Administradores
- **Dashboard** con estadísticas dinámicas calculadas desde la base de datos.
- **Gestión de productos (CRUD)** y control de stock crítico.
- **Gestión de categorías** y **usuarios** con roles.
- **Gestión de Órdenes y Boletas**: Visualización de compras y generación de boletas.
- **Reportes**: Cálculo de ventas reales y top de productos más vendidos.
- **Moderación de blogs** y **Bandeja de mensajes** de contacto.

---

## 🚀 Tecnologías

| Tecnología | Versión | Propósito |
|------------|---------|-----------|
| React | 19.x | Librería principal de UI (Componentes) |
| Vite | 8.x | Entorno de desarrollo y empaquetado |
| React Router DOM | 7.x | Enrutamiento SPA (Single Page Application) |
| Bootstrap | 5.x | Framework CSS para diseño responsive |
| Context API | - | Manejo de estado global (Carrito y Sesión) |
| Axios | 1.x | Cliente HTTP del frontend hacia `/api/v1` |
| Spring Boot | 3.x | Backend REST de los tres microservicios (Java 21) |
| MySQL | 8.x | Base de datos real, un esquema por servicio |
| Karma + Jasmine | - | Entorno de testing unitario |
| Testing Library | - | Pruebas de renderizado y eventos en componentes React |

---

## 📁 Estructura del Proyecto

```text
/  (raíz del repositorio)
├── backend/
│   ├── ms-usuarios/        # :8081  autenticación, usuarios y roles (JWT)
│   ├── ms-catalogo/        # :8082  productos, categorías y stock
│   └── ms-boletas/         # :8083  boletas, pagos simulados y semilla de demo
├── docs/                   # ERS, anexos y material de demo (ver docs/demo)
└── grwu-react/             # frontend React + Vite
    ├── public/             # Imágenes, íconos y recursos estáticos
    ├── src/
    │   ├── components/     # Componentes reutilizables (Layout, BlogCard, ProductCard, etc.)
    │   ├── context/        # Contextos globales (CarritoContext, SesionContext, reducers)
    │   ├── data/           # Datos locales no sensibles (blogs, contactos, catálogo de respaldo)
    │   ├── pages/          # Vistas públicas y panel de administración
    │   ├── services/       # Cliente Axios y llamadas a la API REST
    │   ├── styles/         # Hojas de estilo CSS
    │   ├── tests/          # Pruebas unitarias (Jasmine/Karma)
    │   ├── utils/          # Funciones puras (validaciones, formateos)
    │   ├── App.jsx         # Definición de rutas principales
    │   └── main.jsx        # Punto de entrada y Providers
    ├── karma.conf.cjs      # Configuración del entorno de pruebas
    ├── package.json        # Dependencias y scripts
    └── vite.config.js      # Configuración de Vite
```

---

## 🛠️ Instalación y Uso

### Requisitos Previos

- **Frontend:** Node.js `^20.19.0` o `>=22.12.0` (lo exige Vite 8) y npm.
- **Modo completo (recomendado para la demo):** además, JDK 21, MySQL 8, el cliente `mysql.exe` y los Maven Wrapper incluidos en cada microservicio.
- **No se usa Docker:** la demo está definida sobre MySQL 8 local. El lanzador crea el usuario y los esquemas automáticamente si tiene credenciales de administrador.

### Pasos de Instalación

1. **Clonar el repositorio y entrar a la carpeta React**
   ```bash
   git clone https://github.com/OMatinov/Proyecto_E-Commerce
   ```
   ```bash
   cd Proyecto_E-Commerce/grwu-react
   ```

2. **Instalar dependencias**
   ```bash
   npm install
   ```

3. **Iniciar el servidor de desarrollo**
   ```bash
   npm run dev
   ```
   *El sitio estará disponible en `http://localhost:5173/`*

> **Modo completo:** el frontend necesita los tres microservicios para mostrar productos, usuarios y boletas reales. Sigue la sección [Backend y Base de Datos](#backend-y-base-de-datos) antes de abrir la tienda. Para el PC de la entrega existe un lanzador: `docs\demo\levantar-demo.cmd`.

### Usuarios por Defecto (Pruebas)

`ms-usuarios` siembra estos 6 usuarios solo si la tabla está vacía. Las contraseñas se guardan con BCrypt; la clave de todas es `1234`.

| Rol | RUN | Correo | Contraseña |
|-----|-----|--------|------------|
| Administrador | 190110222 | camila.olmedo@duoc.cl | 1234 |
| Administrador | 111111111 | katerine.soto@profesor.duoc.cl | 1234 |
| Vendedor | 172076920 | matias.fuentes@duoc.cl | 1234 |
| Vendedor | 888888888 | cesar.munoz@gmail.com | 1234 |
| Cliente | 205558993 | javiera.contreras@gmail.com | 1234 |
| Cliente | 137954567 | ignacio.reyes@gmail.com | 1234 |

---

## 🔐 Panel Administrativo

### Acceso
1. Iniciar sesión con credenciales de Administrador.
2. Navegar a la ruta `/admin` (o usar el botón de acceso en el perfil).

### Funcionalidades Principales
- **Dashboard**: Estadísticas de blogs, contactos, productos y ventas.
- **Productos**: Crear, editar y eliminar. Filtros por categoría y alertas de stock crítico.
- **Categorías**: CRUD completo.
- **Usuarios**: Gestión de roles (Administrador, Vendedor, Cliente) y validación de RUN.
- **Órdenes**: Historial de compras realizadas por los clientes.
- **Boletas**: Vista detallada de la compra con opción de imprimir.
- **Reportes**: Cálculo dinámico de ingresos y productos más vendidos.
- **Blogs y Contactos**: Moderación de artículos y bandeja de entrada de mensajes.

---

## 🧪 Testing

El proyecto incluye una suite de pruebas unitarias configurada con **Karma y Jasmine**, validando tanto la lógica de negocio pura como el renderizado de componentes React.

Para ejecutar las pruebas:
```bash
npm run test:coverage
```
*Ejecuta la suite una sola vez en Chrome Headless (`.spec.js` y `.spec.jsx`) y genera el reporte de cobertura. Evita `npm test` a secas porque queda observando cambios.*

### Reporte de cobertura (coverage)

```bash
npm test -- --coverage
```
*(equivale a `npm run test:coverage`)*

Ejecuta todas las pruebas una sola vez, instrumenta el código de `src/` con `babel-plugin-istanbul` y genera el reporte con `karma-coverage`:

- **Terminal:** resumen de Statements, Branches, Functions y Lines.
- **HTML:** abrir `coverage/index.html` en el navegador para ver el detalle por carpeta y archivo.
- **lcov:** `coverage/lcov.info` para otras herramientas.

La carpeta `coverage/` se regenera en cada corrida y no se sube al repositorio.

---

## Backend y Base de Datos

La EV3 reemplaza la persistencia en `localStorage` por **tres microservicios Spring Boot** y una base **MySQL 8**. Cada servicio tiene su propio esquema; no hay API Gateway y el frontend llama a cada uno con rutas relativas `/api/v1` a través del proxy de Vite.

### Servicios y puertos

| Servicio | Puerto | Esquema MySQL | Responsabilidad |
|---|---:|---|---|
| `ms-usuarios` | 8081 | `grwu_usuarios` | Login, registro, refresh, usuarios y roles |
| `ms-catalogo` | 8082 | `grwu_catalogo` | Productos, categorías y stock |
| `ms-boletas` | 8083 | `grwu_boletas` | Boletas, detalles, pago simulado y estados |

### 1. Base de datos

La demo usa **MySQL 8 local** (no Docker). El lanzador `docs\demo\levantar-demo.ps1` prepara la base automáticamente: busca `mysql.exe`, crea los esquemas `grwu_usuarios`, `grwu_catalogo` y `grwu_boletas`, crea el usuario de la app si falta y le da permisos.

**Requisitos:**

1. MySQL 8 instalado y corriendo en `localhost:3306`.
2. `mysql.exe` en el `PATH` o en una ubicación típica (`C:\Program Files\MySQL\MySQL Server 8.0\bin`, XAMPP, WAMP). Si está en otra ruta, pásala con `-MysqlRuta`.
3. Un usuario administrador con permiso para crear bases y usuarios (normalmente `root`). Si no lo pasas con `-AdminUser`/`-AdminPassword`, el script lo pedirá de forma interactiva. Si la app ya puede entrar a los tres esquemas, no pide nada y no modifica la base.

**Preparar solo la base (sin levantar servicios):**

```powershell
powershell -ExecutionPolicy Bypass -File docs\demo\levantar-demo.ps1 `
  -DbUser grwu -DbPassword grwu `
  -AdminUser root -AdminPassword "tu-clave-root" `
  -SoloBaseDatos
```

Salida esperada: `Base lista: grwu puede usar grwu_usuarios, grwu_catalogo y grwu_boletas.`

**Alternativa manual** si prefieres crear el usuario tú mismo:

```sql
CREATE DATABASE IF NOT EXISTS grwu_usuarios CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS grwu_catalogo CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS grwu_boletas CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS 'grwu'@'localhost' IDENTIFIED BY 'grwu';
CREATE USER IF NOT EXISTS 'grwu'@'127.0.0.1' IDENTIFIED BY 'grwu';
GRANT ALL PRIVILEGES ON grwu_usuarios.* TO 'grwu'@'localhost';
GRANT ALL PRIVILEGES ON grwu_catalogo.* TO 'grwu'@'localhost';
GRANT ALL PRIVILEGES ON grwu_boletas.* TO 'grwu'@'localhost';
GRANT ALL PRIVILEGES ON grwu_usuarios.* TO 'grwu'@'127.0.0.1';
GRANT ALL PRIVILEGES ON grwu_catalogo.* TO 'grwu'@'127.0.0.1';
GRANT ALL PRIVILEGES ON grwu_boletas.* TO 'grwu'@'127.0.0.1';
FLUSH PRIVILEGES;
```

`ms-usuarios` y `ms-boletas` también pueden crear su esquema al arrancar (`createDatabaseIfNotExist=true`), pero el lanzador crea los tres para que `ms-catalogo` no falle.

### 2. Variables de entorno

Copia los nombres de `.env.example` y expórtalos en la terminal (o configúralos en el run de IntelliJ). Spring Boot **no** lee el archivo `.env` por sí solo. No se versionan secretos.

| Variable | Servicios | Ejemplo | Nota |
|---|---|---|---|
| `JWT_SECRET` | los tres | cadena de 32+ caracteres | **Debe ser idéntica** en los tres; si no, `ms-boletas` responde 401 |
| `DB_HOST` / `DB_PORT` | los tres | `localhost` / `3306` | |
| `DB_USER` / `DB_PASSWORD` | los tres | `grwu` / `grwu` | |
| `SERVICE_KEY` | `ms-catalogo` y `ms-boletas` | cadena larga | Clave interna para descontar stock |
| `SEMILLA_BOLETAS` | `ms-boletas` | `true` | `false` desactiva la semilla de demo |
| `PASARELA_PROBABILIDAD_RECHAZO` | `ms-boletas` | `0.10` | Pasarela simulada |

### 3. Levantar los servicios

En tres terminales, desde la raíz del repositorio:

```bash
# 1) Catálogo (primero: siembra 13 categorías y 102 productos)
cd backend/ms-catalogo && ./mvnw spring-boot:run

# 2) Usuarios (siembra los 6 usuarios de prueba)
cd backend/ms-usuarios && ./mvnw spring-boot:run

# 3) Boletas (siembra la historia de ventas de demo)
cd backend/ms-boletas && ./mvnw spring-boot:run
```

En Windows usa `mvnw.cmd`. Los tres microservicios ya incluyen su Maven Wrapper.

**Atajo para la entrega (Windows):**

```powershell
powershell -ExecutionPolicy Bypass -File docs\demo\levantar-demo.ps1 `
  -DbUser grwu -DbPassword grwu `
  -AdminUser root -AdminPassword "tu-clave-root"
```

El script prepara la base (usuario + tres esquemas), genera `JWT_SECRET` y `SERVICE_KEY` efímeros para esa corrida, abre una ventana por servicio, espera los puertos y verifica que Reportes tenga las boletas de demo. Si ya preparaste la base antes, no necesitas `-AdminUser`/`-AdminPassword`: el script detecta que la app ya puede entrar a los tres esquemas y no modifica nada. Si aún no está preparada y no pasas administrador, lo pedirá por consola.

**Si el PC tiene MySQL 8 instalado pero no conoces la clave de `root`:**

No necesitas esa clave. `docs\demo\mysql-demo.ps1` levanta una segunda instancia de MySQL 8 con su propia carpeta de datos (`C:\Users\Public\GRWU\mysql-demo-data`), en `127.0.0.1:3307`, y arranca la demo contra ella. Usa los mismos binarios de MySQL instalados, pero no toca el servicio, el data dir ni la clave del MySQL existente.

```powershell
docs\demo\INICIAR_DEMO.cmd
```

Ese comando crea la base si no existe, prepara `grwu` y los tres esquemas, levanta los microservicios y deja el frontend en `http://localhost:5173`. Si la base de demo ya existe, la reutiliza. Para detener solo esa instancia:

```powershell
docs\demo\DETENER_DEMO.cmd
```

Para recrear la base de demo desde cero:

```powershell
powershell -ExecutionPolicy Bypass -File docs\demo\mysql-demo.ps1 -Reiniciar
```

La primera vez que se ejecuta en un PC, Maven y `npm install` necesitan internet. Si el PC no tiene, hay que llevar los jars y `node_modules` ya preparados.

### 4. Swagger

- `http://localhost:8081/swagger-ui/index.html`
- `http://localhost:8082/swagger-ui/index.html`
- `http://localhost:8083/swagger-ui/index.html`

### 5. Semilla de demostración (idempotente)

Cada servicio carga datos solo si su tabla correspondiente está vacía, así que reiniciar no duplica nada:

| Servicio | Qué siembra | Archivo |
|---|---|---|
| `ms-catalogo` | 13 categorías y 102 productos | `src/main/resources/seed/*.json` |
| `ms-usuarios` | 6 usuarios con clave `1234` (BCrypt) | `SemillaUsuarios.java` |
| `ms-boletas` | 68 boletas reales de ago–dic 2026, con los 5 estados | `src/main/resources/seed/boletas.json` |

La semilla de boletas está pensada para que **Reportes muestre ventas reales desde un clon limpio**: entre $800.000 y $1.000.000 por mes entre agosto y diciembre de 2026, repartidas entre Javiera e Ignacio. Son ventas ya cerradas: no pasan por la pasarela ni descuentan stock del catálogo actual (las compras en vivo sí lo hacen).

**Para reiniciar la historia de demo:** detén `ms-boletas`, elimina el esquema y vuelve a arrancar.

```sql
DROP DATABASE IF EXISTS grwu_boletas;
```

```bash
cd backend/ms-boletas && ./mvnw spring-boot:run
```

Para arrancar sin la semilla: `SEMILLA_BOLETAS=false`.

---

## 💾 Datos: API y localStorage

En la EV3 los datos de negocio viven en MySQL y se consumen por API REST a través de `src/services/`:

- **Productos y categorías:** `ms-catalogo` (`/api/v1/productos`, `/api/v1/categorias`).
- **Boletas:** `ms-boletas` (`/api/v1/boletas`); el backend recalcula subtotal, envío, total y stock.
- **Usuarios y sesión:** `ms-usuarios` (`/api/v1/auth`, `/api/v1/usuarios`).

`localStorage` queda solo para datos no sensibles: el refresh token, el carrito (`GRWU_Cart`), los blogs (`grwu_blogs`) y los contactos (`grwu_contactos`). Usuarios, productos, categorías y boletas nunca se guardan ahí.

### Estructura de una boleta (respuesta de `ms-boletas`)
```javascript
{
  id: "ORD-20260001",
  numero: 20260001,
  fecha: "2026-11-17T10:30:00Z",
  usuarioRun: "20555899-3",
  cliente: { nombre, apellidos, correo },
  direccion: { calle, departamento, indicaciones, region, comuna },
  items: [{ productoId: "p-001", nombre, imagen, categoria, precioUnitario, cantidad, subtotal }],
  subtotal: 24990,
  envio: 0,
  total: 24990,
  despacho: "estandar", // estandar | premium
  metodoPago: "credito", // credito | debito | transferencia
  estado: "pagada", // pagada | rechazada | enviada | entregada | cancelada
  motivoRechazo: null
}
```

Los componentes siguen viendo cada ítem con `qty` y `precio`: `src/services/adapters.js` traduce `cantidad`/`precioUnitario` de la API al formato del carrito.

---

## 👥 Créditos

### Desarrolladores
- **Matías** - Catálogo, Productos y Categorías.
- **César** - Usuarios, Autenticación, Carrito y Checkout.
- **Katerine** - Contenido (Blogs, Nosotros, Contacto), Panel Admin y Testing.

### Institución
**Duoc UC** - Proyecto académico de Desarrollo FullStack II.

### Año
© 2026 Get Ready With Us

---
<div align="center">
**Get Ready With Us** - Tu destino online para la moda urbana 🇨🇱
</div>






