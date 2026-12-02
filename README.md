<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/branding/logo_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/branding/logo_light.png">
    <img alt="Logo Responsabilidad Financiera" src="assets/branding/logo_light.png" width="128" height="128">
  </picture>

  <h1>Mis Finanzas · appResponsabilidadFinanciera</h1>

  <p>
    Aplicación móvil de finanzas personales <strong>Offline-First</strong> en Bolivianos (<code>Bs.</code>), diseñada para registrar gastos diarios en menos de 5 segundos, controlar préstamos y detectar gastos hormiga, con sincronización híbrida en la nube vía Supabase.
  </p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.50%2B-02569B?logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-3.14%2B-0175C2?logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/SQLite-Offline--First-003B57?logo=sqlite&logoColor=white" alt="SQLite" />
    <img src="https://img.shields.io/badge/Supabase-PostgreSQL-3FCF8E?logo=supabase&logoColor=white" alt="Supabase" />
    <img src="https://img.shields.io/badge/Riverpod-3.5-00A8E8" alt="Riverpod" />
  </p>
</div>

---

## ¿Qué problema resuelve?

Llevar control del dinero del día a día suele fracasar cuando registrar un gasto pequeño (un pasaje en minibús, un café o recarga de megas) toma demasiados pasos o depende de tener conexión a internet.

**appResponsabilidadFinanciera** resuelve esto combinando:
- **Velocidad de registro (< 5 segundos):** toda lectura y escritura ocurre primero sobre SQLite local para respuesta instantánea sin internet.
- **Control en Bolivianos (`Bs.`):** separación clara entre **Efectivo** y **Banco / QR**.
- **Visibilidad real:** seguimiento de dinero prestado a terceros (*"¿Quién me debe?"*) y detección automática de **gastos hormiga**.
- **Modo Solo Local o Híbrido:** funciona 100% offline desde el primer minuto y sincroniza automáticamente con Supabase cuando configuras tus credenciales.

---

## Características principales

### 1. Dashboard (`DashboardScreen`)
- **Saldo total disponible en `Bs.`** con desglose inmediato entre **Efectivo** y **Banco / QR**.
- **Tarjetas de gasto acumulado:** **Hoy**, **Esta Semana**, **Este Mes** y acceso directo al **Acumulado del Año**.
- **Barra de presupuesto (diario y mensual):** semáforo visual que cambia entre verde (`< 70%`), amarillo (`70%–90%`) y rojo (`>= 90%`).
- **Alerta de préstamos activos:** tarjeta *"Me deben: Bs. X (N personas)"* con navegación directa al módulo de préstamos.
- **Últimos movimientos:** listado con ícono y color de categoría, etiqueta de subcategoría, cuenta, fecha y eliminación lógica.
- **Indicador discreto de sincronización:** muestra estado (`Solo local`, `En línea`, `N pend.`, `Sin red`) y permite sincronizar manualmente.

### 2. Registro Rápido (`QuickTransactionSheet`)
- Accesible desde cualquier pestaña mediante el botón flotante **`+`**.
- Selector superior **Gasto / Ingreso** y selector rápido de cuenta (**Efectivo** / **Banco / QR**).
- **Flujo jerárquico `Categoría → Subcategoría`:**
  - *Transporte* → `Minibús`, `Teleférico`, `Taxi`, `Trufi / Moto`
  - *Comida* → `Almuerzo`, `Desayuno / Cena`, `Compra de producto`
  - *Entretenimiento* → `Cenas con alguien`, `Fiestas / Salidas`, `Cine / Otros`
  - *Gastos Hormiga* (`is_ant_expense = true`) → `Coca-Cola / Sodas`, `Megas / Saldo`, `Snacks / Dulces`
  - *Otros Gastos* → `Servicios`, `Universidad`, `Varios`
  - *Ingresos* → `Sueldo`, `Beca UMSA`, `Proyectos Web / Ventas`, `Otros Ingresos`
- Chip **`+ Nueva`** para crear subcategorías al vuelo sin salir del formulario.
- Campo grande para monto en `Bs.`, nota corta opcional y selector de fecha.

### 3. Módulo de Préstamos ("¿Quién me debe?", `LoansScreen`)
- Resumen superior con total por cobrar en `Bs.` y cantidad de personas pendientes.
- Filtros entre **Pendientes** (`pending` y `partial`) y **Pagados** (`paid`).
- Creación de préstamos con persona, monto, cuenta de origen (descuenta del saldo disponible), motivo opcional, fecha y fecha tentativa de cobro (resaltada en rojo si ya venció).
- **Abonos parciales o pago total (`RegisterPaymentSheet`):** transacción atómica en SQLite que elige la cuenta receptora (`Efectivo` / `Banco / QR`), suma automáticamente al saldo disponible, actualiza el estado (`pending` → `partial` → `paid`) y guarda el historial desplegable de abonos.

