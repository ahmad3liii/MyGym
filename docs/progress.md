# LIFTRIQ Project Progress

## Phase 1 — Application foundation: Complete

- Added the LIFTRIQ app bootstrap and dark v0.5 design tokens.
- Added centralized `go_router` navigation with primary and secondary placeholder routes.
- Added English and Arabic ARB localization with RTL/LTR locale switching.
- Added the About route with package metadata and the developer link.
- Added focused foundation tests.

## Phase 2A — Database foundation and initial schema: Complete

### Implemented

- Added Drift/SQLite database initialization, one application-owned database instance, safe close on app teardown, schema version 1, and an explicit migration strategy.
- Enabled and verified SQLite foreign-key enforcement before normal database use.
- Implemented these tables from the approved [database design](./database-design.md):
  - `app_profile`
  - `personal_training_goals`
  - `muscle_groups`
  - `equipment`
  - `exercises`
  - `exercise_localizations`
  - `exercise_muscle_groups`
  - `exercise_equipment`
- Added data-layer DAOs for profile/goals and exercise-library data, including transactional relationship replacement.
- Exercise localization and relationship reads hide soft-deleted endpoints; transactional writes reject inactive endpoints without removing existing relationship rows.
- Added canonical lowercase UUID v4 generation and DAO validation for explicitly supplied IDs.
- Added the approved active-row partial unique indexes and exercise relationship indexes.
- Did not implement `exercise_media` or any Phase 2B features.

### Dependencies added

- Runtime: `drift` 2.31.0, `drift_flutter` 0.2.8, `uuid` 4.7.0.
- Development: `drift_dev` 2.31.0, `build_runner` 2.15.1.
- Generated Drift code with `dart run build_runner build`.

### Migrations and tests

- Schema version 1 creates the initial schema and indexes. No earlier app schema needs upgrading; unsupported future upgrade paths fail explicitly until defined.
- Added nine database tests for initialization/reopening, schema version, foreign keys, profile singleton and CRUD, goals and partial uniqueness, exercise/library CRUD and locale checks, composite keys and FK deletion policies, soft-delete visibility and restoration, inactive-endpoint rejection, canonical UUID validation, and transaction rollback.
- `dart format`: completed.
- `flutter analyze`: passed with no issues.
- `flutter test`: passed; all 14 database and existing widget tests passed.
- `flutter build apk --debug`: passed.

### Known limitations

- The database foundation and DAOs are ready, but feature repositories and UI integration remain out of scope for Phase 2A.
- The initial schema has no upgrade path from a previous released database; `onUpgrade` intentionally reports an error rather than attempting an undefined migration.
- Android debug compilation was verified. iOS compilation was not run because this work environment is Windows-based.
- Programs, workout sessions, cardio, timers, nutrition, media storage, and backup/restore remain unimplemented.

## Next step

Wait for owner review before starting Phase 2B.
