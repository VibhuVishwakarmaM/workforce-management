-- Migration 000003: Attendance, salary settings, payments, and audit logs

-- 7. Attendance (check-in/out timestamps, GPS coordinates + accuracy, approval & correction tracking)
CREATE TABLE public.attendance (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  employee_id uuid NOT NULL,
  office_id uuid,
  project_id uuid,
  assignment_id uuid,
  work_date date NOT NULL,

  -- Check-in telemetry
  check_in_at timestamptz NOT NULL,
  check_in_latitude double precision CHECK (check_in_latitude IS NULL OR (check_in_latitude BETWEEN -90 AND 90)),
  check_in_longitude double precision CHECK (check_in_longitude IS NULL OR (check_in_longitude BETWEEN -180 AND 180)),
  check_in_accuracy_meters numeric(8, 2) CHECK (check_in_accuracy_meters IS NULL OR check_in_accuracy_meters >= 0),

  -- Check-out telemetry
  check_out_at timestamptz,
  check_out_latitude double precision CHECK (check_out_latitude IS NULL OR (check_out_latitude BETWEEN -90 AND 90)),
  check_out_longitude double precision CHECK (check_out_longitude IS NULL OR (check_out_longitude BETWEEN -180 AND 180)),
  check_out_accuracy_meters numeric(8, 2) CHECK (check_out_accuracy_meters IS NULL OR check_out_accuracy_meters >= 0),

  -- Payroll weighting (e.g., 1.00 = full day, 0.50 = half day, 0.00 = unpaid/rejected)
  day_fraction numeric(4, 2) NOT NULL DEFAULT 1.00 CHECK (day_fraction >= 0 AND day_fraction <= 2.00),

  -- Approval workflow (never trusted from worker client)
  approval_status public.attendance_approval_status NOT NULL DEFAULT 'pending',
  approved_by uuid,
  approved_at timestamptz,
  approval_note text,

  -- Post-submission / post-approval correction tracking
  is_corrected boolean NOT NULL DEFAULT false,
  corrected_by uuid,
  corrected_at timestamptz,
  correction_reason text,
  original_check_in_at timestamptz,
  original_check_out_at timestamptz,

  worker_notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT attendance_id_org_unique UNIQUE (id, organization_id),
  CONSTRAINT attendance_employee_fk FOREIGN KEY (employee_id, organization_id)
    REFERENCES public.employees(id, organization_id) ON DELETE CASCADE,
  CONSTRAINT attendance_office_fk FOREIGN KEY (office_id, organization_id)
    REFERENCES public.offices(id, organization_id) ON DELETE SET NULL (office_id),
  CONSTRAINT attendance_project_fk FOREIGN KEY (project_id, organization_id)
    REFERENCES public.projects(id, organization_id) ON DELETE SET NULL (project_id),
  CONSTRAINT attendance_assignment_fk FOREIGN KEY (assignment_id, organization_id)
    REFERENCES public.employee_assignments(id, organization_id) ON DELETE SET NULL (assignment_id),
  CONSTRAINT attendance_approved_by_fk FOREIGN KEY (approved_by, organization_id)
    REFERENCES public.profiles(id, organization_id) ON DELETE SET NULL (approved_by),
  CONSTRAINT attendance_corrected_by_fk FOREIGN KEY (corrected_by, organization_id)
    REFERENCES public.profiles(id, organization_id) ON DELETE SET NULL (corrected_by),

  CONSTRAINT attendance_checkout_after_checkin CHECK (
    check_out_at IS NULL OR check_out_at >= check_in_at
  ),
  CONSTRAINT attendance_checkin_coords_pair CHECK (
    (check_in_latitude IS NULL AND check_in_longitude IS NULL)
    OR
    (check_in_latitude IS NOT NULL AND check_in_longitude IS NOT NULL)
  ),
  CONSTRAINT attendance_checkout_coords_pair CHECK (
    (check_out_latitude IS NULL AND check_out_longitude IS NULL)
    OR
    (check_out_latitude IS NOT NULL AND check_out_longitude IS NOT NULL)
  ),
  CONSTRAINT attendance_correction_metadata_check CHECK (
    (is_corrected = false)
    OR
    (corrected_by IS NOT NULL AND corrected_at IS NOT NULL AND correction_reason IS NOT NULL AND char_length(trim(correction_reason)) > 0)
  )
);

-- An employee can have at most one open (un-checked-out) attendance session at a time
CREATE UNIQUE INDEX idx_attendance_one_open_session
  ON public.attendance (organization_id, employee_id)
  WHERE check_out_at IS NULL;

CREATE INDEX idx_attendance_org_date
  ON public.attendance (organization_id, work_date DESC);

