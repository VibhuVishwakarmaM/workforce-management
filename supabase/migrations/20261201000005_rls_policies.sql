-- Migration 000005: Table grants, Row Level Security activation, and multi-tenant RBAC policies

-- ============================================================================
-- 1. Least-Privilege Schema & Table Grants
-- ============================================================================

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM anon;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM authenticated;

GRANT SELECT, INSERT, UPDATE ON public.organizations TO authenticated;
GRANT SELECT, UPDATE ON public.profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.offices TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.projects TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.employees TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.employee_assignments TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.attendance TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.salary_settings TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.payments TO authenticated;
GRANT SELECT ON public.audit_logs TO authenticated;

-- ============================================================================
-- 2. Enable Row Level Security on All Tables
-- ============================================================================

ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.offices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.employees ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.employee_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.salary_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- 3. RLS Policies: organizations
-- ============================================================================

CREATE POLICY organizations_select_platform_owner
  ON public.organizations
  FOR SELECT
  TO authenticated
  USING (private.is_platform_owner());

CREATE POLICY organizations_select_own_org
  ON public.organizations
  FOR SELECT
  TO authenticated
  USING (id = private.current_user_org_id());

CREATE POLICY organizations_insert_platform_owner
  ON public.organizations
  FOR INSERT
  TO authenticated
  WITH CHECK (private.is_platform_owner());

CREATE POLICY organizations_update_platform_owner
  ON public.organizations
  FOR UPDATE
  TO authenticated
  USING (private.is_platform_owner())
  WITH CHECK (private.is_platform_owner());

CREATE POLICY organizations_update_own_org_admin
  ON public.organizations
  FOR UPDATE
  TO authenticated
  USING (private.is_org_admin() AND id = private.current_user_org_id())
  WITH CHECK (private.is_org_admin() AND id = private.current_user_org_id());

-- ============================================================================
-- 4. RLS Policies: profiles
-- ============================================================================

CREATE POLICY profiles_select_own
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (id = auth.uid());

CREATE POLICY profiles_select_platform_owner_admins
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    private.is_platform_owner()
    AND role IN ('platform_owner'::public.user_role, 'org_admin'::public.user_role)
  );

CREATE POLICY profiles_select_org_admin
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY profiles_select_supervisor_team
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    private.is_supervisor()
    AND organization_id = private.current_user_org_id()
    AND EXISTS (
      SELECT 1
      FROM public.employees e
      WHERE e.profile_id = profiles.id
        AND e.organization_id = profiles.organization_id
        AND private.can_supervisor_access_employee(e.id)
    )
  );

CREATE POLICY profiles_update_own
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

CREATE POLICY profiles_update_org_admin
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
    AND role IN ('org_admin'::public.user_role, 'supervisor'::public.user_role, 'worker'::public.user_role)
  );

-- ============================================================================
-- 5. RLS Policies: offices
-- ============================================================================

CREATE POLICY offices_select_org_members
  ON public.offices
  FOR SELECT
  TO authenticated
  USING (organization_id = private.current_user_org_id());

CREATE POLICY offices_insert_org_admin
  ON public.offices
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY offices_update_org_admin
  ON public.offices
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY offices_delete_org_admin
  ON public.offices
  FOR DELETE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

-- ============================================================================
-- 6. RLS Policies: projects
-- ============================================================================

CREATE POLICY projects_select_org_admin
  ON public.projects
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY projects_select_assigned_members
  ON public.projects
  FOR SELECT
  TO authenticated
  USING (
    organization_id = private.current_user_org_id()
    AND EXISTS (
      SELECT 1
      FROM public.employee_assignments ea
      WHERE ea.organization_id = projects.organization_id
        AND ea.project_id = projects.id
        AND ea.is_active = true
        AND (
          ea.employee_id = private.current_employee_id()
          OR private.can_supervisor_access_employee(ea.employee_id)
        )
    )
  );

CREATE POLICY projects_insert_org_admin
  ON public.projects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY projects_update_org_admin
  ON public.projects
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY projects_delete_org_admin
  ON public.projects
  FOR DELETE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

-- ============================================================================
-- 7. RLS Policies: employees
-- ============================================================================

CREATE POLICY employees_select_org_admin
  ON public.employees
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY employees_select_supervisor_team
  ON public.employees
  FOR SELECT
  TO authenticated
  USING (
    private.is_supervisor()
    AND organization_id = private.current_user_org_id()
    AND private.can_supervisor_access_employee(id)
  );

CREATE POLICY employees_select_self
  ON public.employees
  FOR SELECT
  TO authenticated
  USING (
    organization_id = private.current_user_org_id()
    AND id = private.current_employee_id()
  );

CREATE POLICY employees_insert_org_admin
  ON public.employees
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY employees_update_org_admin
  ON public.employees
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY employees_delete_org_admin
  ON public.employees
  FOR DELETE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

-- ============================================================================
-- 8. RLS Policies: employee_assignments
-- ============================================================================

CREATE POLICY employee_assignments_select_org_admin
  ON public.employee_assignments
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY employee_assignments_select_supervisor_team
  ON public.employee_assignments
  FOR SELECT
  TO authenticated
  USING (
    private.is_supervisor()
    AND organization_id = private.current_user_org_id()
    AND private.can_supervisor_access_employee(employee_id)
  );

