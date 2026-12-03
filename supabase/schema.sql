-- ============================================================================
-- appResponsabilidadFinanciera - Supabase PostgreSQL Schema & Seed Data
-- Ejecutar en el SQL Editor de Supabase.
-- ============================================================================

-- Extensión para UUID si se requiere en consultas del lado del servidor
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. TABLAS PRINCIPALES
-- ============================================================================

-- Billeteras / Cuentas
CREATE TABLE IF NOT EXISTS public.accounts (
  id UUID PRIMARY KEY,
  name TEXT NOT NULL,
  initial_balance DOUBLE PRECISION NOT NULL DEFAULT 0,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Categorías principales
CREATE TABLE IF NOT EXISTS public.categories (
  id UUID PRIMARY KEY,
  name TEXT NOT NULL,
  type TEXT NOT NULL CHECK (type IN ('expense', 'income')),
  icon_name TEXT NOT NULL,
  color_hex TEXT NOT NULL,
  is_ant_expense BOOLEAN NOT NULL DEFAULT FALSE,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Subcategorías
CREATE TABLE IF NOT EXISTS public.subcategories (
  id UUID PRIMARY KEY,
  category_id UUID NOT NULL REFERENCES public.categories(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  is_ant_expense BOOLEAN NOT NULL DEFAULT FALSE,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Transacciones (Ingresos y Gastos)
CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID PRIMARY KEY,
  type TEXT NOT NULL CHECK (type IN ('expense', 'income')),
  amount DOUBLE PRECISION NOT NULL CHECK (amount >= 0),
  category_id UUID NOT NULL REFERENCES public.categories(id),
  subcategory_id UUID NULL REFERENCES public.subcategories(id) ON DELETE SET NULL,
  account_id UUID NOT NULL REFERENCES public.accounts(id),
  note TEXT NULL,
  date TIMESTAMPTZ NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Préstamos de dinero
CREATE TABLE IF NOT EXISTS public.loans (
  id UUID PRIMARY KEY,
  person_name TEXT NOT NULL,
  total_amount DOUBLE PRECISION NOT NULL CHECK (total_amount >= 0),
  paid_amount DOUBLE PRECISION NOT NULL DEFAULT 0 CHECK (paid_amount >= 0),
  reason TEXT NULL,
  loan_date TIMESTAMPTZ NOT NULL,
  due_date TIMESTAMPTZ NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'partial', 'paid')),
  account_id UUID NOT NULL REFERENCES public.accounts(id),
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTAMPTZ NOT NULL DEFAULT NOW()
);

-- Abonos parciales o totales a préstamos
CREATE TABLE IF NOT EXISTS public.loan_payments (
  id UUID PRIMARY KEY,
  loan_id UUID NOT NULL REFERENCES public.loans(id) ON DELETE CASCADE,
  amount DOUBLE PRECISION NOT NULL CHECK (amount > 0),
  payment_date TIMESTAMPTZ NOT NULL,
  account_id UUID NOT NULL REFERENCES public.accounts(id),
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 2. ÍNDICES PARA SINCRONIZACIÓN INCREMENTAL Y CONSULTAS RÁPIDAS
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_accounts_updated_at ON public.accounts(updated_at);
CREATE INDEX IF NOT EXISTS idx_categories_updated_at ON public.categories(updated_at);
CREATE INDEX IF NOT EXISTS idx_subcategories_category_id ON public.subcategories(category_id);
CREATE INDEX IF NOT EXISTS idx_subcategories_updated_at ON public.subcategories(updated_at);
CREATE INDEX IF NOT EXISTS idx_transactions_date ON public.transactions(date DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_category_id ON public.transactions(category_id);
CREATE INDEX IF NOT EXISTS idx_transactions_account_id ON public.transactions(account_id);
CREATE INDEX IF NOT EXISTS idx_transactions_updated_at ON public.transactions(updated_at);
CREATE INDEX IF NOT EXISTS idx_loans_status ON public.loans(status);
CREATE INDEX IF NOT EXISTS idx_loans_updated_at ON public.loans(updated_at);
CREATE INDEX IF NOT EXISTS idx_loan_payments_loan_id ON public.loan_payments(loan_id);
CREATE INDEX IF NOT EXISTS idx_loan_payments_updated_at ON public.loan_payments(updated_at);

-- ============================================================================
-- 3. ROW LEVEL SECURITY (RLS) BÁSICO
-- ============================================================================
-- Nota: Esta aplicación está pensada inicialmente para uso personal sin login
-- obligatorio o con Supabase Auth. Por defecto habilitamos RLS y definimos
-- políticas permisivas para el rol anon/authenticated de tu proyecto privado;
-- si agregas Supabase Auth multiusuario más adelante, añade una columna
-- user_id UUID DEFAULT auth.uid() y restringe USING (auth.uid() = user_id).

ALTER TABLE public.accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subcategories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loan_payments ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'accounts',
    'categories',
    'subcategories',
    'transactions',
    'loans',
    'loan_payments'
  ]
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS "allow_all_%s" ON public.%I', tbl, tbl);
    EXECUTE format(
      'CREATE POLICY "allow_all_%s" ON public.%I FOR ALL TO anon, authenticated USING (true) WITH CHECK (true)',
      tbl,
      tbl
    );
  END LOOP;
END $$;

-- ============================================================================
-- 4. DATOS SEMILLA (SEED DATA)
-- ============================================================================
-- Se usan UUIDs fijos idénticos a los de SQLite local para evitar duplicados
-- al sincronizar por primera vez.

-- Cuentas
INSERT INTO public.accounts (id, name, initial_balance, sync_status, updated_at)
VALUES
  ('10000000-0000-4000-8000-000000000001', 'Efectivo', 0, 'synced', '2026-01-01T00:00:00Z'),
  ('10000000-0000-4000-8000-000000000002', 'Banco / QR', 0, 'synced', '2026-01-01T00:00:00Z')
ON CONFLICT (id) DO NOTHING;

-- Categorías de Gasto
INSERT INTO public.categories (id, name, type, icon_name, color_hex, is_ant_expense, sync_status, updated_at)
VALUES
  ('20000000-0000-4000-8000-000000000001', 'Transporte', 'expense', 'directions_bus', '#2563EB', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('20000000-0000-4000-8000-000000000002', 'Comida', 'expense', 'restaurant', '#EA580C', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('20000000-0000-4000-8000-000000000003', 'Entretenimiento', 'expense', 'celebration', '#9333EA', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('20000000-0000-4000-8000-000000000004', 'Gastos Hormiga', 'expense', 'bug_report', '#E11D48', TRUE, 'synced', '2026-01-01T00:00:00Z'),
  ('20000000-0000-4000-8000-000000000005', 'Otros Gastos', 'expense', 'receipt_long', '#64748B', FALSE, 'synced', '2026-01-01T00:00:00Z')
ON CONFLICT (id) DO NOTHING;

-- Categorías de Ingreso
INSERT INTO public.categories (id, name, type, icon_name, color_hex, is_ant_expense, sync_status, updated_at)
VALUES
  ('20000000-0000-4000-8000-000000000006', 'Sueldo', 'income', 'payments', '#16A34A', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('20000000-0000-4000-8000-000000000007', 'Beca UMSA', 'income', 'school', '#0D9488', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('20000000-0000-4000-8000-000000000008', 'Proyectos Web / Ventas', 'income', 'laptop_mac', '#0284C7', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('20000000-0000-4000-8000-000000000009', 'Otros Ingresos', 'income', 'savings', '#65A30D', FALSE, 'synced', '2026-01-01T00:00:00Z')
ON CONFLICT (id) DO NOTHING;

-- Subcategorías de Gasto
INSERT INTO public.subcategories (id, category_id, name, is_ant_expense, sync_status, updated_at)
VALUES
  -- Transporte
  ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', 'Minibús', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000001', 'Teleférico', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000001', 'Taxi', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000001', 'Trufi / Moto', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  -- Comida
  ('30000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000002', 'Almuerzo', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000006', '20000000-0000-4000-8000-000000000002', 'Desayuno / Cena', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000007', '20000000-0000-4000-8000-000000000002', 'Compra de producto', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  -- Entretenimiento
  ('30000000-0000-4000-8000-000000000008', '20000000-0000-4000-8000-000000000003', 'Cenas con alguien', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000009', '20000000-0000-4000-8000-000000000003', 'Fiestas / Salidas', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000010', '20000000-0000-4000-8000-000000000003', 'Cine / Otros', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  -- Gastos Hormiga
  ('30000000-0000-4000-8000-000000000011', '20000000-0000-4000-8000-000000000004', 'Coca-Cola / Sodas', TRUE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000012', '20000000-0000-4000-8000-000000000004', 'Megas / Saldo', TRUE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000013', '20000000-0000-4000-8000-000000000004', 'Snacks / Dulces', TRUE, 'synced', '2026-01-01T00:00:00Z'),
  -- Otros Gastos
  ('30000000-0000-4000-8000-000000000014', '20000000-0000-4000-8000-000000000005', 'Servicios', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000015', '20000000-0000-4000-8000-000000000005', 'Universidad', FALSE, 'synced', '2026-01-01T00:00:00Z'),
  ('30000000-0000-4000-8000-000000000016', '20000000-0000-4000-8000-000000000005', 'Varios', FALSE, 'synced', '2026-01-01T00:00:00Z')
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 5. PERMISOS DE ESQUEMA Y TABLAS PARA CLIENTES SUPABASE
-- ============================================================================
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO anon, authenticated;

-- ============================================================================
-- 6. TRANSFERENCIAS / CAMBIOS ENTRE CUENTAS (no cuentan como gasto ni ingreso)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.transfers (
  id UUID PRIMARY KEY,
  from_account_id UUID NOT NULL REFERENCES public.accounts(id),
  to_account_id UUID NOT NULL REFERENCES public.accounts(id),
  amount DOUBLE PRECISION NOT NULL CHECK (amount > 0),
  note TEXT NULL,
  date TIMESTAMPTZ NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT transfers_different_accounts CHECK (from_account_id <> to_account_id)
);

CREATE INDEX IF NOT EXISTS idx_transfers_date ON public.transfers(date DESC);
CREATE INDEX IF NOT EXISTS idx_transfers_from_account ON public.transfers(from_account_id);
CREATE INDEX IF NOT EXISTS idx_transfers_to_account ON public.transfers(to_account_id);
CREATE INDEX IF NOT EXISTS idx_transfers_updated_at ON public.transfers(updated_at);

ALTER TABLE public.transfers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "allow_all_transfers" ON public.transfers;
CREATE POLICY "allow_all_transfers" ON public.transfers
  FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.transfers TO anon, authenticated;
