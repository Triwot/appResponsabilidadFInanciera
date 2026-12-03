-- ============================================================================
-- appResponsabilidadFinanciera - Supabase PostgreSQL Multiusuario Schema
-- Ejecutar en el SQL Editor de Supabase.
-- Incluye: user_id en las 7 tablas, RLS (auth.uid() = user_id), índices y
-- trigger handle_new_user() para crear cuentas y categorías por usuario.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. TABLAS PRINCIPALES (con user_id multiusuario)
-- ============================================================================

-- Billeteras / Cuentas
CREATE TABLE IF NOT EXISTS public.accounts (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  initial_balance DOUBLE PRECISION NOT NULL DEFAULT 0,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Categorías principales
CREATE TABLE IF NOT EXISTS public.categories (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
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
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  category_id UUID NOT NULL REFERENCES public.categories(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  is_ant_expense BOOLEAN NOT NULL DEFAULT FALSE,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Transacciones (Ingresos y Gastos)
CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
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
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  person_name TEXT NOT NULL,
  total_amount DOUBLE PRECISION NOT NULL CHECK (total_amount >= 0),
  paid_amount DOUBLE PRECISION NOT NULL DEFAULT 0 CHECK (paid_amount >= 0),
  reason TEXT NULL,
  loan_date TIMESTAMPTZ NOT NULL,
  due_date TIMESTAMPTZ NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'partial', 'paid')),
  account_id UUID NOT NULL REFERENCES public.accounts(id),
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Abonos parciales o totales a préstamos
CREATE TABLE IF NOT EXISTS public.loan_payments (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  loan_id UUID NOT NULL REFERENCES public.loans(id) ON DELETE CASCADE,
  amount DOUBLE PRECISION NOT NULL CHECK (amount > 0),
  payment_date TIMESTAMPTZ NOT NULL,
  account_id UUID NOT NULL REFERENCES public.accounts(id),
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Transferencias / cambios entre cuentas propias
CREATE TABLE IF NOT EXISTS public.transfers (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  from_account_id UUID NOT NULL REFERENCES public.accounts(id),
  to_account_id UUID NOT NULL REFERENCES public.accounts(id),
  amount DOUBLE PRECISION NOT NULL CHECK (amount > 0),
  note TEXT NULL,
  date TIMESTAMPTZ NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'synced' CHECK (sync_status IN ('pending', 'synced', 'deleted')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT transfers_different_accounts CHECK (from_account_id <> to_account_id)
);

-- ============================================================================
-- 2. ÍNDICES PARA SINCRONIZACIÓN INCREMENTAL Y CONSULTAS POR USUARIO
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_accounts_user_updated ON public.accounts(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_categories_user_updated ON public.categories(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_subcategories_user_updated ON public.subcategories(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_subcategories_category_id ON public.subcategories(category_id);
CREATE INDEX IF NOT EXISTS idx_transactions_user_date ON public.transactions(user_id, date DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_user_updated ON public.transactions(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_transactions_category_id ON public.transactions(category_id);
CREATE INDEX IF NOT EXISTS idx_transactions_account_id ON public.transactions(account_id);
CREATE INDEX IF NOT EXISTS idx_loans_user_status ON public.loans(user_id, status);
CREATE INDEX IF NOT EXISTS idx_loans_user_updated ON public.loans(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_loan_payments_user_updated ON public.loan_payments(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_loan_payments_loan_id ON public.loan_payments(loan_id);
CREATE INDEX IF NOT EXISTS idx_transfers_user_date ON public.transfers(user_id, date DESC);
CREATE INDEX IF NOT EXISTS idx_transfers_user_updated ON public.transfers(user_id, updated_at);

-- ============================================================================
-- 3. ROW LEVEL SECURITY (RLS) POR USUARIO (auth.uid() = user_id)
-- ============================================================================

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
    'loan_payments',
    'transfers'
  ]
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', tbl);
    EXECUTE format('DROP POLICY IF EXISTS "allow_all_%s" ON public.%I', tbl, tbl);
    EXECUTE format('DROP POLICY IF EXISTS "user_isolation_%s" ON public.%I', tbl, tbl);
    EXECUTE format(
      'CREATE POLICY "user_isolation_%s" ON public.%I FOR ALL TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id)',
      tbl,
      tbl
    );
  END LOOP;
END $$;

GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;

-- ============================================================================
-- 4. TRIGGER handle_new_user() PARA SEMBRAR DATOS INICIALES POR USUARIO
-- ============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now TIMESTAMPTZ := NOW();
  v_cat_transporte UUID := gen_random_uuid();
  v_cat_comida UUID := gen_random_uuid();
  v_cat_entretenimiento UUID := gen_random_uuid();
  v_cat_hormiga UUID := gen_random_uuid();
  v_cat_otros UUID := gen_random_uuid();
BEGIN
  -- Cuentas iniciales
  INSERT INTO public.accounts (id, user_id, name, initial_balance, sync_status, updated_at)
  VALUES
    (gen_random_uuid(), NEW.id, 'Efectivo', 0, 'synced', v_now),
    (gen_random_uuid(), NEW.id, 'Banco / QR', 0, 'synced', v_now);

  -- Categorías de gasto
  INSERT INTO public.categories (id, user_id, name, type, icon_name, color_hex, is_ant_expense, sync_status, updated_at)
  VALUES
    (v_cat_transporte, NEW.id, 'Transporte', 'expense', 'directions_bus', '#2563EB', FALSE, 'synced', v_now),
    (v_cat_comida, NEW.id, 'Comida', 'expense', 'restaurant', '#EA580C', FALSE, 'synced', v_now),
    (v_cat_entretenimiento, NEW.id, 'Entretenimiento', 'expense', 'celebration', '#9333EA', FALSE, 'synced', v_now),
    (v_cat_hormiga, NEW.id, 'Gastos Hormiga', 'expense', 'bug_report', '#E11D48', TRUE, 'synced', v_now),
    (v_cat_otros, NEW.id, 'Otros Gastos', 'expense', 'receipt_long', '#64748B', FALSE, 'synced', v_now);

  -- Categorías de ingreso
  INSERT INTO public.categories (id, user_id, name, type, icon_name, color_hex, is_ant_expense, sync_status, updated_at)
  VALUES
    (gen_random_uuid(), NEW.id, 'Sueldo', 'income', 'payments', '#16A34A', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, 'Beca UMSA', 'income', 'school', '#0D9488', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, 'Proyectos Web / Ventas', 'income', 'laptop_mac', '#0284C7', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, 'Otros Ingresos', 'income', 'savings', '#65A30D', FALSE, 'synced', v_now);

  -- Subcategorías iniciales
  INSERT INTO public.subcategories (id, user_id, category_id, name, is_ant_expense, sync_status, updated_at)
  VALUES
    (gen_random_uuid(), NEW.id, v_cat_transporte, 'Minibús', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_transporte, 'Teleférico', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_transporte, 'Taxi', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_transporte, 'Trufi / Moto', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_comida, 'Almuerzo', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_comida, 'Desayuno / Cena', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_comida, 'Compra de producto', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_entretenimiento, 'Cenas con alguien', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_entretenimiento, 'Fiestas / Salidas', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_entretenimiento, 'Cine / Otros', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_hormiga, 'Coca-Cola / Sodas', TRUE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_hormiga, 'Megas / Saldo', TRUE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_hormiga, 'Snacks / Dulces', TRUE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_otros, 'Servicios', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_otros, 'Universidad', FALSE, 'synced', v_now),
    (gen_random_uuid(), NEW.id, v_cat_otros, 'Varios', FALSE, 'synced', v_now);

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();
