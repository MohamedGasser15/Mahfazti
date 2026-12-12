# Mahfazti CI/CD Architecture & Operations Guide

## 1. Workflow Architecture

Mahfazti uses four independent GitHub Actions workflows in `.github/workflows/`:

| Workflow | File | Triggers | Purpose |
| :--- | :--- | :--- | :--- |
| **.NET API CI** | `.github/workflows/api-ci.yml` | `push`, `pull_request` (`Development`, `main`), `workflow_dispatch` | Restores, scans NuGet vulnerabilities, builds `Release`, checks EF Core model consistency, runs xUnit tests, and uploads a sanitized publish artifact. |
| **Flutter Mobile CI** | `.github/workflows/mobile-ci.yml` | `push`, `pull_request` (`Development`, `main`), `workflow_dispatch` | Stages CI-safe Firebase example configs, runs `flutter pub get`, `flutter gen-l10n`, `dart format` (non-blocking baseline), `flutter analyze`, `flutter test`, and builds an unsigned debug APK. |
| **React Admin Dashboard CI** | `.github/workflows/admin-ci.yml` | `push`, `pull_request` (`Development`, `main`), `workflow_dispatch` | Installs with `npm ci`, runs `oxlint`, `tsc -b --noEmit`, `vite build`, scans `dist/` for secrets/env files, runs `npm audit --audit-level=high`, and uploads `dist/`. |
| **Deploy API to MonsterASP** | `.github/workflows/api-deploy-production.yml` | `workflow_dispatch` only (gated) | Manually triggered production deployment to MonsterASP via MSDeploy (WMSVC) with `Production` environment approval, SHA verification, migration gate, and `/health` verification. |

> **Note:** Path filters are intentionally omitted from CI triggers so required branch protection status checks are never skipped on cross-cutting or workflow-only pull requests.

---

## 2. Branching Strategy

- **`Development`** — Active integration branch (repository default). Feature branches are created from `Development` and merged back via pull requests.
- **`main`** — Protected production branch. Changes reach `main` only via pull request from `Development` after all required CI checks pass.
- **Feature Branches** — e.g. `feat/*`, `fix/*`, `ci/*`.

---

## 3. CI Requirements & Checks

1. **.NET API (`apps/api/Mahfazti.slnx`)**
   - .NET SDK `10.0.x` (`TargetFramework: net10.0` LTS).
   - Direct and transitive NuGet vulnerability scan (`dotnet list package --vulnerable --include-transitive`).
   - Release build and EF Core `migrations has-pending-model-changes` verification.
   - xUnit suite (`Mahfazti.UnitTests`, SQLite & EF InMemory; no live SQL Server required).
2. **Flutter Mobile (`apps/mobile`)**
   - Flutter `3.47.6` (Dart `3.13.5`, constraint `^3.10.1`), Java 17 (Temurin) for Android Gradle.
   - Uses `firebase_options.example.dart` and `google-services.example.json` in CI so real Firebase configs are never committed.
   - Unsigned `flutter build apk --debug` only; no signing keystores or store publishing.
3. **React Admin (`apps/admin`)**
   - Node.js `22` with `npm ci` (`package-lock.json`).
   - `oxlint`, `tsc -b --noEmit`, `vite build`, and `npm audit --audit-level=high`.
   - No automatic Vercel/hosting deployment from GitHub Actions.

---

## 4. Secrets & Variables

### Repository / Environment Variables (`Production` Environment & Repo)

| Name | Scope | Example Placeholder | Purpose |
| :--- | :--- | :--- | :--- |
| `ENABLE_PRODUCTION_DEPLOY` | Repository / Environment Variable | `false` (set `true` only when ready) | Kill-switch preventing accidental production deployments. |
| `PRODUCTION_API_URL` | `Production` Environment Variable | `https://your-site.runasp.net` | Base URL used for Environment link and `/health` verification. |
| `PRODUCTION_APPLIED_MIGRATION` | `Production` Environment Variable | `20261209201608_AddRecurringIncomeSourcesAndPayouts` | Latest EF Core migration ID confirmed applied to production DB. |

### Protected Secrets (`Production` Environment)

| Secret Name | Example Placeholder | Purpose |
| :--- | :--- | :--- |
| `MONSTERASP_WEBDEPLOY_SERVICE_URL` | `siteXXXXX.siteasp.net` | MonsterASP WMSVC host or endpoint URL. |
| `MONSTERASP_WEBDEPLOY_SITE_PATH` | `siteXXXXX` | IIS site / Web Deploy application path. |
| `MONSTERASP_WEBDEPLOY_USERNAME` | `siteXXXXX` | MonsterASP Web Deploy username. |
| `MONSTERASP_WEBDEPLOY_PASSWORD` | `<YOUR_WEBDEPLOY_PASSWORD>` | MonsterASP Web Deploy password (masked in logs). |

