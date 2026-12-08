-- Migration 000002: Core multi-tenant tables
-- Note: Column-scoped `ON DELETE SET NULL (col)` requires PostgreSQL 15+ (configured in supabase/config.toml).

-- 1. Organizations (tenant root)
CREATE TABLE public.organizations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  status public.organization_status NOT NULL DEFAULT 'active',
  timezone text NOT NULL DEFAULT 'UTC' CHECK (char_length(trim(timezone)) > 0),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK (currency_code ~ '^[A-Z]{3}$'),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 2. Profiles (authenticated Supabase Auth identities and RBAC role mapping)
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  organization_id uuid REFERENCES public.organizations(id) ON DELETE RESTRICT,
  role public.user_role NOT NULL,
  full_name text NOT NULL CHECK (char_length(trim(full_name)) > 0),
  phone text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  -- Enables composite tenant-safe foreign keys from child tables
  CONSTRAINT profiles_id_org_unique UNIQUE (id, organization_id),
  -- Platform Owners are global (organization_id IS NULL); all other roles belong to exactly one organization
  CONSTRAINT profiles_role_org_check CHECK (
    (role = 'platform_owner' AND organization_id IS NULL)
    OR
    (role <> 'platform_owner' AND organization_id IS NOT NULL)
  )
);

CREATE INDEX idx_profiles_org_role
  ON public.profiles (organization_id, role)
  WHERE organization_id IS NOT NULL;

CREATE INDEX idx_profiles_org_active
  ON public.profiles (organization_id, is_active)
  WHERE organization_id IS NOT NULL;

-- 3. Offices (physical locations / branches / geofenced sites)
CREATE TABLE public.offices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  code text,
  address_line1 text,
  city text,
  state_region text,
  country_code char(2) CHECK (country_code IS NULL OR country_code ~ '^[A-Z]{2}$'),
  latitude double precision CHECK (latitude IS NULL OR (latitude BETWEEN -90 AND 90)),
  longitude double precision CHECK (longitude IS NULL OR (longitude BETWEEN -180 AND 180)),
  geofence_radius_meters integer CHECK (geofence_radius_meters IS NULL OR geofence_radius_meters > 0),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT offices_id_org_unique UNIQUE (id, organization_id),
  CONSTRAINT offices_coords_pair_check CHECK (
    (latitude IS NULL AND longitude IS NULL)
    OR
    (latitude IS NOT NULL AND longitude IS NOT NULL)
  )
);

CREATE UNIQUE INDEX idx_offices_org_code_unique
  ON public.offices (organization_id, code)
  WHERE code IS NOT NULL;

CREATE INDEX idx_offices_org_active
  ON public.offices (organization_id, is_active);

-- 4. Projects (jobs, sites, or workstreams)
CREATE TABLE public.projects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  office_id uuid,
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  code text,
  description text,
  status public.project_status NOT NULL DEFAULT 'active',
  start_date date,
  end_date date,
  latitude double precision CHECK (latitude IS NULL OR (latitude BETWEEN -90 AND 90)),
  longitude double precision CHECK (longitude IS NULL OR (longitude BETWEEN -180 AND 180)),
  geofence_radius_meters integer CHECK (geofence_radius_meters IS NULL OR geofence_radius_meters > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT projects_id_org_unique UNIQUE (id, organization_id),
  CONSTRAINT projects_office_fk FOREIGN KEY (office_id, organization_id)
    REFERENCES public.offices(id, organization_id) ON DELETE SET NULL (office_id),
  CONSTRAINT projects_dates_check CHECK (
    end_date IS NULL OR start_date IS NULL OR end_date >= start_date
  ),
  CONSTRAINT projects_coords_pair_check CHECK (
    (latitude IS NULL AND longitude IS NULL)
    OR
    (latitude IS NOT NULL AND longitude IS NOT NULL)
  )
);

CREATE UNIQUE INDEX idx_projects_org_code_unique
  ON public.projects (organization_id, code)
  WHERE code IS NOT NULL;

