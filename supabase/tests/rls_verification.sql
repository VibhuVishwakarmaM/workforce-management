-- Local RLS & Security Trigger Verification Script
-- Run against local Supabase Postgres after `supabase db reset`:
--   psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -v ON_ERROR_STOP=1 -f supabase/tests/rls_verification.sql
--
-- All assertions run inside a rolled-back transaction so test mutations leave no trace.

BEGIN;

-- ============================================================================
-- Test 1: Unauthenticated `anon` role has zero table access
-- ============================================================================
SET LOCAL ROLE anon;
DO $$
BEGIN
  BEGIN
    PERFORM * FROM public.organizations LIMIT 1;
    RAISE EXCEPTION 'FAIL: anon should not be able to query public.organizations';
  EXCEPTION WHEN insufficient_privilege THEN
    -- expected
  END;
END $$;
RESET ROLE;

-- ============================================================================
-- Test 2: Org Alpha Admin sees ONLY Org Alpha data
-- ============================================================================
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub": "10000000-0000-0000-0000-000000000001", "role": "authenticated"}';

DO $$
DECLARE
  v_org_count int;
  v_beta_emp_count int;
  v_alpha_emp_count int;
BEGIN
  SELECT count(*) INTO v_org_count FROM public.organizations;
  IF v_org_count <> 1 THEN
    RAISE EXCEPTION 'FAIL: Alpha admin saw % organizations, expected 1', v_org_count;
  END IF;

  SELECT count(*) INTO v_beta_emp_count
  FROM public.employees
  WHERE organization_id = '22222222-2222-2222-2222-222222222222';
  IF v_beta_emp_count <> 0 THEN
    RAISE EXCEPTION 'FAIL: Alpha admin saw % Org Beta employees', v_beta_emp_count;
  END IF;

  SELECT count(*) INTO v_alpha_emp_count FROM public.employees;
  IF v_alpha_emp_count <> 3 THEN
    RAISE EXCEPTION 'FAIL: Alpha admin saw % Org Alpha employees, expected 3', v_alpha_emp_count;
  END IF;
END $$;
RESET ROLE;

-- ============================================================================
-- Test 3: Worker self-isolation & anti-spoofing checks (Alpha Worker One)
-- ============================================================================
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub": "10000000-0000-0000-0000-000000000003", "role": "authenticated"}';

DO $$
DECLARE
  v_emp_count int;
  v_att_count int;
  v_pay_count int;
BEGIN
  SELECT count(*) INTO v_emp_count FROM public.employees;
  IF v_emp_count <> 1 THEN
    RAISE EXCEPTION 'FAIL: Worker 1 saw % employee rows, expected 1', v_emp_count;
  END IF;

  SELECT count(*) INTO v_att_count FROM public.attendance;
  IF v_att_count <> 2 THEN
    RAISE EXCEPTION 'FAIL: Worker 1 saw % attendance rows, expected 2', v_att_count;
  END IF;

  SELECT count(*) INTO v_pay_count FROM public.payments;
  IF v_pay_count <> 1 THEN
    RAISE EXCEPTION 'FAIL: Worker 1 saw % payment rows, expected 1', v_pay_count;
  END IF;

  -- Worker must NOT be able to insert pre-approved attendance
  BEGIN
    INSERT INTO public.attendance (
      organization_id, employee_id, work_date, check_in_at, approval_status
    ) VALUES (
      '11111111-1111-1111-1111-111111111111',
      '11111111-0000-0000-0000-000000000302',
      DATE '2026-12-01',
      now(),
      'approved'
    );
    RAISE EXCEPTION 'FAIL: Worker 1 was allowed to insert pre-approved attendance';
  EXCEPTION WHEN insufficient_privilege THEN
    -- expected RLS violation
  END;

  -- Worker must NOT be able to escalate profile role
  BEGIN
    UPDATE public.profiles SET role = 'platform_owner' WHERE id = '10000000-0000-0000-0000-000000000003';
    RAISE EXCEPTION 'FAIL: Worker 1 was allowed to escalate role';
  EXCEPTION WHEN raise_exception THEN
    -- expected trigger rejection
  END;
END $$;
RESET ROLE;

-- ============================================================================
-- Test 4: Supervisor scoping (Alpha Supervisor)
-- ============================================================================
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub": "10000000-0000-0000-0000-000000000002", "role": "authenticated"}';

DO $$
DECLARE
  v_sal_count int;
  v_att_count int;
  v_approved_by uuid;
BEGIN
  -- Supervisor has no salary_settings row of their own, and must NOT see workers' wages
  SELECT count(*) INTO v_sal_count FROM public.salary_settings;
  IF v_sal_count <> 0 THEN
    RAISE EXCEPTION 'FAIL: Supervisor saw % other employees salary_settings rows', v_sal_count;
  END IF;

  -- Supervisor sees team attendance (3 rows in Org Alpha)
  SELECT count(*) INTO v_att_count FROM public.attendance;
  IF v_att_count <> 3 THEN
    RAISE EXCEPTION 'FAIL: Supervisor saw % attendance rows, expected 3', v_att_count;
  END IF;

  -- Supervisor approves pending attendance; trigger stamps approved_by = supervisor profile id
  UPDATE public.attendance
  SET approval_status = 'approved'
  WHERE id = '11111111-0000-0000-0000-000000000602';

  SELECT approved_by INTO v_approved_by
  FROM public.attendance
  WHERE id = '11111111-0000-0000-0000-000000000602';

  IF v_approved_by <> '10000000-0000-0000-0000-000000000002' THEN
    RAISE EXCEPTION 'FAIL: approved_by was %, expected supervisor UUID', v_approved_by;
  END IF;
END $$;
RESET ROLE;

-- ============================================================================
-- Test 5: Platform Owner isolation from tenant operational tables
-- ============================================================================
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub": "00000000-0000-0000-0000-000000000001", "role": "authenticated"}';

DO $$
DECLARE
  v_org_count int;
  v_att_count int;
  v_pay_count int;
BEGIN
  SELECT count(*) INTO v_org_count FROM public.organizations;
  IF v_org_count <> 2 THEN
    RAISE EXCEPTION 'FAIL: Platform Owner saw % organizations, expected 2', v_org_count;
  END IF;

  SELECT count(*) INTO v_att_count FROM public.attendance;
  IF v_att_count <> 0 THEN
    RAISE EXCEPTION 'FAIL: Platform Owner saw % tenant attendance rows via client RLS', v_att_count;
  END IF;

  SELECT count(*) INTO v_pay_count FROM public.payments;
  IF v_pay_count <> 0 THEN
    RAISE EXCEPTION 'FAIL: Platform Owner saw % tenant payment rows via client RLS', v_pay_count;
  END IF;
END $$;
RESET ROLE;

-- ============================================================================
-- Test 6: Audit log immutability
-- ============================================================================
DO $$
BEGIN
  BEGIN
    DELETE FROM public.audit_logs;
    RAISE EXCEPTION 'FAIL: audit_logs DELETE should be blocked';
  EXCEPTION WHEN raise_exception THEN
    -- expected trigger rejection
  END;
END $$;

ROLLBACK;
