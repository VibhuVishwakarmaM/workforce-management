# Workforce Management SaaS

Production-oriented multi-tenant Workforce Management platform powered by a shared **Supabase** backend (PostgreSQL, Auth, Row Level Security, and Edge Functions), with planned **React + TypeScript** (Admin Web Dashboard) and **Flutter + Dart** (Worker Mobile App) clients.

> **Current Phase**: Backend database foundation only (`supabase/` and `docs/`). Frontend applications and Edge Functions are not implemented yet.

## Repository Structure

```text
WorkforceManagement/
├── README.md
├── docs/
│   ├── DATABASE_DESIGN.md
│   └── SECURITY_PLAN.md
└── supabase/
    ├── config.toml
    ├── migrations/
    │   ├── 20261201000001_extensions_and_types.sql
    │   ├── 20261201000002_core_tables.sql
    │   ├── 20261201000003_attendance_payroll_audit_tables.sql
    │   ├── 20261201000004_rls_helpers_and_triggers.sql
    │   └── 20261201000005_rls_policies.sql
    ├── seed/
    │   └── dev_seed.sql
    └── tests/
        └── rls_verification.sql
```

## Documentation

- [Database Design](docs/DATABASE_DESIGN.md) — Schema entities, relationships, multi-tenant composite foreign keys, and attendance/payroll data model.
- [Security Plan](docs/SECURITY_PLAN.md) — Role definitions, tenant isolation, Row Level Security matrix, column-protection triggers, and server-side function roadmap.

## Local Supabase Setup & Testing

### Prerequisites

1. **Docker Desktop** (or compatible Docker daemon) running locally.
2. **Supabase CLI** (via `npx supabase` with Node.js 20+, or installed globally).
3. **PostgreSQL client (`psql`)** (optional, for running SQL verification scripts directly).

### 1. Start Local Supabase

```bash
npx supabase start
```

This starts the local PostgreSQL 15 instance, GoTrue Auth, PostgREST API, Inbucket (local email testing), and Supabase Studio (`http://127.0.0.1:54323`).

### 2. Apply Migrations & Load Development Seed

```bash
npx supabase db reset
```

`db reset` executes all migrations in `supabase/migrations/` in order and loads `supabase/seed/dev_seed.sql` (as configured in `supabase/config.toml`).

> **Note on Seeded Users**: `dev_seed.sql` creates synthetic `@example.invalid` users with empty `encrypted_password` values (no plaintext credentials in source control). To sign in via local Auth during testing, set passwords via Supabase Studio (`http://127.0.0.1:54323`) or the Auth Admin API (`service_role` in local `.env` only).

### 3. Run RLS & Security Trigger Verification

```bash
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -v ON_ERROR_STOP=1 -f supabase/tests/rls_verification.sql
```

All assertions run inside a `BEGIN; ... ROLLBACK;` block so the seeded state remains unchanged.

### 4. Stop Local Services

```bash
npx supabase stop
```

## Security Rules for Contributors

- **Never** expose `SUPABASE_SERVICE_ROLE_KEY` in frontend code (React or Flutter) or commit `.env` files with real secrets.
- **Never** apply local development seeds or unreviewed migrations directly to a remote production database.
- **Always** run `rls_verification.sql` (and add new tests for every new table/policy) before trusting any RLS change.
