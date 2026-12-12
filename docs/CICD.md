# Mahfazti CI/CD Architecture & Operations Guide

## 1. Workflow Architecture

Mahfazti uses four independent GitHub Actions workflows in `.github/workflows/`:

| Workflow | File | Triggers | Purpose |
| :--- | :--- | :--- | :--- |
| **.NET API CI** | `.github/workflows/api-ci.yml` | `push`, `pull_request` (`Development`, `main`), `workflow_dispatch` | Restores, scans NuGet vulnerabilities, builds `Release`, checks EF Core model consistency, runs xUnit tests, and uploads a sanitized publish artifact. |
| **Flutter Mobile CI** | `.github/workflows/mobile-ci.yml` | `push`, `pull_request` (`Development`, `main`), `workflow_dispatch` | Stages CI-safe Firebase example configs, runs `flutter pub get`, `flutter gen-l10n`, `dart format` (non-blocking baseline), `flutter analyze`, `flutter test`, and builds an unsigned debug APK. |
| **React Admin Dashboard CI** | `.github/workflows/admin-ci.yml` | `push`, `pull_request` (`Development`, `main`), `workflow_dispatch` | Installs with `npm ci`, runs `oxlint`, `tsc -b --noEmit`, `vite build`, scans `dist/` for secrets/env files, runs `npm audit --audit-level=high`, and uploads `dist/`. |
| **Deploy API to MonsterASP** | `.github/workflows/api-deploy-production.yml` | `workflow_dispatch` on `Development` only (gated) | Manually triggered production deployment to MonsterASP via MSDeploy (WMSVC) with `Production` environment approval, SHA verification, live migration gate, and `/health` verification. |

> **Note:** Path filters are intentionally omitted from CI triggers so required branch protection status checks are never skipped on cross-cutting or workflow-only pull requests.

---

## 2. Branching Strategy

- **`Development`** — Active integration branch (repository default). Feature branches are created from `Development` and merged back via pull requests.
- **`main`** — Existing production branch. This deployment workflow does not run from `main`.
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
| `PRODUCTION_DB_MIGRATION_CHECK_CONN` | Set securely in GitHub | Read-only SQL Server connection string for querying `dbo.__EFMigrationsHistory`; required before deployment. |

> **Server-Managed Files:** `appsettings*.json`, `firebase-adminsdk.json`, `web.config`, `wwwroot/uploads/`, `App_Data/`, `DataProtection-Keys/`, and `logs/` are protected by MSDeploy `-enableRule:DoNotDeleteRule` and explicit `-skip` rules. The live file inventory must be verified before deployment.

---

## 5. Artifact Handling & Sanitation

- **API Publish Artifact (`mahfazti-api-release`)**: Explicitly strips `appsettings*.json`, `*firebase-adminsdk*.json`, `*.log`, `*.pubxml*`, `*.mdf`, `*.db`, and `*.sqlite`, and scans remaining `.json`/`.config` files for private key headers or API secret patterns before upload.
- **Mobile Debug APK (`mahfazti-mobile-debug-apk`)**: Unsigned debug build built against example Firebase placeholders.
- **Admin Build (`mahfazti-admin-dist`)**: Static `dist/` bundle excluding `.env*` and scanned for secret patterns.

---

## 6. Production Deployment & Manual Approval

Production deployment (`api-deploy-production.yml`) is **disabled by default** (`workflow_dispatch` only + `vars.ENABLE_PRODUCTION_DEPLOY == 'true'`).

