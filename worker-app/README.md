# Workforce Management — Worker Mobile App

Flutter mobile application for field and site workers in the Workforce Management SaaS platform. It connects to the shared **Supabase** backend (used alongside the React + TypeScript Admin Web Dashboard).

## Project Overview

The Worker App enables workers to:
- Log in securely via Supabase Auth.
- View their assigned office and active project.
- View assigned tasks.
- Check in and check out using GPS location verification.
- Review attendance history.
- View daily wage rates, salary summaries, and paid vs. pending balances.
- Manage their worker profile.

> **Current Stage**: Project foundation and Clean Architecture scaffolding. Feature implementations (Supabase auth, GPS attendance, tasks, payroll, and profile) are intentionally left as placeholders for upcoming milestones.

## Architecture & Folder Responsibilities

This project uses **feature-first Clean Architecture**. Business logic must stay out of UI widgets, and screens must never execute database queries directly.

```text
lib/
├── main.dart                     # App entrypoint, ProviderScope & conditional Supabase setup
├── app/
│   ├── app.dart                  # Root WorkerApp widget (MaterialApp.router + Riverpod)
│   ├── home_screen.dart          # Initial home screen placeholder
│   ├── router/                   # GoRouter route definitions and router provider
│   └── theme/                    # Material 3 ThemeData configuration
├── config/
│   └── env_config.dart           # Compile-time environment configuration (--dart-define)
├── core/
│   ├── constants/                # App-wide static constants
│   ├── errors/                   # Shared AppException and AppFailure types
│   ├── network/                  # Connectivity / network helpers (future)
│   ├── services/                 # Cross-cutting services (e.g. Supabase initialization)
│   ├── utils/                    # Shared formatters and utilities (future)
│   └── widgets/                  # Reusable UI widgets (AppLoadingWidget, AppErrorWidget)
└── features/
    ├── authentication/
    ├── attendance/
    ├── tasks/
    ├── salary/
    └── profile/
```

Each feature under `lib/features/<feature>/` follows the same three-layer structure:
- `data/`: Remote/local **datasources**, JSON **models**, and **repository implementations**.
- `domain/`: Pure Dart **entities**, **repository contracts**, and **use cases**.
- `presentation/`: **providers** (Riverpod state), **screens**, and feature **widgets**.

## Technologies Used

- **Flutter & Dart** (Dart SDK `^3.12.2`)
- **flutter_riverpod** (`^3.5.0`) — State management and dependency injection
- **go_router** (`^18.2.0`) — Declarative navigation
- **supabase_flutter** (`^2.18.4`) — Backend Auth, PostgREST, and Storage client
- **geolocator** (`^14.2.0`) — GPS coordinates for attendance check-in/out
- **permission_handler** (`^13.1.1`) — Runtime permission handling
- **flutter_lints** (`^6.0.0`) — Static analysis and lint rules

## Getting Started

### 1. Install Dependencies

```bash
cd worker-app
flutter pub get
```

### 2. Configure Environment Variables

Copy `.env.example` to `.env` (which is excluded from Git):

```bash
cp .env.example .env
```

Update `.env` with your Supabase project URL and public anon key:

```env
SUPABASE_URL=https://your-project-ref.supabase.co
SUPABASE_ANON_KEY=your-supabase-anon-key
APP_ENV=development
```

> **Security**: Never commit `.env` or hardcode credentials. **Never** place `SUPABASE_SERVICE_ROLE_KEY` in the Flutter app—only the public anon key is safe on client devices with Supabase Row Level Security (RLS) enabled.

### 3. Run the App

Without `.env` (placeholder mode):

```bash
flutter run
```

With local `.env` configuration:

```bash
flutter run --dart-define-from-file=.env
```

### 4. Static Analysis & Tests

```bash
flutter analyze
flutter test
```

## Git Collaboration Conventions

- **Branching**: Branch off `main` using descriptive prefixes (`feat/<feature>`, `fix/<issue>`, `chore/<task>`). Never force-push `main`.
- **Commits**: Use concise imperative messages (e.g., `feat(attendance): add GPS check-in use case`).
- **Pull Requests**: Run `flutter analyze` and `flutter test` before opening a PR; keep PRs focused on a single feature or fix.
- **Secrets Hygiene**: Verify `.env`, keystores (`*.jks`, `*.keystore`), and `key.properties` are never staged or committed.