CREATE INDEX idx_attendance_org_employee_date
  ON public.attendance (organization_id, employee_id, work_date DESC);

CREATE INDEX idx_attendance_org_approval_status
  ON public.attendance (organization_id, approval_status, work_date DESC);

CREATE INDEX idx_attendance_org_project_date
  ON public.attendance (organization_id, project_id, work_date DESC)
  WHERE project_id IS NOT NULL;

-- 8. Salary Settings (effective-dated individual daily wage history)
CREATE TABLE public.salary_settings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  employee_id uuid NOT NULL,
  daily_wage numeric(12, 2) NOT NULL CHECK (daily_wage >= 0),
  currency_code char(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
  effective_from date NOT NULL,
  effective_to date,
  notes text,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT salary_settings_id_org_unique UNIQUE (id, organization_id),
  CONSTRAINT salary_settings_employee_fk FOREIGN KEY (employee_id, organization_id)
    REFERENCES public.employees(id, organization_id) ON DELETE CASCADE,
  CONSTRAINT salary_settings_created_by_fk FOREIGN KEY (created_by, organization_id)
    REFERENCES public.profiles(id, organization_id) ON DELETE SET NULL (created_by),
  CONSTRAINT salary_settings_dates_check CHECK (
    effective_to IS NULL OR effective_to >= effective_from
  ),
  -- Prevent overlapping daily wage effective windows for the same employee
  CONSTRAINT salary_settings_no_overlap EXCLUDE USING gist (
    employee_id WITH =,
    daterange(effective_from, COALESCE(effective_to, 'infinity'::date), '[]') WITH &&
  )
);

CREATE INDEX idx_salary_settings_org_employee_dates
  ON public.salary_settings (organization_id, employee_id, effective_from DESC);

-- 9. Payments (ledger for salary payouts, advances, bonuses, deductions, and adjustments)
CREATE TABLE public.payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  employee_id uuid NOT NULL,
  payment_type public.payment_type NOT NULL,
  status public.payment_status NOT NULL DEFAULT 'completed',
  amount numeric(12, 2) NOT NULL,
  currency_code char(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
  payment_date date NOT NULL DEFAULT CURRENT_DATE,
  period_start date,
  period_end date,
  payment_method text,
  reference_number text,
  notes text,
  created_by uuid,
  voided_by uuid,
  voided_at timestamptz,
  void_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT payments_id_org_unique UNIQUE (id, organization_id),
  CONSTRAINT payments_employee_fk FOREIGN KEY (employee_id, organization_id)
    REFERENCES public.employees(id, organization_id) ON DELETE RESTRICT,
  CONSTRAINT payments_created_by_fk FOREIGN KEY (created_by, organization_id)
    REFERENCES public.profiles(id, organization_id) ON DELETE SET NULL (created_by),
  CONSTRAINT payments_voided_by_fk FOREIGN KEY (voided_by, organization_id)
    REFERENCES public.profiles(id, organization_id) ON DELETE SET NULL (voided_by),
  -- Salary, advance, bonus, and deduction are stored as strictly positive magnitudes;
  -- adjustment may be positive (credit) or negative (debit), but never zero.
  CONSTRAINT payments_amount_sign_check CHECK (
    (payment_type = 'adjustment' AND amount <> 0)
    OR
    (payment_type <> 'adjustment' AND amount > 0)
  ),
  CONSTRAINT payments_period_check CHECK (
    period_end IS NULL OR period_start IS NULL OR period_end >= period_start
  ),
  CONSTRAINT payments_void_metadata_check CHECK (
    status <> 'voided'
    OR
    (voided_at IS NOT NULL AND void_reason IS NOT NULL AND char_length(trim(void_reason)) > 0)
  )
);

CREATE INDEX idx_payments_org_employee_date
  ON public.payments (organization_id, employee_id, payment_date DESC);

CREATE INDEX idx_payments_org_type_status
  ON public.payments (organization_id, payment_type, status, payment_date DESC);

-- 10. Audit Logs (immutable append-only security and business event trail)
CREATE TABLE public.audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid REFERENCES public.organizations(id) ON DELETE SET NULL,
  actor_profile_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  actor_role public.user_role,
  action text NOT NULL CHECK (char_length(trim(action)) > 0),
  entity_type text NOT NULL CHECK (char_length(trim(entity_type)) > 0),
  entity_id uuid,
  old_values jsonb,
  new_values jsonb,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_audit_logs_org_created
  ON public.audit_logs (organization_id, created_at DESC);

CREATE INDEX idx_audit_logs_entity
  ON public.audit_logs (entity_type, entity_id, created_at DESC);

CREATE INDEX idx_audit_logs_actor
  ON public.audit_logs (actor_profile_id, created_at DESC)
  WHERE actor_profile_id IS NOT NULL;