### 4. Reportes y Analítica (`ReportsScreen`)
- Selector de período (**Día**, **Semana**, **Mes**, **Año**) con navegación `<` y `>` entre fechas.
- Resumen de **Ingresos**, **Gastos** y **Balance Neto** (ahorro o déficit) en `Bs.`.
- **Gráfico circular interactivo (`PieChart` de `fl_chart`)** y ranking porcentual por categoría.
- **Drill-down por categoría (`CategoryDrilldownSheet`):** al tocar cualquier categoría se abre el desglose exacto por subcategorías y las transacciones del período.
- **Detector de Gastos Hormiga:** tarjeta dedicada que suma los gastos marcados con `is_ant_expense = true` (a nivel de categoría o subcategoría) y muestra su porcentaje sobre el gasto total del período.

### 5. Gestión, Ajustes y Branding (`CategoriesSettingsScreen` & `SplashScreen`)
- **CRUD de Categorías y Subcategorías:** crear, editar (nombre, ícono, color, marca de gasto hormiga) y eliminar lógicamente (`sync_status = 'deleted'`).
- **Saldos iniciales:** edición del saldo inicial de `Efectivo` y `Banco / QR`.
- **Presupuestos y Apariencia:** límites diario/mensual en `Bs.` y selector de tema (**Sistema**, **Claro**, **Oscuro**).
- **Identidad visual:** `SplashScreen` animada con logo adaptativo (`AppLogo`) y firma **`by Triwot`**, ícono adaptativo Android y logo compacto en el `AppBar`.

---

## Arquitectura y Modelo Híbrido Offline-First

La aplicación implementa una **Clean Architecture simplificada por features** con SQLite como fuente principal de verdad para la UI:

```text
[ UI (Flutter + Riverpod) ]
           │
           ▼  Lectura/Escritura instantánea
[ SQLite Local (sqflite) ]  ──(UUID v4, sync_status, updated_at)
           │
           ▼  Background / Manual / Reconexión (connectivity_plus)
[ SyncService (Push FK-order → Pull Incremental LWW) ]
           │
           ▼  Si hay credenciales (--dart-define)
[ Supabase (PostgreSQL + RLS) ]
```

### Cómo funciona la sincronización (`SyncService`)
1. **Identificadores en cliente:** cada entidad genera su `UUID v4` en el dispositivo antes de guardarse en SQLite (`AppDatabase`).
2. **Estados de sincronización (`sync_status`):**
   - `pending`: registro creado o editado localmente pendiente de subir.
   - `synced`: registro sincronizado con Supabase.
   - `deleted`: borrado lógico (tombstone) para propagar eliminaciones entre dispositivos sin romper llaves foráneas históricas.
3. **Ciclo Push → Pull:** cuando `EnvConfig.isSupabaseReady` es `true` y `connectivity_plus` detecta red, `SyncService` sube primero los cambios locales respetando el orden de llaves foráneas (`accounts` → `categories` → `subcategories` → `transactions` → `loans` → `loan_payments`) y luego descarga registros remotos más recientes aplicando resolución **Last-Write-Wins (LWW)** por `updated_at`.
4. **Modo Solo Local seguro:** si no se proveen `SUPABASE_URL` y `SUPABASE_ANON_KEY`, `SyncService` opera en modo local sin bloquear ni lanzar errores.

### Estructura del proyecto

```text
lib/
├── core/
│   ├── config/          # EnvConfig (--dart-define y detección Solo Local / Supabase)
│   ├── constants/       # Nombres de tablas, moneda (Bs.) y claves de preferencias
│   ├── theme/           # AppTheme (Material 3 Light/Dark) y ThemeModeNotifier
│   ├── utils/           # AppFormatters (moneda Bs., fechas, íconos y colores)
│   └── widgets/         # AppLogo adaptativo (logo_light.png / logo_dark.png)
├── data/
│   ├── local/           # AppDatabase (SQLite) y SeedData
│   ├── models/          # Account, Category, Subcategory, TransactionModel, Loan, LoanPayment
│   ├── repositories/    # FinanceRepository, LoanRepository, ReportsRepository, BudgetRepository y Providers
│   └── sync/            # SyncService, RemoteSyncAdapter y SyncStateNotifier
└── features/
    ├── splash/          # SplashScreen animada ("by Triwot")
    ├── dashboard/       # DashboardScreen, SyncStatusBadge, BudgetProgressCard
    ├── transactions/    # QuickTransactionSheet (Registro rápido < 5s)
    ├── loans/           # LoansScreen, NewLoanSheet, RegisterPaymentSheet
    ├── reports/         # ReportsScreen, CategoryDrilldownSheet
    └── categories/      # CategoriesSettingsScreen, CategoryEditorSheet

assets/branding/         # Logos claro/oscuro e íconos adaptativos Android (1024x1024)
supabase/schema.sql      # Esquema PostgreSQL, índices, RLS, permisos GRANT y seed data
test/                    # Pruebas unitarias de repositorios/sync y pruebas de widgets
```