CREATE INDEX idx_projects_org_status
  ON public.projects (organization_id, status);

CREATE INDEX idx_projects_org_office
  ON public.projects (organization_id, office_id)
  WHERE office_id IS NOT NULL;

-- 5. Employees (HR/workforce records, optionally linked to an authenticated profile)
CREATE TABLE public.employees (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  profile_id uuid,
  employee_code text NOT NULL CHECK (char_length(trim(employee_code)) > 0),
  full_name text NOT NULL CHECK (char_length(trim(full_name)) > 0),
  phone text,
  job_title text,
  employment_status public.employment_status NOT NULL DEFAULT 'active',
  default_office_id uuid,
  supervisor_id uuid,
  hire_date date,
  termination_date date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT employees_id_org_unique UNIQUE (id, organization_id),
  CONSTRAINT employees_org_code_unique UNIQUE (organization_id, employee_code),
  CONSTRAINT employees_profile_unique UNIQUE (profile_id),
  CONSTRAINT employees_profile_fk FOREIGN KEY (profile_id, organization_id)
    REFERENCES public.profiles(id, organization_id) ON DELETE SET NULL (profile_id),
  CONSTRAINT employees_default_office_fk FOREIGN KEY (default_office_id, organization_id)
    REFERENCES public.offices(id, organization_id) ON DELETE SET NULL (default_office_id),
  CONSTRAINT employees_supervisor_fk FOREIGN KEY (supervisor_id, organization_id)
    REFERENCES public.employees(id, organization_id) ON DELETE SET NULL (supervisor_id),
  CONSTRAINT employees_no_self_supervisor CHECK (
    supervisor_id IS NULL OR supervisor_id <> id
  ),
  CONSTRAINT employees_dates_check CHECK (
    termination_date IS NULL OR hire_date IS NULL OR termination_date >= hire_date
  )
);

CREATE INDEX idx_employees_org_status
  ON public.employees (organization_id, employment_status);

CREATE INDEX idx_employees_org_supervisor
  ON public.employees (organization_id, supervisor_id)
  WHERE supervisor_id IS NOT NULL;

CREATE INDEX idx_employees_org_office
  ON public.employees (organization_id, default_office_id)
  WHERE default_office_id IS NOT NULL;

-- 6. Employee Assignments (maps employees to projects and/or offices)
CREATE TABLE public.employee_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  employee_id uuid NOT NULL,
  project_id uuid,
  office_id uuid,
  assignment_role public.assignment_role NOT NULL DEFAULT 'worker',
  starts_on date NOT NULL DEFAULT CURRENT_DATE,
  ends_on date,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT employee_assignments_id_org_unique UNIQUE (id, organization_id),
  CONSTRAINT employee_assignments_employee_fk FOREIGN KEY (employee_id, organization_id)
    REFERENCES public.employees(id, organization_id) ON DELETE CASCADE,
  CONSTRAINT employee_assignments_project_fk FOREIGN KEY (project_id, organization_id)
    REFERENCES public.projects(id, organization_id) ON DELETE CASCADE,
  CONSTRAINT employee_assignments_office_fk FOREIGN KEY (office_id, organization_id)
    REFERENCES public.offices(id, organization_id) ON DELETE SET NULL (office_id),
  CONSTRAINT employee_assignments_target_check CHECK (
    project_id IS NOT NULL OR office_id IS NOT NULL
  ),
  CONSTRAINT employee_assignments_dates_check CHECK (
    ends_on IS NULL OR ends_on >= starts_on
  )
);

CREATE INDEX idx_assignments_org_employee_active
  ON public.employee_assignments (organization_id, employee_id, is_active);

CREATE INDEX idx_assignments_org_project_role
  ON public.employee_assignments (organization_id, project_id, assignment_role, is_active)
  WHERE project_id IS NOT NULL;

CREATE INDEX idx_assignments_org_office_active
  ON public.employee_assignments (organization_id, office_id, is_active)
  WHERE office_id IS NOT NULL;
