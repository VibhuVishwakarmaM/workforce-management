-- Development Seed Data (LOCAL DEVELOPMENT ONLY)
-- Contains synthetic placeholder organizations and users using RFC 2606 `.invalid` emails.
-- No plaintext passwords or secrets are stored in this file.

BEGIN;

-- ============================================================================
-- 1. Synthetic Auth Users (local dev; set credentials via Studio or Auth Admin API)
-- ============================================================================
INSERT INTO auth.users (
  instance_id,
  id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at,
  confirmation_token,
  email_change,
  email_change_token_new,
  recovery_token
) VALUES
  -- Platform Owner
  (
    '00000000-0000-0000-0000-000000000000',
    '00000000-0000-0000-0000-000000000001',
    'authenticated',
    'authenticated',
    'platform-owner@example.invalid',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Platform Owner"}'::jsonb,
    now(),
    now(),
    '', '', '', ''
  ),
  -- Org Alpha Users
  (
    '00000000-0000-0000-0000-000000000000',
    '10000000-0000-0000-0000-000000000001',
    'authenticated',
    'authenticated',
    'alpha-admin@example.invalid',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Alpha Admin"}'::jsonb,
    now(),
    now(),
    '', '', '', ''
  ),
  (
    '00000000-0000-0000-0000-000000000000',
    '10000000-0000-0000-0000-000000000002',
    'authenticated',
    'authenticated',
    'alpha-supervisor@example.invalid',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Alpha Supervisor"}'::jsonb,
    now(),
    now(),
    '', '', '', ''
  ),
  (
    '00000000-0000-0000-0000-000000000000',
    '10000000-0000-0000-0000-000000000003',
    'authenticated',
    'authenticated',
    'alpha-worker-1@example.invalid',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Alpha Worker One"}'::jsonb,
    now(),
    now(),
    '', '', '', ''
  ),
  (
    '00000000-0000-0000-0000-000000000000',
    '10000000-0000-0000-0000-000000000004',
    'authenticated',
    'authenticated',
    'alpha-worker-2@example.invalid',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Alpha Worker Two"}'::jsonb,
    now(),
    now(),
    '', '', '', ''
  ),
  -- Org Beta Users
  (
    '00000000-0000-0000-0000-000000000000',
    '20000000-0000-0000-0000-000000000001',
    'authenticated',
    'authenticated',
    'beta-admin@example.invalid',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Beta Admin"}'::jsonb,
    now(),
    now(),
    '', '', '', ''
  ),
  (
    '00000000-0000-0000-0000-000000000000',
    '20000000-0000-0000-0000-000000000002',
    'authenticated',
    'authenticated',
    'beta-worker-1@example.invalid',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"Beta Worker One"}'::jsonb,
    now(),
    now(),
    '', '', '', ''
  )
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 2. Organizations
-- ============================================================================
INSERT INTO public.organizations (id, name, slug, status, timezone, currency_code)
VALUES
  ('11111111-1111-1111-1111-111111111111', 'Example Org Alpha', 'example-org-alpha', 'active', 'UTC', 'USD'),
  ('22222222-2222-2222-2222-222222222222', 'Example Org Beta',  'example-org-beta',  'active', 'UTC', 'USD')
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 3. Profiles
-- ============================================================================
INSERT INTO public.profiles (id, organization_id, role, full_name, is_active)
VALUES
  ('00000000-0000-0000-0000-000000000001', NULL, 'platform_owner', 'Platform Owner', true),
  ('10000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'org_admin',  'Alpha Admin',      true),
  ('10000000-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'supervisor', 'Alpha Supervisor', true),
  ('10000000-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'worker',     'Alpha Worker One', true),
  ('10000000-0000-0000-0000-000000000004', '11111111-1111-1111-1111-111111111111', 'worker',     'Alpha Worker Two', true),
  ('20000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'org_admin',  'Beta Admin',       true),
  ('20000000-0000-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', 'worker',     'Beta Worker One',  true)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 4. Offices (synthetic coordinates at Null Island / generic placeholders)
-- ============================================================================
INSERT INTO public.offices (id, organization_id, name, code, city, country_code, latitude, longitude, geofence_radius_meters)
VALUES
  ('11111111-0000-0000-0000-000000000101', '11111111-1111-1111-1111-111111111111', 'Alpha Main Office', 'ALPHA-HQ', 'Sample City', 'US', 0.0, 0.0, 200),
  ('22222222-0000-0000-0000-000000000101', '22222222-2222-2222-2222-222222222222', 'Beta Main Office',  'BETA-HQ',  'Sample City', 'US', 0.0, 0.0, 200)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 5. Projects
-- ============================================================================
INSERT INTO public.projects (id, organization_id, office_id, name, code, status, start_date)
VALUES
  ('11111111-0000-0000-0000-000000000201', '11111111-1111-1111-1111-111111111111', '11111111-0000-0000-0000-000000000101', 'Demo Project Alpha-1', 'PRJ-A1', 'active', DATE '2026-11-01'),
  ('22222222-0000-0000-0000-000000000201', '22222222-2222-2222-2222-222222222222', '22222222-0000-0000-0000-000000000101', 'Demo Project Beta-1',  'PRJ-B1', 'active', DATE '2026-11-01')
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 6. Employees
-- ============================================================================
INSERT INTO public.employees (
  id, organization_id, profile_id, employee_code, full_name, job_title,
  employment_status, default_office_id, supervisor_id, hire_date
) VALUES
  -- Alpha Supervisor (inserted before workers so supervisor_id FK resolves)
  (
    '11111111-0000-0000-0000-000000000301',
    '11111111-1111-1111-1111-111111111111',
    '10000000-0000-0000-0000-000000000002',
    'EMP-A001',
    'Alpha Supervisor',
    'Site Supervisor',
    'active',
    '11111111-0000-0000-0000-000000000101',
    NULL,
    DATE '2026-10-01'
  ),
  -- Alpha Worker 1 (reports to Alpha Supervisor)
  (
    '11111111-0000-0000-0000-000000000302',
    '11111111-1111-1111-1111-111111111111',
    '10000000-0000-0000-0000-000000000003',
    'EMP-A002',
    'Alpha Worker One',
    'Field Technician',
    'active',
    '11111111-0000-0000-0000-000000000101',
    '11111111-0000-0000-0000-000000000301',
    DATE '2026-10-15'
  ),
  -- Alpha Worker 2 (reports to Alpha Supervisor)
  (
    '11111111-0000-0000-0000-000000000303',
    '11111111-1111-1111-1111-111111111111',
    '10000000-0000-0000-0000-000000000004',
    'EMP-A003',
    'Alpha Worker Two',
    'Field Technician',
    'active',
    '11111111-0000-0000-0000-000000000101',
    '11111111-0000-0000-0000-000000000301',
    DATE '2026-10-20'
  ),
  -- Beta Worker 1
  (
    '22222222-0000-0000-0000-000000000301',
    '22222222-2222-2222-2222-222222222222',
    '20000000-0000-0000-0000-000000000002',
    'EMP-B001',
    'Beta Worker One',
    'Operator',
    'active',
    '22222222-0000-0000-0000-000000000101',
    NULL,
    DATE '2026-10-10'
  )
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 7. Employee Assignments
-- ============================================================================
INSERT INTO public.employee_assignments (
  id, organization_id, employee_id, project_id, office_id, assignment_role, starts_on, is_active
) VALUES
  (
    '11111111-0000-0000-0000-000000000401',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000301',
    '11111111-0000-0000-0000-000000000201',
    '11111111-0000-0000-0000-000000000101',
    'supervisor',
    DATE '2026-11-01',
    true
  ),
  (
    '11111111-0000-0000-0000-000000000402',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000302',
    '11111111-0000-0000-0000-000000000201',
    '11111111-0000-0000-0000-000000000101',
    'worker',
    DATE '2026-11-01',
    true
  ),
  (
    '11111111-0000-0000-0000-000000000403',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000303',
    '11111111-0000-0000-0000-000000000201',
    '11111111-0000-0000-0000-000000000101',
    'worker',
    DATE '2026-11-01',
    true
  ),
  (
    '22222222-0000-0000-0000-000000000401',
    '22222222-2222-2222-2222-222222222222',
    '22222222-0000-0000-0000-000000000301',
    '22222222-0000-0000-0000-000000000201',
    '22222222-0000-0000-0000-000000000101',
    'worker',
    DATE '2026-11-01',
    true
  )
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 8. Salary Settings (effective-dated daily wage history)
-- ============================================================================
INSERT INTO public.salary_settings (
  id, organization_id, employee_id, daily_wage, currency_code, effective_from, effective_to, notes, created_by
) VALUES
  (
    '11111111-0000-0000-0000-000000000501',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000302',
    100.00,
    'USD',
    DATE '2026-10-15',
    DATE '2026-11-14',
    'Initial probation daily rate',
    '10000000-0000-0000-0000-000000000001'
  ),
  (
    '11111111-0000-0000-0000-000000000502',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000302',
    120.00,
    'USD',
    DATE '2026-11-15',
    NULL,
    'Standard daily rate',
    '10000000-0000-0000-0000-000000000001'
  ),
  (
    '11111111-0000-0000-0000-000000000503',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000303',
    110.00,
    'USD',
    DATE '2026-10-20',
    NULL,
    'Standard daily rate',
    '10000000-0000-0000-0000-000000000001'
  ),
  (
    '22222222-0000-0000-0000-000000000501',
    '22222222-2222-2222-2222-222222222222',
    '22222222-0000-0000-0000-000000000301',
    130.00,
    'USD',
    DATE '2026-10-10',
    NULL,
    'Standard daily rate',
    '20000000-0000-0000-0000-000000000001'
  )
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 9. Attendance
-- ============================================================================
INSERT INTO public.attendance (
  id, organization_id, employee_id, office_id, project_id, assignment_id,
  work_date, check_in_at, check_in_latitude, check_in_longitude, check_in_accuracy_meters,
  check_out_at, check_out_latitude, check_out_longitude, check_out_accuracy_meters,
  day_fraction, approval_status, approved_by, approved_at
) VALUES
  -- Alpha Worker 1: approved shift
  (
    '11111111-0000-0000-0000-000000000601',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000302',
    '11111111-0000-0000-0000-000000000101',
    '11111111-0000-0000-0000-000000000201',
    '11111111-0000-0000-0000-000000000402',
    DATE '2026-11-28',
    TIMESTAMPTZ '2026-11-28 08:00:00+00', 0.0, 0.0, 10.50,
    TIMESTAMPTZ '2026-11-28 17:00:00+00', 0.0, 0.0, 12.00,
    1.00, 'approved', '10000000-0000-0000-0000-000000000002', TIMESTAMPTZ '2026-11-28 18:00:00+00'
  ),
  -- Alpha Worker 1: pending approval shift
  (
    '11111111-0000-0000-0000-000000000602',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000302',
    '11111111-0000-0000-0000-000000000101',
    '11111111-0000-0000-0000-000000000201',
    '11111111-0000-0000-0000-000000000402',
    DATE '2026-11-29',
    TIMESTAMPTZ '2026-11-29 08:05:00+00', 0.0, 0.0, 8.20,
    TIMESTAMPTZ '2026-11-29 17:10:00+00', 0.0, 0.0, 9.00,
    1.00, 'pending', NULL, NULL
  ),
  -- Alpha Worker 2: open check-in (no check-out yet)
  (
    '11111111-0000-0000-0000-000000000603',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000303',
    '11111111-0000-0000-0000-000000000101',
    '11111111-0000-0000-0000-000000000201',
    '11111111-0000-0000-0000-000000000403',
    DATE '2026-12-01',
    TIMESTAMPTZ '2026-12-01 08:00:00+00', 0.0, 0.0, 11.00,
    NULL, NULL, NULL, NULL,
    1.00, 'pending', NULL, NULL
  ),
  -- Beta Worker 1: approved shift
  (
    '22222222-0000-0000-0000-000000000601',
    '22222222-2222-2222-2222-222222222222',
    '22222222-0000-0000-0000-000000000301',
    '22222222-0000-0000-0000-000000000101',
    '22222222-0000-0000-0000-000000000201',
    '22222222-0000-0000-0000-000000000401',
    DATE '2026-11-28',
    TIMESTAMPTZ '2026-11-28 08:00:00+00', 0.0, 0.0, 15.00,
    TIMESTAMPTZ '2026-11-28 16:30:00+00', 0.0, 0.0, 14.00,
    1.00, 'approved', '20000000-0000-0000-0000-000000000001', TIMESTAMPTZ '2026-11-28 17:00:00+00'
  )
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 10. Payments
-- ============================================================================
INSERT INTO public.payments (
  id, organization_id, employee_id, payment_type, status, amount, currency_code,
  payment_date, period_start, period_end, payment_method, notes, created_by
) VALUES
  (
    '11111111-0000-0000-0000-000000000701',
    '11111111-1111-1111-1111-111111111111',
    '11111111-0000-0000-0000-000000000302',
    'advance',
    'completed',
    50.00,
    'USD',
    DATE '2026-11-25',
    NULL,
    NULL,
    'bank_transfer',
    'Mid-month cash advance',
    '10000000-0000-0000-0000-000000000001'
  ),
  (
    '22222222-0000-0000-0000-000000000701',
    '22222222-2222-2222-2222-222222222222',
    '22222222-0000-0000-0000-000000000301',
    'salary',
    'completed',
    130.00,
    'USD',
    DATE '2026-11-30',
    DATE '2026-11-28',
    DATE '2026-11-28',
    'bank_transfer',
    'Single-day settlement',
    '20000000-0000-0000-0000-000000000001'
  )
ON CONFLICT (id) DO NOTHING;

COMMIT;
