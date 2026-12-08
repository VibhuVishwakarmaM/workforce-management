-- Migration 000004: Private RLS helper functions, security protection triggers, and audit triggers

-- ============================================================================
-- 1. Private RLS Helper Functions (not exposed over PostgREST `public` schema)
-- ============================================================================

CREATE OR REPLACE FUNCTION private.current_user_org_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.organization_id
  FROM public.profiles p
  WHERE p.id = auth.uid()
    AND p.is_active = true
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION private.current_user_role()
RETURNS public.user_role
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.role
  FROM public.profiles p
  WHERE p.id = auth.uid()
    AND p.is_active = true
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION private.is_platform_owner()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.role = 'platform_owner'
      AND p.organization_id IS NULL
      AND p.is_active = true
  );
$$;

CREATE OR REPLACE FUNCTION private.is_org_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT private.current_user_role() = 'org_admin'::public.user_role;
$$;

CREATE OR REPLACE FUNCTION private.is_supervisor()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT private.current_user_role() = 'supervisor'::public.user_role;
$$;

CREATE OR REPLACE FUNCTION private.current_employee_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT e.id
  FROM public.employees e
  JOIN public.profiles p
    ON p.id = e.profile_id
   AND p.organization_id = e.organization_id
  WHERE e.profile_id = auth.uid()
    AND p.is_active = true
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION private.can_supervisor_access_employee(target_employee_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    private.current_user_role() = 'supervisor'::public.user_role
    AND EXISTS (
      SELECT 1
      FROM public.employees me
      WHERE me.id = private.current_employee_id()
        AND me.organization_id = private.current_user_org_id()
        AND (
          target_employee_id = me.id
          OR EXISTS (
            SELECT 1
            FROM public.employees target_emp
            WHERE target_emp.id = target_employee_id
              AND target_emp.organization_id = me.organization_id
              AND target_emp.supervisor_id = me.id
          )
          OR EXISTS (
            SELECT 1
            FROM public.employee_assignments sup_a
            JOIN public.employee_assignments wrk_a
              ON wrk_a.organization_id = sup_a.organization_id
             AND wrk_a.project_id = sup_a.project_id
            WHERE sup_a.organization_id = me.organization_id
              AND sup_a.employee_id = me.id
              AND sup_a.assignment_role = 'supervisor'::public.assignment_role
              AND sup_a.is_active = true
              AND (sup_a.ends_on IS NULL OR sup_a.ends_on >= CURRENT_DATE)
              AND wrk_a.employee_id = target_employee_id
              AND wrk_a.is_active = true
              AND (wrk_a.ends_on IS NULL OR wrk_a.ends_on >= CURRENT_DATE)
          )
        )
    );
$$;

CREATE OR REPLACE FUNCTION private.can_supervisor_access_attendance(
  target_employee_id uuid,
  target_project_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    private.can_supervisor_access_employee(target_employee_id)
    OR (
      target_project_id IS NOT NULL
      AND private.current_user_role() = 'supervisor'::public.user_role
      AND EXISTS (
        SELECT 1
        FROM public.employee_assignments sup_a
        WHERE sup_a.organization_id = private.current_user_org_id()
          AND sup_a.employee_id = private.current_employee_id()
          AND sup_a.project_id = target_project_id
          AND sup_a.assignment_role = 'supervisor'::public.assignment_role
          AND sup_a.is_active = true
          AND (sup_a.ends_on IS NULL OR sup_a.ends_on >= CURRENT_DATE)
      )
    );
$$;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA private FROM PUBLIC;
GRANT EXECUTE ON FUNCTION private.current_user_org_id() TO authenticated;
GRANT EXECUTE ON FUNCTION private.current_user_role() TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_platform_owner() TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_org_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_supervisor() TO authenticated;
GRANT EXECUTE ON FUNCTION private.current_employee_id() TO authenticated;
GRANT EXECUTE ON FUNCTION private.can_supervisor_access_employee(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.can_supervisor_access_attendance(uuid, uuid) TO authenticated;

-- ============================================================================
-- 2. updated_at Triggers
-- ============================================================================

CREATE TRIGGER trg_organizations_updated_at
  BEFORE UPDATE ON public.organizations
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_offices_updated_at
  BEFORE UPDATE ON public.offices
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_projects_updated_at
  BEFORE UPDATE ON public.projects
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_employees_updated_at
  BEFORE UPDATE ON public.employees
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_employee_assignments_updated_at
  BEFORE UPDATE ON public.employee_assignments
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_attendance_updated_at
  BEFORE UPDATE ON public.attendance
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_salary_settings_updated_at
  BEFORE UPDATE ON public.salary_settings
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER trg_payments_updated_at
  BEFORE UPDATE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

-- ============================================================================
-- 3. Security Field-Protection Triggers
-- ============================================================================

-- Prevent privilege escalation or tenant hopping via `profiles` updates from client roles.
CREATE OR REPLACE FUNCTION private.protect_organization_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    IF NEW.status IS DISTINCT FROM OLD.status AND NOT private.is_platform_owner() THEN
      RAISE EXCEPTION 'Only platform_owner may change organization status';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_organizations_protect_fields
  BEFORE UPDATE ON public.organizations
  FOR EACH ROW EXECUTE FUNCTION private.protect_organization_fields();

-- Prevent privilege escalation or tenant hopping via `profiles` updates from client roles.
CREATE OR REPLACE FUNCTION private.protect_profile_security_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    IF NEW.organization_id IS DISTINCT FROM OLD.organization_id THEN
      RAISE EXCEPTION 'organization_id cannot be modified directly';
    END IF;

    IF (NEW.role = 'platform_owner'::public.user_role OR OLD.role = 'platform_owner'::public.user_role)
       AND NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'platform_owner role cannot be assigned or revoked via client API';
    END IF;

    IF NOT (private.is_org_admin() AND OLD.organization_id = private.current_user_org_id()) THEN
      IF NEW.role IS DISTINCT FROM OLD.role OR NEW.is_active IS DISTINCT FROM OLD.is_active THEN
        RAISE EXCEPTION 'Only an organization admin can modify user role or active status';
      END IF;
    END IF;

    IF NEW.id = auth.uid() AND NEW.is_active = false THEN
      RAISE EXCEPTION 'Users cannot deactivate their own active profile';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profiles_protect_security_fields
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION private.protect_profile_security_fields();

-- Prevent workers from forging attendance approval, timestamps, or corrections,
-- and enforce server-side approver/correction metadata for supervisors/admins.
CREATE OR REPLACE FUNCTION private.protect_attendance_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_role public.user_role;
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    IF NEW.organization_id IS DISTINCT FROM OLD.organization_id
       OR NEW.employee_id IS DISTINCT FROM OLD.employee_id THEN
      RAISE EXCEPTION 'organization_id and employee_id cannot be changed on attendance records';
    END IF;

    v_role := private.current_user_role();

    IF v_role = 'worker'::public.user_role THEN
      IF OLD.check_out_at IS NOT NULL OR OLD.approval_status <> 'pending'::public.attendance_approval_status THEN
        RAISE EXCEPTION 'Workers cannot modify completed or reviewed attendance records';
      END IF;

      IF NEW.work_date IS DISTINCT FROM OLD.work_date
         OR NEW.office_id IS DISTINCT FROM OLD.office_id
         OR NEW.project_id IS DISTINCT FROM OLD.project_id
         OR NEW.assignment_id IS DISTINCT FROM OLD.assignment_id
         OR NEW.check_in_at IS DISTINCT FROM OLD.check_in_at
         OR NEW.check_in_latitude IS DISTINCT FROM OLD.check_in_latitude
         OR NEW.check_in_longitude IS DISTINCT FROM OLD.check_in_longitude
         OR NEW.check_in_accuracy_meters IS DISTINCT FROM OLD.check_in_accuracy_meters
         OR NEW.day_fraction IS DISTINCT FROM OLD.day_fraction
         OR NEW.approval_status IS DISTINCT FROM OLD.approval_status
         OR NEW.approved_by IS DISTINCT FROM OLD.approved_by
         OR NEW.approved_at IS DISTINCT FROM OLD.approved_at
         OR NEW.approval_note IS DISTINCT FROM OLD.approval_note
         OR NEW.is_corrected IS DISTINCT FROM OLD.is_corrected
         OR NEW.corrected_by IS DISTINCT FROM OLD.corrected_by
         OR NEW.corrected_at IS DISTINCT FROM OLD.corrected_at
         OR NEW.correction_reason IS DISTINCT FROM OLD.correction_reason
         OR NEW.original_check_in_at IS DISTINCT FROM OLD.original_check_in_at
         OR NEW.original_check_out_at IS DISTINCT FROM OLD.original_check_out_at THEN
        RAISE EXCEPTION 'Workers may only submit check-out telemetry and notes on an open attendance record';
      END IF;
    ELSE
      -- Stamp server-authoritative approver identity when approval_status changes
      IF NEW.approval_status IS DISTINCT FROM OLD.approval_status THEN
        IF NEW.approval_status IN ('approved'::public.attendance_approval_status, 'rejected'::public.attendance_approval_status) THEN
          NEW.approved_by := auth.uid();
          NEW.approved_at := pg_catalog.now();
        ELSE
          NEW.approved_by := NULL;
          NEW.approved_at := NULL;
        END IF;
      END IF;

      -- Track corrections when an already-approved record has core time/fraction altered
      IF OLD.approval_status = 'approved'::public.attendance_approval_status
         AND (
           NEW.work_date IS DISTINCT FROM OLD.work_date
           OR NEW.check_in_at IS DISTINCT FROM OLD.check_in_at
           OR NEW.check_out_at IS DISTINCT FROM OLD.check_out_at
           OR NEW.day_fraction IS DISTINCT FROM OLD.day_fraction
         ) THEN
        NEW.is_corrected := true;
        NEW.corrected_by := auth.uid();
        NEW.corrected_at := pg_catalog.now();
        NEW.original_check_in_at := COALESCE(OLD.original_check_in_at, OLD.check_in_at);
        NEW.original_check_out_at := COALESCE(OLD.original_check_out_at, OLD.check_out_at);
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_attendance_protect_fields
  BEFORE UPDATE ON public.attendance
  FOR EACH ROW EXECUTE FUNCTION private.protect_attendance_fields();

-- ============================================================================
-- 4. Immutable Audit Log Enforcement & Automatic Triggers
-- ============================================================================

CREATE OR REPLACE FUNCTION private.prevent_audit_log_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION 'audit_logs records are immutable and cannot be updated or deleted';
END;
$$;

CREATE TRIGGER trg_audit_logs_immutable
  BEFORE UPDATE OR DELETE ON public.audit_logs
  FOR EACH ROW EXECUTE FUNCTION private.prevent_audit_log_mutation();

CREATE OR REPLACE FUNCTION private.write_audit_log()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_org_id uuid;
  v_entity_id uuid;
  v_actor_id uuid;
  v_actor_role public.user_role;
  v_old jsonb;
  v_new jsonb;
BEGIN
  v_actor_id := auth.uid();

  IF v_actor_id IS NOT NULL THEN
    SELECT p.role INTO v_actor_role
    FROM public.profiles p
    WHERE p.id = v_actor_id;
  END IF;

  IF TG_OP = 'INSERT' THEN
    v_new := to_jsonb(NEW);
    v_entity_id := NEW.id;
    v_org_id := CASE WHEN TG_TABLE_NAME = 'organizations' THEN NEW.id ELSE (v_new ->> 'organization_id')::uuid END;
  ELSIF TG_OP = 'UPDATE' THEN
    v_old := to_jsonb(OLD);
    v_new := to_jsonb(NEW);
    v_entity_id := NEW.id;
    v_org_id := CASE WHEN TG_TABLE_NAME = 'organizations' THEN NEW.id ELSE (v_new ->> 'organization_id')::uuid END;
  ELSIF TG_OP = 'DELETE' THEN
    v_old := to_jsonb(OLD);
    v_entity_id := OLD.id;
    v_org_id := CASE WHEN TG_TABLE_NAME = 'organizations' THEN OLD.id ELSE (v_old ->> 'organization_id')::uuid END;
  END IF;

  INSERT INTO public.audit_logs (
    organization_id,
    actor_profile_id,
    actor_role,
    action,
    entity_type,
    entity_id,
    old_values,
    new_values
  ) VALUES (
    v_org_id,
    v_actor_id,
    v_actor_role,
    TG_OP,
    TG_TABLE_NAME,
    v_entity_id,
    v_old,
    v_new
  );

  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER trg_audit_organizations
  AFTER INSERT OR UPDATE ON public.organizations
  FOR EACH ROW EXECUTE FUNCTION private.write_audit_log();

CREATE TRIGGER trg_audit_profiles_insert
  AFTER INSERT ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION private.write_audit_log();

CREATE TRIGGER trg_audit_profiles_update
  AFTER UPDATE OF role, organization_id, is_active ON public.profiles
  FOR EACH ROW
  WHEN (
    OLD.role IS DISTINCT FROM NEW.role
    OR OLD.organization_id IS DISTINCT FROM NEW.organization_id
    OR OLD.is_active IS DISTINCT FROM NEW.is_active
  )
  EXECUTE FUNCTION private.write_audit_log();

CREATE TRIGGER trg_audit_attendance_changes
  AFTER UPDATE OF approval_status, is_corrected, day_fraction, check_in_at, check_out_at ON public.attendance
  FOR EACH ROW
  WHEN (
    OLD.approval_status IS DISTINCT FROM NEW.approval_status
    OR OLD.is_corrected IS DISTINCT FROM NEW.is_corrected
    OR OLD.day_fraction IS DISTINCT FROM NEW.day_fraction
    OR OLD.check_in_at IS DISTINCT FROM NEW.check_in_at
    OR OLD.check_out_at IS DISTINCT FROM NEW.check_out_at
  )
  EXECUTE FUNCTION private.write_audit_log();

CREATE TRIGGER trg_audit_salary_settings
  AFTER INSERT OR UPDATE OR DELETE ON public.salary_settings
  FOR EACH ROW EXECUTE FUNCTION private.write_audit_log();

CREATE TRIGGER trg_audit_payments
  AFTER INSERT OR UPDATE OR DELETE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION private.write_audit_log();
