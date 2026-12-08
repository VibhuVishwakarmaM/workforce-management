# Database Design

This document describes the PostgreSQL database schema for the Workforce Management SaaS backend under `supabase/migrations/`.

## 1. Architecture Overview

The backend is designed for strict **multi-tenant B2B isolation** on a shared PostgreSQL database managed by Supabase:

- **Tenant Root (`organizations`)**: Every tenant-owned business table carries a non-null `organization_id` foreign key referencing `public.organizations(id)`.
- **Structural Cross-Tenant Integrity**: Parent tables expose `UNIQUE (id, organization_id)` constraints. Child tables reference parents using **composite foreign keys** `(parent_id, organization_id)` with PostgreSQL 15+ column-scoped `ON DELETE SET NULL (col)` where nullable. This prevents cross-organization linking at the relational constraint layer, independent of application or RLS logic.
- **Auth vs. HR Separation (`profiles` vs. `employees`)**:
  - `public.profiles` maps 1:1 to `auth.users(id)` and represents authenticated application identities and RBAC roles.
  - `public.employees` represents workforce/HR employment records (which can exist before an employee activates a mobile app login, or without granting app access). When linked, `employees.profile_id` references `profiles(id, organization_id)`.
- **Private Security Schema (`private`)**: `SECURITY DEFINER` RLS helper functions and trigger functions live in `private` rather than `public` so PostgREST does not expose them as RPC endpoints.

## 2. Entity-Relationship Overview

```mermaid
erDiagram
    organizations ||--o{ profiles : "has users"
    organizations ||--o{ offices : "owns"
    organizations ||--o{ projects : "owns"
    organizations ||--o{ employees : "employs"
    organizations ||--o{ employee_assignments : "owns"
    organizations ||--o{ attendance : "owns"
    organizations ||--o{ salary_settings : "owns"
    organizations ||--o{ payments : "owns"
    organizations ||--o{ audit_logs : "records"

    profiles ||--o| employees : "links login"
    offices ||--o{ projects : "hosts"
    offices ||--o{ employees : "default_office"
    employees ||--o{ employees : "supervisor"

    employees ||--o{ employee_assignments : "assigned"
    projects ||--o{ employee_assignments : "staffed"
    offices ||--o{ employee_assignments : "site"

    employees ||--o{ attendance : "logs"
    offices ||--o{ attendance : "at"
    projects ||--o{ attendance : "on"
    employee_assignments ||--o{ attendance : "under"

    employees ||--o{ salary_settings : "wage history"
    employees ||--o{ payments : "receives"
```

## 3. Custom Enums (`public`)

| Enum | Values | Purpose |
| :--- | :--- | :--- |
| `user_role` | `platform_owner`, `org_admin`, `supervisor`, `worker` | Application RBAC role stored on `profiles`. |
| `organization_status` | `active`, `suspended`, `archived` | Tenant lifecycle status. |
| `employment_status` | `active`, `on_leave`, `suspended`, `terminated` | HR status on `employees`. |
| `project_status` | `planned`, `active`, `on_hold`, `completed`, `cancelled` | Operational lifecycle on `projects`. |
| `assignment_role` | `worker`, `supervisor` | Role of an employee within an assignment. |
| `attendance_approval_status` | `pending`, `approved`, `rejected` | Review state of an `attendance` record. |
| `payment_type` | `salary`, `advance`, `bonus`, `deduction`, `adjustment` | Financial ledger entry classification. |
| `payment_status` | `pending`, `completed`, `voided` | Ledger settlement status (voided instead of deleted). |

## 4. Tables & Relationships

### `organizations`
Tenant root table.
- **PK**: `id` (`uuid`, default `gen_random_uuid()`)
- **Key columns**: `name`, `slug` (unique, URL-safe regex), `status` (`organization_status`), `timezone` (IANA string, default `'UTC'`), `currency_code` (ISO-4217 3-letter uppercase, default `'USD'`).
- **Timestamps**: `created_at`, `updated_at`.

### `profiles`
Authenticated application user accounts, 1:1 with `auth.users`.
- **PK**: `id` (`uuid`, FK -> `auth.users(id) ON DELETE CASCADE`)
- **FK**: `organization_id` -> `organizations(id) ON DELETE RESTRICT` (nullable **only** for `platform_owner`)
- **Key columns**: `role` (`user_role`), `full_name`, `phone`, `is_active`
- **Constraints**:
  - `UNIQUE (id, organization_id)` for composite tenant-safe FKs.
  - `CHECK` enforcing `(role = 'platform_owner' AND organization_id IS NULL) OR (role <> 'platform_owner' AND organization_id IS NOT NULL)`.