### Tablas de la base de datos

| Tabla | Propósito | Campos principales |
| :--- | :--- | :--- |
| `accounts` | Billeteras (`Efectivo`, `Banco / QR`) | `id`, `name`, `initial_balance`, `sync_status`, `updated_at` |
| `categories` | Categorías de gasto e ingreso | `id`, `name`, `type`, `icon_name`, `color_hex`, `is_ant_expense`, `sync_status`, `updated_at` |
| `subcategories` | Subcategorías asociadas a una categoría | `id`, `category_id`, `name`, `is_ant_expense`, `sync_status`, `updated_at` |
| `transactions` | Movimientos de gasto o ingreso | `id`, `type`, `amount`, `category_id`, `subcategory_id`, `account_id`, `note`, `date`, `sync_status`, `updated_at` |
| `loans` | Préstamos otorgados (*¿Quién me debe?*) | `id`, `person_name`, `total_amount`, `paid_amount`, `reason`, `loan_date`, `due_date`, `status`, `account_id`, `sync_status`, `updated_at` |
| `loan_payments` | Abonos parciales o totales a préstamos | `id`, `loan_id`, `amount`, `payment_date`, `account_id`, `sync_status`, `updated_at` |

El saldo actual de cada cuenta se calcula dinámicamente en SQLite como:
`initial_balance + ingresos - gastos - préstamos_otorgados + abonos_recibidos` (excluyendo registros con `sync_status = 'deleted'`).

---

## Tecnologías utilizadas

- **Framework y UI:** Flutter (`material_ui ^1.1.0`, Material 3, temas Claro y Oscuro)
- **Gestión de estado:** `flutter_riverpod ^3.5.0`
- **Base de datos local:** `sqflite ^2.4.6` + `path ^1.9.1`
- **Backend y nube:** `supabase_flutter ^2.18.3`
- **Gráficos:** `fl_chart ^1.3.2`
- **Utilidades:** `intl ^0.20.3`, `uuid ^4.6.0`, `connectivity_plus ^7.3.2`, `shared_preferences ^2.5.6`
- **Pruebas y branding (dev):** `flutter_test`, `sqflite_common_ffi ^2.4.7`, `flutter_launcher_icons ^0.14.4`

---

## Instalación y configuración paso a paso

### Requisitos previos
- **Flutter SDK** (`3.50+` / **Dart `^3.14.0`**)
- **Android SDK** configurado (para emulador o dispositivo físico Android)
- Una cuenta gratuita en **Supabase** *(opcional, solo si deseas sincronización en la nube)*

### 1. Clonar el repositorio e instalar dependencias

```bash
git clone <URL_DEL_REPOSITORIO>
cd appResponsabilidadFinanciera
flutter pub get
```

---

### 2. Ejecutar la aplicación

#### Opción A — Modo Solo Local (sin Supabase)
No requiere ninguna configuración externa; al iniciar se crea la base SQLite con las cuentas y categorías semilla:

```bash
flutter run
```

#### Opción B — Modo Híbrido con Supabase
1. Ingresa al **SQL Editor** de tu proyecto en Supabase y ejecuta completo el archivo [`supabase/schema.sql`](supabase/schema.sql) (crea las 6 tablas, índices, políticas RLS, permisos `GRANT` y los mismos UUIDs semilla que SQLite).
2. Ejecuta o compila la app pasando tus variables de entorno mediante `--dart-define` (reemplazando los valores de ejemplo por los de tu proyecto):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://tu-proyecto.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=tu-publishable-o-anon-key
```

Para compilar el APK de producción en modo Release con sincronización habilitada:

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://tu-proyecto.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=tu-publishable-o-anon-key
```

El APK generado quedará en `build/app/outputs/flutter-apk/app-release.apk`.

---

### 3. Comandos de verificación

Ejecuta el analizador estático y la suite completa de pruebas (base de datos, sincronización, repositorios, préstamos, reportes, splash y registro rápido):

```bash
flutter analyze
flutter test
```

---

<p align="center">
  <sub>Desarrollado <strong>by Triwot</strong></sub>
</p>
