-- Migration 000001: Extensions, private security schema, domain enums, and shared helpers

-- Extensions required for UUID generation and non-overlapping wage effective date ranges
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Dedicated private schema for SECURITY DEFINER RLS helpers and internal trigger functions.
-- Keeping helpers out of `public` prevents PostgREST from exposing them as public RPC endpoints.
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated;

-- Domain enums
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_role' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.user_role AS ENUM (
      'platform_owner',
      'org_admin',
      'supervisor',
      'worker'
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'organization_status' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.organization_status AS ENUM (
      'active',
      'suspended',
      'archived'
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'employment_status' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.employment_status AS ENUM (
      'active',
      'on_leave',
      'suspended',
      'terminated'
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'project_status' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.project_status AS ENUM (
      'planned',
      'active',
      'on_hold',
      'completed',
      'cancelled'
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'assignment_role' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.assignment_role AS ENUM (
      'worker',
      'supervisor'
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'attendance_approval_status' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.attendance_approval_status AS ENUM (
      'pending',
      'approved',
      'rejected'
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'payment_type' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.payment_type AS ENUM (
      'salary',
      'advance',
      'bonus',
      'deduction',
      'adjustment'
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'payment_status' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.payment_status AS ENUM (
      'pending',
      'completed',
      'voided'
    );
  END IF;
END
$$;

-- Shared updated_at trigger function
CREATE OR REPLACE FUNCTION private.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$$;