### `offices`
Physical branches, yards, or geofenced offices owned by an organization.
- **PK**: `id` (`uuid`)
- **FK**: `organization_id` -> `organizations(id) ON DELETE CASCADE`
- **Key columns**: `name`, `code` (unique per org when non-null), `address_line1`, `city`, `state_region`, `country_code`, `latitude`, `longitude`, `geofence_radius_meters`, `is_active`.
- **Constraints**:
  - Coordinate pair check: `latitude` and `longitude` must either both be `NULL` or both be populated within `[-90, 90]` and `[-180, 180]`.
  - `geofence_radius_meters > 0` when set.

### `projects`
Client jobs, construction sites, or workstreams within an organization.
- **PK**: `id` (`uuid`)
- **FKs**:
  - `organization_id` -> `organizations(id) ON DELETE CASCADE`
  - `(office_id, organization_id)` -> `offices(id, organization_id) ON DELETE SET NULL (office_id)`
- **Key columns**: `name`, `code` (unique per org when non-null), `description`, `status` (`project_status`), `start_date`, `end_date`, `latitude`, `longitude`, `geofence_radius_meters`.
- **Constraints**: `end_date >= start_date` when both present; coordinate pair check.

### `employees`
Workforce/HR roster for an organization.
- **PK**: `id` (`uuid`)
- **FKs**:
  - `organization_id` -> `organizations(id) ON DELETE CASCADE`
  - `(profile_id, organization_id)` -> `profiles(id, organization_id) ON DELETE SET NULL (profile_id)`
  - `(default_office_id, organization_id)` -> `offices(id, organization_id) ON DELETE SET NULL (default_office_id)`
  - `(supervisor_id, organization_id)` -> `employees(id, organization_id) ON DELETE SET NULL (supervisor_id)`
- **Key columns**: `employee_code` (`UNIQUE (organization_id, employee_code)`), `full_name`, `phone`, `job_title`, `employment_status`, `hire_date`, `termination_date`.
- **Constraints**:
  - `UNIQUE (profile_id)` ensures one login profile maps to at most one employee record.
  - `supervisor_id <> id` prevents self-supervision.
  - `termination_date >= hire_date`.

### `employee_assignments`
Assigns employees to projects and/or offices over time.
- **PK**: `id` (`uuid`)
- **FKs**:
  - `organization_id` -> `organizations(id) ON DELETE CASCADE`
  - `(employee_id, organization_id)` -> `employees(id, organization_id) ON DELETE CASCADE`
  - `(project_id, organization_id)` -> `projects(id, organization_id) ON DELETE CASCADE`
  - `(office_id, organization_id)` -> `offices(id, organization_id) ON DELETE SET NULL (office_id)`
- **Key columns**: `assignment_role` (`worker` | `supervisor`), `starts_on`, `ends_on`, `is_active`.
- **Constraints**: At least one of `project_id` or `office_id` must be non-null; `ends_on >= starts_on`.

### `attendance`
Daily check-in/check-out records with GPS telemetry, approval state, and correction audit fields.
- **PK**: `id` (`uuid`)
- **FKs**:
  - `organization_id` -> `organizations(id) ON DELETE CASCADE`
  - `(employee_id, organization_id)` -> `employees(id, organization_id) ON DELETE CASCADE`
  - `(office_id, organization_id)` -> `offices(id, organization_id) ON DELETE SET NULL (office_id)`
  - `(project_id, organization_id)` -> `projects(id, organization_id) ON DELETE SET NULL (project_id)`
  - `(assignment_id, organization_id)` -> `employee_assignments(id, organization_id) ON DELETE SET NULL (assignment_id)`
  - `(approved_by, organization_id)` -> `profiles(id, organization_id) ON DELETE SET NULL (approved_by)`
  - `(corrected_by, organization_id)` -> `profiles(id, organization_id) ON DELETE SET NULL (corrected_by)`
- **Key columns**:
  - `work_date` (`date` — organization-local work date)
  - `check_in_at`, `check_in_latitude`, `check_in_longitude`, `check_in_accuracy_meters` (`numeric(8,2)`)
  - `check_out_at`, `check_out_latitude`, `check_out_longitude`, `check_out_accuracy_meters` (`numeric(8,2)`)
  - `day_fraction` (`numeric(4,2)`, default `1.00`, check `0.00..2.00` — supports full day `1.00`, half day `0.50`, unpaid `0.00`, or overtime weighting)
  - `approval_status` (`pending` | `approved` | `rejected`), `approved_by`, `approved_at`, `approval_note`
  - `is_corrected`, `corrected_by`, `corrected_at`, `correction_reason`, `original_check_in_at`, `original_check_out_at`
  - `worker_notes`
