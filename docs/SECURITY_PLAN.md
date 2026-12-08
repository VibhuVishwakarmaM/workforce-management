# Security Plan & Row Level Security (RLS) Design

This document defines the security architecture, tenant isolation guarantees, RBAC permissions, and threat mitigations for the Workforce Management SaaS backend.

## 1. Core Security Principles

1. **Deny by Default**:
   - `anon` has **zero** privileges on all `public` tables and functions.
   - `auth.email.enable_signup` is disabled in `supabase/config.toml` so uninvited users cannot self-register into the B2B platform.
   - RLS is enabled on all 10 tables in `public`.
2. **Defense in Depth for Multi-Tenancy**:
   - **Row Level Security** isolates queries by `private.current_user_org_id()`.
   - **Composite Foreign Keys** `(parent_id, organization_id)` prevent cross-tenant entity associations at the database constraint layer.
   - **Active Profile Enforcement**: `private.current_user_org_id()`, `private.current_user_role()`, and `private.current_employee_id()` require `profiles.is_active = true`, immediately revoking data access when an account is deactivated.
3. **No Client Trust for Sensitive Logic**:
   - Workers cannot approve attendance, modify `day_fraction`, or alter historical check-ins.
   - Salary calculations and payroll disbursements must run server-side (Edge Functions / RPCs), never computed or submitted by client apps.
   - Service-role keys (`SUPABASE_SERVICE_ROLE_KEY`) must **never** appear in the React dashboard, Flutter app, or repository source code.

## 2. Role Definitions

| Role | Scope | Intended Client | Capabilities |
| :--- | :--- | :--- | :--- |
| `platform_owner` | Global (`organization_id IS NULL`) | Internal operator tooling / server-side Edge Functions | Manage `organizations` lifecycle, inspect `org_admin` profiles, view platform/org lifecycle `audit_logs`. **Isolated from tenant operational data** (`attendance`, `salary_settings`, `payments`, `employees`) under standard RLS. |
| `org_admin` | Single organization | React Admin Web Dashboard | Full management of their own organization's `offices`, `projects`, `employees`, `employee_assignments`, `attendance`, `salary_settings`, `payments`, and `audit_logs` (read-only). Cannot change `organizations.status` or assign `platform_owner`. |
| `supervisor` | Assigned team / projects within one organization | Admin Web / Mobile Supervisor view | View and approve/reject/correct `attendance` for direct reports (`employees.supervisor_id`) and active assigned projects (`assignment_role = 'supervisor'`). View assigned projects, team employees, and team profiles. Cannot view other employees' wages or payments. |
| `worker` | Self only within one organization | Flutter Mobile App | View own profile, own employee record, own assignments/projects, own `salary_settings`, own `payments`, and own `attendance`. Can submit check-in (`pending`) and check-out on open `pending` attendance. |

## 3. Platform Owner Security Model

`platform_owner` is separated from tenant business operations:

- **Database Constraint**: `profiles_role_org_check` guarantees `platform_owner` has `organization_id IS NULL` and all tenant roles have `organization_id IS NOT NULL`.
- **Anti-Escalation Trigger (`trg_profiles_protect_security_fields`)**: Client roles (`authenticated`, `anon`) cannot insert `profiles`, cannot change `organization_id`, and cannot assign or revoke `platform_owner`. Platform Owners and initial Org Admins must be provisioned exclusively via `service_role` scripts or secure administrative Edge Functions.
- **Operational Isolation**: `platform_owner` has **no** RLS `SELECT`/`INSERT`/`UPDATE`/`DELETE` policies on `offices`, `projects`, `employees`, `employee_assignments`, `attendance`, `salary_settings`, or `payments`. If emergency customer support access is ever needed, it must go through a dedicated, MFA-verified Edge Function that logs every action to `audit_logs` rather than broad RLS bypass.

## 4. RLS Policy Matrix