When enabled and approved:
1. Keep the `Production` environment restricted to `Development` with its required reviewer.
2. Merge feature PRs into `Development` after all 5 CI checks pass.
3. Run **Deploy API to MonsterASP (Production)** via `workflow_dispatch` on `Development`, providing:
   - `expected_sha`: full target commit SHA (must equal the current `Development` HEAD).
   - `confirmed_applied_migration`: exact EF Core migration ID confirmed applied on the production DB (must match both `PRODUCTION_APPLIED_MIGRATION` and the repository's latest migration).
   - `confirm_development_deploy`: `true`.
4. Approve the deployment prompt in the `Production` environment.
5. The workflow verifies `.NET Build, Security Scan & Test` and `.NET Sanitized Publish Artifact` succeeded for `expected_sha`, requires a read-only SQL connection and compares the complete `dbo.__EFMigrationsHistory` migration set with the repository, syncs via MSDeploy (`-enableRule:AppOffline`, `-enableRule:DoNotDeleteRule`, and `-skip` rules for the server-managed paths above), and verifies `GET /health` returns HTTP `200` with `status == "healthy"`.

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
5. Run `SELECT [MigrationId] FROM [dbo].[__EFMigrationsHistory] ORDER BY [MigrationId];` using a read-only production SQL account. Compare every returned ID with the ordered migration files in `apps/api/Mahfazti.Infrastructure/Migrations`. Save dated evidence without connection strings or credentials.
6. Update `PRODUCTION_APPLIED_MIGRATION` in GitHub to the verified latest ID. Set `PRODUCTION_DB_MIGRATION_CHECK_CONN` as a `Production` environment secret with only SELECT access to migration history. Keep `ENABLE_PRODUCTION_DEPLOY=false` until all prerequisites below are verified.

---

## 8. Rollback Procedure

1. Save the last known-good deployed package and its commit SHA before the deployment.
2. If database schema changes were backward-incompatible, restore the pre-migration database backup first.
3. Restore the previous package manually through MonsterASP File Manager / Web Deploy; the workflow only accepts the current `Development` HEAD and cannot roll back to an older commit.
4. Verify `GET /health` returns HTTP `200`.

---

## 9. Troubleshooting Failed CI Runs

- **NuGet Vulnerability Scan Failed**: Run `dotnet list apps/api/Mahfazti.slnx package --vulnerable --include-transitive` locally and upgrade affected direct or transitive packages.
- **EF Core Pending Model Changes Failed**: Run `dotnet ef migrations has-pending-model-changes --project apps/api/Mahfazti.Infrastructure --startup-project apps/api/Mahfazti.Api` locally and add a migration if the model changed.
- **Flutter Analyze / Test Failed**: Run `flutter analyze` and `flutter test` inside `apps/mobile` (ensure `firebase_options.dart` and `google-services.json` exist locally).
- **Admin Audit Failed**: Run `npm audit --audit-level=high` inside `apps/admin` and update vulnerable packages in `package.json` / `package-lock.json`.

---

## 10. First Deployment Checklist (currently blocked)

1. In MonsterASP Control Panel, confirm this specific site supports .NET 10, the ASP.NET Core Module, Web Deploy publishing, and the WMSVC endpoint. Copy its exact publish service URL, site/application path, and publish username from the site's publish profile. Confirm the account can publish to the intended application path. Do not infer these values from public examples.
2. Inventory the live site's configuration and persistent paths through the hosting panel. Confirm that `appsettings*.json`, `firebase-adminsdk.json`, `wwwroot/uploads`, `App_Data`, `DataProtection-Keys`, and `logs` cover the actual paths; extend skip rules for any other persistent files before deployment. Keep an off-site copy of configuration and a restorable copy of the current application package.
3. Add the four `MONSTERASP_WEBDEPLOY_*` secrets above in GitHub Settings → Environments → Production → Environment secrets. Add `PRODUCTION_DB_MIGRATION_CHECK_CONN` there using a database login limited to reading `dbo.__EFMigrationsHistory`. Never paste these values into an issue, pull request, chat, or Actions input.
4. Verify the complete production migration history with the read-only query in section 7. If access is unavailable, stop here. A manually entered migration ID or GitHub variable does not prove the database state. Apply any missing migrations separately only after a backup and review; the deployment workflow never applies them.
5. Verify `Production` still requires a reviewer, limits deployments to `Development`, and has `ENABLE_PRODUCTION_DEPLOY=false`. Confirm all five required CI checks passed on the exact `Development` HEAD. Check that `GET /health` currently returns the expected JSON and record the result.
6. Prepare a rollback by saving the deployed package, configuration, and a database backup. Confirm the hosting panel can restore the previous package. Review the MSDeploy package locally for secrets and review a dry-run deployment plan against the actual site path before enabling deployment.
7. Only after the prerequisites have been independently verified, decide separately whether to enable `ENABLE_PRODUCTION_DEPLOY`. This document does not authorize changing that variable or running a production deployment.