- **Constraints & Indexes**:
  - Partial unique index `(organization_id, employee_id) WHERE check_out_at IS NULL` prevents concurrent open check-ins for the same employee.
  - `check_out_at >= check_in_at` when checked out.
  - Correction metadata check: when `is_corrected = true`, `corrected_by`, `corrected_at`, and non-empty `correction_reason` are mandatory.

### `salary_settings`
Effective-dated daily wage history per employee.
- **PK**: `id` (`uuid`)
- **FKs**:
  - `organization_id` -> `organizations(id) ON DELETE CASCADE`
  - `(employee_id, organization_id)` -> `employees(id, organization_id) ON DELETE CASCADE`
  - `(created_by, organization_id)` -> `profiles(id, organization_id) ON DELETE SET NULL (created_by)`
- **Key columns**: `daily_wage` (`numeric(12,2) >= 0`), `currency_code`, `effective_from` (`date`), `effective_to` (`date`, nullable for current rate), `notes`.
- **Constraints**:
  - `EXCLUDE USING gist (employee_id WITH =, daterange(effective_from, COALESCE(effective_to, 'infinity'::date), '[]') WITH &&)` guarantees that an employee never has two conflicting daily wage rates for the same date.

### `payments`
Append-oriented financial ledger for payouts, advances, bonuses, deductions, and adjustments.
- **PK**: `id` (`uuid`)
- **FKs**:
  - `organization_id` -> `organizations(id) ON DELETE CASCADE`
  - `(employee_id, organization_id)` -> `employees(id, organization_id) ON DELETE RESTRICT` (prevents accidental cascade deletion of financial records)
  - `(created_by, organization_id)` -> `profiles(id, organization_id) ON DELETE SET NULL (created_by)`
  - `(voided_by, organization_id)` -> `profiles(id, organization_id) ON DELETE SET NULL (voided_by)`
- **Key columns**: `payment_type`, `status`, `amount` (`numeric(12,2)`), `currency_code`, `payment_date`, `period_start`, `period_end`, `payment_method`, `reference_number`, `notes`, `voided_by`, `voided_at`, `void_reason`.
- **Sign & Voiding Rules**:
  - `salary`, `advance`, `bonus`, and `deduction` store strictly positive magnitudes (`amount > 0`).
  - `adjustment` stores non-zero signed values (`amount <> 0`: positive credit or negative debit).
  - Erroneous entries are marked `status = 'voided'` with mandatory `voided_at` and `void_reason`, rather than hard-deleted.

### `audit_logs`
Immutable append-only audit trail populated by database triggers (and future Edge Functions).
- **PK**: `id` (`uuid`)
- **FKs**: `organization_id` -> `organizations(id) ON DELETE SET NULL`, `actor_profile_id` -> `profiles(id) ON DELETE SET NULL`
- **Key columns**: `actor_role`, `action`, `entity_type`, `entity_id`, `old_values` (`jsonb`), `new_values` (`jsonb`), `metadata` (`jsonb`), `created_at`.
- **Immutability**: `BEFORE UPDATE OR DELETE` trigger rejects all mutations.

## 5. Attendance & Payroll Calculation Model

Payroll calculations will be executed server-side (Edge Functions / SQL functions), never trusted from client apps. The schema supports calculating earned, paid, and pending amounts for any employee over a date range as follows:

1. **Wage Earned (Attendance)**:
   - Join approved `attendance` rows (`approval_status = 'approved'`) with `salary_settings` on `employee_id` where `attendance.work_date` falls within `[effective_from, COALESCE(effective_to, 'infinity'::date)]`.
   - `attendance_earned = SUM(attendance.day_fraction * salary_settings.daily_wage)`
2. **Net Earnings / Adjustments** (excluding `'voided'` payments; typically `'completed'`):
   - `bonuses = SUM(amount) WHERE payment_type = 'bonus'`
   - `deductions = SUM(amount) WHERE payment_type = 'deduction'`
   - `adjustments = SUM(amount) WHERE payment_type = 'adjustment'`
   - `total_earned = attendance_earned + bonuses - deductions + adjustments`
3. **Paid Amount**:
   - `total_paid = SUM(amount) WHERE status = 'completed' AND payment_type IN ('salary', 'advance')`
4. **Pending Balance**:
   - `pending_balance = total_earned - total_paid`
