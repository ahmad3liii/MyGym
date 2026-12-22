# LIFTRIQ — Architecture Decision Record (Initial)

**Status:** Approved architectural direction; exact package versions are resolved against the installed Flutter/Dart SDK during implementation.

## 1. Architectural style

Use a **feature-first modular monolith with pragmatic layered architecture**. The project is one mobile application and one local data store, divided into cohesive features. Do not introduce microservices, runtime plugin systems, or unnecessary abstraction layers.

The Flutter team recommends separating UI and data concerns, using repositories, unidirectional data flow, and immutable models. LIFTRIQ follows those principles while using BLoC/Cubit for presentation state and feature-first folders for code ownership.

## 2. Dependency direction

- Presentation depends on domain contracts/models and UI design-system components.
- Domain contains business rules and pure Dart models; it must not import Flutter, Drift, or platform plugins.
- Data implements domain repository contracts and depends on Drift, file storage, and platform adapters.
- The app composition root wires implementations to interfaces.
- Core contains cross-cutting infrastructure and shared UI primitives, not feature-specific business rules.

No dependency from `core` to a feature's presentation layer is allowed.

## 3. Proposed folder structure

```text
lib/
  main.dart
  app/
    app.dart
    bootstrap.dart
    router/
      app_router.dart
      route_names.dart
    localization/
    theme/
  core/
    design_system/
      tokens/
      theme/
      components/
    database/
      app_database.dart
      migrations/
    di/
    errors/
    files/
    logging/
    utils/
  features/
    dashboard/
      data/
      domain/
      presentation/
    exercise_library/
      data/
      domain/
      presentation/
    training_programs/
      data/
      domain/
      presentation/
    workout_sessions/
      data/
      domain/
      presentation/
    timers/
      data/
      domain/
      presentation/
    cardio_treadmill/
      data/
      domain/
      presentation/
    progress_analytics/
      data/
      domain/
      presentation/
    body_tracking/
      data/
      domain/
      presentation/
    nutrition_hydration/
      data/
      domain/
      presentation/
    backup_restore/
      data/
      domain/
      presentation/
    settings_about/
      data/
      domain/
      presentation/
assets/
  branding/
  exercise_media/
  fonts/
l10n/
test/
  unit/
  widget/
  integration/
```

Only create a feature folder when work on that feature begins. Avoid empty placeholder trees for every future idea.

## 4. Responsibilities

### App layer
Application bootstrap, app-wide router, localization delegates, theme selection, dependency composition, and lifecycle integration.

### Core layer
Cross-cutting services and primitives: Drift database setup/migrations, typed errors, file storage abstraction, logging, design tokens, shared UI components, and dependency registration.

### Feature layer
Each feature contains only what it owns:
- `presentation`: pages, reusable feature widgets, Cubit/BLoC, and view state;
- `domain`: immutable entities/value objects, repository interfaces, and meaningful use cases/policies;
- `data`: Drift DAO adapters, data models/mappers, and repository implementations.

Keep repositories as the source of truth. Do not allow widgets or Cubits to issue SQL directly.

## 5. Technology choices

| Concern | Direction | Notes |
|---|---|---|
| UI | Flutter Material 3 with custom theme | Dark-only for first release |
| State | flutter_bloc / Cubit | Pick a version compatible with actual Dart SDK |
| Local DB | SQLite + Drift | Schema migrations and transactions |
| Routing | go_router | Central route table and nested shell navigation |
| Localization | gen_l10n + ARB | Arabic and English, RTL validation |
| IDs | UUID | Stable identity across backup/restore |
| Media | App-managed files + DB metadata | No media BLOBs in SQLite |
| Backup | Versioned archive + authenticated encryption | Validate before transaction; include media |

Resolve exact dependency versions only after checking `flutter --version` and `dart --version`. Do not run broad major-version upgrades.

## 6. Database and entity conventions

Every mergeable entity has:
- `id` UUID (primary key);
- `created_at` UTC timestamp;
- `updated_at` UTC timestamp;
- `deleted_at` nullable UTC timestamp for soft deletion where records can be removed.

Use foreign keys and indexes for relationship/query paths. Keep the schema normalized; introduce derived summaries/materialized aggregates only when profiling justifies them. Store measurement units explicitly or normalize values internally with a clear conversion boundary.

Initial likely entity families:
- profile/preferences/goals;
- muscle groups/equipment/exercises/exercise media;
- programs/program weeks/days/exercise prescriptions;
- workout sessions/exercise entries/sets/superset groups;
- cardio sessions/treadmill segments/timer presets;
- body measurements/progress photos;
- nutrition entries/macros/water/sleep;
- personal records and generated analytics snapshots only if needed;
- media assets and backup/import metadata.

Do not finalize tables until the ERD and feature workflows are reviewed.

## 7. Backup and merge policy

### Archive design
A backup file uses a documented, versioned manifest containing format version, app version, export timestamp (UTC), schema version, profile ID, record counts, and media manifest. Bundle a consistent database snapshot and referenced media files. Use safe relative paths; reject path traversal, unknown archive entries, oversized/decompression-bomb archives, missing files, bad hashes, and unsupported future format versions.

Encrypt/authenticate the backup using a vetted cryptographic package and a password-based key derivation function. Do not invent cryptographic algorithms or roll custom crypto. Never persist the backup password in plaintext.

### Merge rules
1. Different UUIDs are distinct records and both are retained.
2. Same UUID and same canonical payload: retain one.
3. Same UUID and differing payload: select the later `updated_at`.
4. Same UUID and equal `updated_at` but differing payload: use the newer backup manifest export timestamp as deterministic tie-breaker and report the conflict.
5. Tombstones prevent deleted records from reappearing from older backups.
6. Validate first, then apply data and media changes atomically or through a staged import with rollback/recovery.
7. Produce an import summary: inserted, updated, duplicates skipped, tombstones applied, conflicts resolved, media added/skipped, and any failures.

### Replace rules
Require explicit confirmation. Create and verify a recovery snapshot of current data before replacement. Never silently replace.

## 8. Extension rules

Future functionality should be added by:
- adding a focused feature or extending an existing feature;
- defining the domain contract before choosing storage/UI details;
- keeping data-source implementations behind repositories;
- using explicit events/application services for cross-feature coordination;
- versioning database and backup formats;
- adding migration, repository, domain, and widget tests.

Do not add abstract interfaces where there is only one simple implementation and no meaningful boundary. Add an interface when it protects domain logic from infrastructure, supports testing, or creates a real extension point.

## 9. Non-functional requirements

- Offline-first for all agreed core features.
- No remote account/backend dependency.
- Database operations should be transactional and must not block the UI thread for large work.
- UI should remain responsive for large media libraries and historical datasets.
- Media imports should be staged, compressed where appropriate, and have recoverable failures.
- Arabic RTL and English LTR must be tested at multiple screen sizes.
- Treadmill mode prioritizes legibility and safety over decoration.
- Avoid data loss: autosave workout set changes and recover interrupted sessions.