| Table | `platform_owner` | `org_admin` | `supervisor` | `worker` |
| :--- | :--- | :--- | :--- | :--- |
| `organizations` | `SELECT`, `INSERT`, `UPDATE` | `SELECT`, `UPDATE` (own org; `status` locked by trigger) | `SELECT` (own org) | `SELECT` (own org) |
| `profiles` | `SELECT` (`platform_owner` & `org_admin` only) | `SELECT`, `UPDATE` (own org; cannot set `platform_owner` or change `organization_id`) | `SELECT` (self + supervised team), `UPDATE` (own non-security fields) | `SELECT` (self), `UPDATE` (own non-security fields) |
| `offices` | None | `SELECT`, `INSERT`, `UPDATE`, `DELETE` (own org) | `SELECT` (own org) | `SELECT` (own org) |
| `projects` | None | `SELECT`, `INSERT`, `UPDATE`, `DELETE` (own org) | `SELECT` (assigned/team projects in own org) | `SELECT` (assigned projects in own org) |
| `employees` | None | `SELECT`, `INSERT`, `UPDATE`, `DELETE` (own org) | `SELECT` (self + supervised team in own org) | `SELECT` (self) |
| `employee_assignments` | None | `SELECT`, `INSERT`, `UPDATE`, `DELETE` (own org) | `SELECT` (self + supervised team in own org) | `SELECT` (self) |
| `attendance` | None | `SELECT`, `INSERT`, `UPDATE` (own org), `DELETE` (pending & uncorrected only) | `SELECT`, `INSERT`, `UPDATE` (supervised employees/projects in own org) | `SELECT` (self), `INSERT` (self, `pending`, `day_fraction=1.00`), `UPDATE` (check-out telemetry & notes only on own open `pending` row) |
| `salary_settings` | None | `SELECT`, `INSERT`, `UPDATE`, `DELETE` (own org) | `SELECT` (self only) | `SELECT` (self only) |
| `payments` | None | `SELECT`, `INSERT`, `UPDATE` (own org; no `DELETE` — use `'voided'`) | `SELECT` (self only) | `SELECT` (self only) |
| `audit_logs` | `SELECT` (`organization_id IS NULL` or `entity_type = 'organizations'`) | `SELECT` (own org) | None | None |

## 5. Trigger-Enforced Integrity Guards

Because PostgreSQL RLS policies operate at the row level rather than per-column, `BEFORE UPDATE` triggers enforce column-level invariants for `authenticated`/`anon` callers:

1. **`private.protect_organization_fields()`**: Blocks `org_admin` from modifying `organizations.status` (e.g., reactivating a suspended organization).
2. **`private.protect_profile_security_fields()`**: Blocks changing `organization_id`, blocks assigning/revoking `platform_owner`, blocks non-admins from changing `role` or `is_active`, and prevents users from deactivating themselves.
3. **`private.protect_attendance_fields()`**:
   - Blocks changing `organization_id` or `employee_id`.
   - Restricts `worker` updates strictly to check-out fields (`check_out_at`, `check_out_latitude`, `check_out_longitude`, `check_out_accuracy_meters`, `worker_notes`) on open `pending` rows.
   - Server-stamps `approved_by := auth.uid()` and `approved_at := now()` when `supervisor` or `org_admin` sets `approval_status` to `'approved'` or `'rejected'`.
   - Automatically records `is_corrected = true`, `corrected_by`, `corrected_at`, `original_check_in_at`, and `original_check_out_at` when an already-approved record's core times, date, or `day_fraction` are edited (requiring a non-empty `correction_reason`).
4. **`private.prevent_audit_log_mutation()`**: Blocks all `UPDATE` and `DELETE` operations on `audit_logs`.

## 6. Security Helpers & PostgREST Exposure

- All RLS helper functions reside in `private` (`private.current_user_org_id()`, `private.current_user_role()`, `private.is_platform_owner()`, `private.is_org_admin()`, `private.is_supervisor()`, `private.current_employee_id()`, `private.can_supervisor_access_employee(uuid)`, `private.can_supervisor_access_attendance(uuid, uuid)`).
- Every `SECURITY DEFINER` function explicitly sets `SET search_path = ''` and schema-qualifies all object references to prevent `search_path` hijacking.
- `supabase/config.toml` exposes only `["public", "graphql_public"]` via PostgREST, so `private.*` functions cannot be invoked directly over the HTTP API.

## 7. Planned Server-Side Functions (Next Phase)

Before connecting production React/Flutter clients, move the following workflows behind authenticated Supabase Edge Functions (or audited `SECURITY DEFINER` RPCs):

1. **User Onboarding & Invites**: Creating organizations + initial `org_admin`, inviting supervisors/workers, and linking `auth.users` -> `profiles` -> `employees`.
2. **Server-Timestamped Check-In / Check-Out**: Recording `now()` server-side (preventing device clock manipulation) and validating GPS distance against `offices`/`projects` geofence radius.
3. **Payroll Generation & Payment Settlement**: Computing earned/paid/pending balances inside a serializable/locked transaction and writing `payments` rows atomically.
4. **Organization Suspension Enforcement**: Blocking writes/check-ins or returning `403` when `organizations.status <> 'active'`.

## 8. RLS Verification Status

> **Important**: As of this backend foundation commit, migrations and `supabase/tests/rls_verification.sql` have **not yet been executed** against a live local Supabase/PostgreSQL instance (Docker and Supabase CLI were not installed in the initial workspace environment). Do not consider RLS verified until `supabase db reset` and `supabase/tests/rls_verification.sql` pass locally.