CREATE POLICY employee_assignments_select_self
  ON public.employee_assignments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = private.current_user_org_id()
    AND employee_id = private.current_employee_id()
  );

CREATE POLICY employee_assignments_insert_org_admin
  ON public.employee_assignments
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY employee_assignments_update_org_admin
  ON public.employee_assignments
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY employee_assignments_delete_org_admin
  ON public.employee_assignments
  FOR DELETE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

-- ============================================================================
-- 9. RLS Policies: attendance
-- ============================================================================

CREATE POLICY attendance_select_org_admin
  ON public.attendance
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY attendance_select_supervisor_team
  ON public.attendance
  FOR SELECT
  TO authenticated
  USING (
    private.is_supervisor()
    AND organization_id = private.current_user_org_id()
    AND private.can_supervisor_access_attendance(employee_id, project_id)
  );

CREATE POLICY attendance_select_self
  ON public.attendance
  FOR SELECT
  TO authenticated
  USING (
    organization_id = private.current_user_org_id()
    AND employee_id = private.current_employee_id()
  );

CREATE POLICY attendance_insert_org_admin
  ON public.attendance
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY attendance_insert_supervisor_team
  ON public.attendance
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_supervisor()
    AND organization_id = private.current_user_org_id()
    AND private.can_supervisor_access_attendance(employee_id, project_id)
  );

-- Workers may only insert their own unapproved, uncorrected attendance check-in
CREATE POLICY attendance_insert_worker_self
  ON public.attendance
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.current_user_role() = 'worker'::public.user_role
    AND organization_id = private.current_user_org_id()
    AND employee_id = private.current_employee_id()
    AND approval_status = 'pending'::public.attendance_approval_status
    AND approved_by IS NULL
    AND approved_at IS NULL
    AND approval_note IS NULL
    AND day_fraction = 1.00
    AND is_corrected = false
    AND corrected_by IS NULL
    AND corrected_at IS NULL
    AND correction_reason IS NULL
    AND original_check_in_at IS NULL
    AND original_check_out_at IS NULL
  );

CREATE POLICY attendance_update_org_admin
  ON public.attendance
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY attendance_update_supervisor_team
  ON public.attendance
  FOR UPDATE
  TO authenticated
  USING (
    private.is_supervisor()
    AND organization_id = private.current_user_org_id()
    AND private.can_supervisor_access_attendance(employee_id, project_id)
  )
  WITH CHECK (
    private.is_supervisor()
    AND organization_id = private.current_user_org_id()
    AND private.can_supervisor_access_attendance(employee_id, project_id)
  );

-- Workers may only update their own open, pending attendance row (field trigger restricts columns)
CREATE POLICY attendance_update_worker_self_checkout
  ON public.attendance
  FOR UPDATE
  TO authenticated
  USING (
    private.current_user_role() = 'worker'::public.user_role
    AND organization_id = private.current_user_org_id()
    AND employee_id = private.current_employee_id()
    AND check_out_at IS NULL
    AND approval_status = 'pending'::public.attendance_approval_status
  )
  WITH CHECK (
    private.current_user_role() = 'worker'::public.user_role
    AND organization_id = private.current_user_org_id()
    AND employee_id = private.current_employee_id()
    AND approval_status = 'pending'::public.attendance_approval_status
  );

-- Only org admins can delete unapproved, uncorrected attendance records
CREATE POLICY attendance_delete_org_admin_pending
  ON public.attendance
  FOR DELETE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
    AND approval_status = 'pending'::public.attendance_approval_status
    AND is_corrected = false
  );

-- ============================================================================
-- 10. RLS Policies: salary_settings
-- ============================================================================

CREATE POLICY salary_settings_select_org_admin
  ON public.salary_settings
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY salary_settings_select_self
  ON public.salary_settings
  FOR SELECT
  TO authenticated
  USING (
    organization_id = private.current_user_org_id()
    AND employee_id = private.current_employee_id()
  );

CREATE POLICY salary_settings_insert_org_admin
  ON public.salary_settings
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY salary_settings_update_org_admin
  ON public.salary_settings
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY salary_settings_delete_org_admin
  ON public.salary_settings
  FOR DELETE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

-- ============================================================================
-- 11. RLS Policies: payments
-- ============================================================================

CREATE POLICY payments_select_org_admin
  ON public.payments
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY payments_select_self
  ON public.payments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = private.current_user_org_id()
    AND employee_id = private.current_employee_id()
  );

CREATE POLICY payments_insert_org_admin
  ON public.payments
  FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

CREATE POLICY payments_update_org_admin
  ON public.payments
  FOR UPDATE
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  )
  WITH CHECK (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );

-- ============================================================================
-- 12. RLS Policies: audit_logs (read-only for authorized admins)
-- ============================================================================

CREATE POLICY audit_logs_select_platform_owner
  ON public.audit_logs
  FOR SELECT
  TO authenticated
  USING (
    private.is_platform_owner()
    AND (organization_id IS NULL OR entity_type = 'organizations')
  );

CREATE POLICY audit_logs_select_org_admin
  ON public.audit_logs
  FOR SELECT
  TO authenticated
  USING (
    private.is_org_admin()
    AND organization_id = private.current_user_org_id()
  );
