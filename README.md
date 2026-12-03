<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/branding/logo_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/branding/logo_light.png">
    <img alt="Logo Responsabilidad Financiera" src="assets/branding/logo_light.png" width="128" height="128">
  </picture>

  <h1>Mis Finanzas (<code>appResponsabilidadFinanciera</code>)</h1>

  <p>
    Aplicación móvil multiusuario de finanzas personales desarrollada con <strong>Flutter</strong>, bajo una arquitectura <strong>Offline-First</strong> (SQLite local + sincronización en la nube con <strong>Supabase PostgreSQL</strong>). Diseñada para registrar gastos, ingresos, cambios entre cuentas y préstamos de forma instantánea —incluso sin conexión a internet— manteniendo aislamiento estricto de datos por usuario.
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

## Características principales

* **Autenticación y Multiusuario:** Inicio de sesión nativo con **Google (OAuth 2.0 / OIDC)** y registro/acceso con correo y contraseña mediante Supabase Auth.
* **Arquitectura Offline-First:** Todas las lecturas y escrituras se ejecutan primero en **SQLite** para respuesta inmediata; `SyncService` sincroniza los cambios en segundo plano al recuperar conexión.
* **Gestión de Cuentas y Cambios (`Efectivo ⇄ Banco / QR`):** Control de saldos en tiempo real con soporte para transferencias entre cuentas que actualizan ambos saldos sin distorsionar reportes ni presupuestos.
* **Registro Rápido de Movimientos:** Gastos e ingresos con selector de fecha, cuenta, categorías y subcategorías personalizables (incluyendo creación al vuelo).
* **Control de Préstamos (`¿Quién me debe?`):** Registro de dinero prestado, fechas de cobro, abonos parciales o totales y ajuste automático del saldo de la cuenta de origen/destino.
* **Reportes y Detector de Gastos Hormiga:** Visualización de distribución de gastos (`fl_chart`), drill-down por subcategorías, seguimiento de presupuesto y detección de pequeños gastos recurrentes.
* **Cierre de Sesión Seguro:** Sincroniza cambios pendientes (advirtiendo si el dispositivo está offline), limpia las 7 tablas locales de SQLite e invalida la memoria caché de Riverpod para evitar fugas de datos entre cuentas.

---

## Arquitectura y Seguridad

1. **Multi-tenancy con Row Level Security (RLS):**
   Todas las tablas en Supabase comparten esquema e incluyen `user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE` con índices B-Tree dedicados. El acceso al rol `anon` está revocado y cada tabla aplica políticas estrictas:

   ```sql
   USING (auth.uid() = user_id)
   WITH CHECK (auth.uid() = user_id)
   ```

   La protección se garantiza a nivel de motor PostgreSQL (defensa en profundidad).

2. **Onboarding Atómico en el Servidor (Trigger):**
   Al crearse un nuevo usuario en `auth.users`, el trigger `handle_new_user()` (`SECURITY DEFINER`, `SET search_path = public`) genera automáticamente sus cuentas iniciales (`Efectivo`, `Banco / QR`), categorías y subcategorías con UUIDs únicos (`gen_random_uuid()`), evitando colisiones de llaves primarias entre usuarios.

3. **Sincronización en Orden Topológico (FK-Safe):**
   * **Pull / Hidratación (padres → hijos):** `accounts` → `categories` → `subcategories` → `transactions`, `loans` → `loan_payments`, `transfers`.
   * **Limpieza local al cerrar sesión (hijos → padres):** `loan_payments`, `loans`, `transactions`, `transfers` → `subcategories` → `categories`, `accounts`.
   * **Soft-Delete:** Los registros eliminados se marcan con `sync_status = 'deleted'` para propagar borrados de forma segura entre dispositivos.

---

## Stack Tecnológico

| Capa | Tecnología |
| :--- | :--- |
| **Framework móvil** | Flutter (Dart) + Material 3 (Tema Claro/Oscuro, Edge-to-Edge) |
| **Gestión de estado** | Riverpod (`flutter_riverpod`) |
| **Base de datos local** | SQLite (`sqflite`) |
| **Backend & Cloud DB** | Supabase (PostgreSQL + PostgREST) |
| **Autenticación** | Supabase Auth + `google_sign_in` (v7 nativo) |
| **Gráficos y utilidades** | `fl_chart`, `intl`, `uuid`, `connectivity_plus`, `shared_preferences` |

---

## Modelo de Datos (7 Tablas)

* `accounts`: Billeteras del usuario (`Efectivo`, `Banco / QR`) y saldo inicial.
* `categories`: Categorías de gasto/ingreso, ícono, color y bandera `is_ant_expense`.
* `subcategories`: Subcategorías enlazadas a `categories`.
* `transactions`: Movimientos de ingresos y gastos.
* `loans`: Préstamos otorgados, estado (`pending`, `partial`, `paid`) y montos.
* `loan_payments`: Abonos parciales o totales vinculados a un préstamo.
* `transfers`: Transferencias/cambios entre cuentas propias (excluidas de reportes de gasto y presupuesto).

---

## Instalación y Configuración

### 1. Clonar el repositorio

```bash
git clone https://github.com/Triwot/appResponsabilidadFInanciera.git
cd appResponsabilidadFInanciera
flutter pub get
```

### 2. Configurar Supabase

1. Crea un proyecto en [Supabase](https://supabase.com/).
2. Abre el **SQL Editor**, pega y ejecuta el contenido completo de [`supabase/schema.sql`](supabase/schema.sql) (crea las 7 tablas, índices, políticas RLS y el trigger `handle_new_user`).
3. En **Authentication → Providers**:
   * Activa **Email** (opcional: desactiva *Confirm email* si deseas acceso inmediato en pruebas sin Deep Links).
   * Activa **Google**, pega tu **Web Client ID** (y Android Client ID separados por coma) y tu **Client Secret** de Google Cloud.

### 3. Configurar Google Cloud OAuth (Android)

1. En [Google Cloud Console](https://console.cloud.google.com/) → **Google Auth Platform**, configura la pantalla de consentimiento como **Externo**.
2. Obtén la huella SHA-1 de tu entorno local:

   ```bash
   cd android && ./gradlew signingReport && cd ..
   ```

3. Crea dos clientes OAuth en el mismo proyecto:
   * **Aplicación Web:** agrega el Callback URL de Supabase (`https://<TU_PROYECTO>.supabase.co/auth/v1/callback`).
   * **Android:** ingresa el nombre de paquete `com.triwot.app_responsabilidad_financiera` y tu huella SHA-1.

### 4. Variables de entorno (`--dart-define`)

Las credenciales nunca se guardan en el repositorio. Pásalas en tiempo de compilación/ejecución:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<TU_PROYECTO>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<TU_SUPABASE_ANON_KEY> \
  --dart-define=GOOGLE_WEB_CLIENT_ID=<TU_GOOGLE_WEB_CLIENT_ID>
```

*(Si ejecutas `flutter run` sin `--dart-define`, la app entra en **Modo Solo Local** usando SQLite con datos semilla locales, ideal para pruebas rápidas sin backend).*

---

## Compilación de APK y Pruebas

### Análisis estático y pruebas unitarias

```bash
flutter analyze
flutter test
```

### Generar APK Release e instalar por USB

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://<TU_PROYECTO>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<TU_SUPABASE_ANON_KEY> \
  --dart-define=GOOGLE_WEB_CLIENT_ID=<TU_GOOGLE_WEB_CLIENT_ID>

adb install -r build/app/outputs/flutter-apk/app-release.apk
```

---

## Autor

Desarrollado por **Triwot** — [GitHub](https://github.com/Triwot)