> **Server-Managed Files:** `appsettings.Production.json`, `firebase-adminsdk.json`, and `wwwroot/uploads/` are preserved on the MonsterASP server via MSDeploy `-enableRule:DoNotDeleteRule` and explicit `-skip` rules, and are never included in CI/CD artifacts.

---

## 5. Artifact Handling & Sanitation

- **API Publish Artifact (`mahfazti-api-release`)**: Explicitly strips `appsettings*.json`, `*firebase-adminsdk*.json`, `*.log`, `*.pubxml*`, `*.mdf`, `*.db`, and `*.sqlite`, and scans remaining `.json`/`.config` files for private key headers or API secret patterns before upload.
- **Mobile Debug APK (`mahfazti-mobile-debug-apk`)**: Unsigned debug build built against example Firebase placeholders.
- **Admin Build (`mahfazti-admin-dist`)**: Static `dist/` bundle excluding `.env*` and scanned for secret patterns.

---

## 6. Production Deployment & Manual Approval

Production deployment (`api-deploy-production.yml`) is **disabled by default** (`workflow_dispatch` only + `vars.ENABLE_PRODUCTION_DEPLOY == 'true'`).

When enabled and approved:
1. Configure **Required Reviewers** and **Deployment Branches** on the GitHub `Production` environment (`Development` is currently allowed; add `main` when ready to release from `main`).
2. Merge feature PRs into `Development` after all 5 CI checks pass (and later `Development` → `main` for production releases).
3. Run **Deploy API to MonsterASP (Production)** via `workflow_dispatch` on `Development` (with `confirm_development_deploy=true`) or `main`, providing:
   - `expected_sha`: target commit SHA (must match the current HEAD of the selected branch).
   - `confirmed_applied_migration`: exact EF Core migration ID confirmed applied on the production DB (must match both `PRODUCTION_APPLIED_MIGRATION` and the repository's latest migration; there is no boolean bypass).
   - `confirm_development_deploy`: `true` when deploying from `Development`.
4. Approve the deployment prompt in the `Production` environment.
5. The workflow verifies `.NET Build, Security Scan & Test` and `.NET Sanitized Publish Artifact` succeeded for `expected_sha`, enforces the fail-closed migration gate (plus optional read-only `__EFMigrationsHistory` verification when `PRODUCTION_DB_MIGRATION_CHECK_CONN` is configured), syncs via MSDeploy (`-enableRule:AppOffline`, `-enableRule:DoNotDeleteRule`, and `-skip` rules for `appsettings*.json`, `firebase-adminsdk.json`, `wwwroot\uploads`, `App_Data`, `DataProtection-Keys`, and `logs`), and verifies `GET /health` returns HTTP `200` with `status == "healthy"`.

---

## 7. Database Migration Procedure

1. **Never run automatic EF migrations from CI or app startup in Production.**
   - `apps/api/Mahfazti.Api/Program.cs` gates `db.Database.MigrateAsync()` and startup seeding behind `Database:AutoMigrateOnStartup` / `Database:AutoSeedOnStartup`, which default to `true` in non-Production environments and `false` in `Production`.
2. Back up the MonsterASP SQL Server database before applying any schema changes.
3. Generate an idempotent SQL script locally:
   ```bash
   dotnet ef migrations script <FROM_MIGRATION> <TO_MIGRATION> \
     --idempotent \
     --project apps/api/Mahfazti.Infrastructure \
     --startup-project apps/api/Mahfazti.Api \
     --output migration.sql
   ```
4. Review and execute `migration.sql` against the production database.
5. Update `PRODUCTION_APPLIED_MIGRATION` in GitHub to the new migration ID before running the deploy workflow.

---

## 8. Rollback Procedure

1. Identify the last known-good commit SHA on `main` (or download its `mahfazti-api-release` artifact).
2. If database schema changes were backward-incompatible, restore the pre-migration database backup first.
3. Re-run **Deploy API to MonsterASP (Production)** on `main` with `expected_sha` set to the last known-good SHA (or deploy the previous validated artifact manually via MonsterASP File Manager / Web Deploy).
4. Verify `GET /health` returns HTTP `200`.

---

## 9. Troubleshooting Failed CI Runs

- **NuGet Vulnerability Scan Failed**: Run `dotnet list apps/api/Mahfazti.slnx package --vulnerable --include-transitive` locally and upgrade affected direct or transitive packages.
- **EF Core Pending Model Changes Failed**: Run `dotnet ef migrations has-pending-model-changes --project apps/api/Mahfazti.Infrastructure --startup-project apps/api/Mahfazti.Api` locally and add a migration if the model changed.
- **Flutter Analyze / Test Failed**: Run `flutter analyze` and `flutter test` inside `apps/mobile` (ensure `firebase_options.dart` and `google-services.json` exist locally).
- **Admin Audit Failed**: Run `npm audit --audit-level=high` inside `apps/admin` and update vulnerable packages in `package.json` / `package-lock.json`.
