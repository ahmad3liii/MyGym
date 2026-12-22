# LIFTRIQ — Permanent Copilot Instructions

## Product context
- Product name: LIFTRIQ.
- Platforms: Android and iOS.
- Framework: Flutter / Dart.
- Local-first, offline-capable personal fitness application. Exactly one local user profile per installation.
- No remote backend, account system, cloud sync, or analytics service is part of the agreed scope.
- UI languages: Arabic and English with correct RTL/LTR support.
- The approved interface direction is Hybrid + Balanced, dark mode only for the initial release.
- Important visual distinction: the app icon/logo remains black and blue. In-app screens use the approved calm-but-vibrant v0.5 palette: dark blue-gray surfaces with turquoise, lime, and warm amber accents. Do not recolor the logo to match the UI palette.
- Do not use emojis in product UI. Use consistent semantic icons. Avoid generic AI-sounding greetings, filler copy, or claims that the app is AI-powered.
- About screen must show LIFTRIQ, the app version, “Developed by Ahmad Zian Ali”, and open https://lnk.bio/ahmad3liii when the developer name/link is tapped.

## Non-negotiable engineering principles
1. Prefer simple, explicit, modular code. Build a modular monolith, not microservices or a plugin framework.
2. Apply separation of concerns and dependency inversion. UI must not access Drift tables/DAOs directly.
3. Use feature-first organization. Each feature owns its presentation, domain contracts/models, and data implementation where applicable.
4. Use repositories as the source of truth for application data. Keep database and file-system details behind repository/data-source boundaries.
5. Use BLoC/Cubit for presentation state. Widgets should render state and dispatch user intent; do not put business logic or SQL in widgets.
6. Keep domain models immutable and independent of Flutter, Drift, and platform plugins.
7. Introduce use cases for meaningful business workflows or complex rules; do not create one trivial class per CRUD method merely for ceremony.
8. Use constructor injection and one composition root for dependency registration. Avoid service locators being called from widgets and avoid global mutable state.
9. Keep feature boundaries clear. Cross-feature coordination should use explicit application services/contracts rather than importing another feature's presentation layer.
10. Follow SOLID, DRY, KISS, and YAGNI pragmatically. Do not over-engineer speculative future features.
11. Make changes small and reviewable. Do not rewrite unrelated files or replace the architecture without explaining why.
12. Add or update tests with every behavior change. Never claim tests pass unless they were actually run.

## Proposed technical baseline
- Flutter stable and Dart version already selected by the repository. Never upgrade the Flutter/Dart SDK as part of feature work without explicit approval.
- State management: `flutter_bloc` / Cubit, selecting a package release compatible with the repository's actual Dart SDK.
- Persistence: SQLite through Drift and `drift_flutter`, with generated code checked in only where the repository's convention requires it.
- Navigation: `go_router` with a centralized route configuration.
- Localization: Flutter's official `gen_l10n` workflow with ARB files for `en` and `ar`; test RTL layout.
- IDs: UUIDs for persistent domain records.
- Dates/timestamps: store timestamps in UTC; format for the device locale/time zone only at presentation boundaries.
- Media: store image/video files in the app documents/support directory and store relative paths plus metadata in SQLite. Do not store large media BLOBs in SQLite.
- Backup/import/export: isolated backup module; versioned archive, authenticated encryption using a vetted library, manifest, media inventory, validation, transactional import, and clear user confirmation before restore.
- Use packages only when they solve a real requirement. Check package SDK compatibility and maintenance before adding dependencies.

## Data integrity rules
- Every mergeable persistent entity must have a stable UUID, `createdAt`, and `updatedAt` in UTC.
- Entities that can be deleted and later encountered in an older backup must use tombstones (`deletedAt`) rather than silent hard deletion, so deleted data is not resurrected during a merge.
- Merge rules:
  - different UUIDs: retain both records;
  - same UUID and equivalent canonical content: retain one record;
  - same UUID and different content: keep the record with the later `updatedAt`;
  - same UUID and same `updatedAt` but different content: use the backup manifest creation time as a deterministic tie-breaker, and record the conflict in an import report;
  - a tombstone wins over an older live version; a newer live edit may restore the record only if the product rule explicitly permits it.
- Import must be atomic: validate the archive and all referenced media before applying database changes; rollback on failure.
- Never overwrite the current database before a verified safety snapshot exists.
- Do not use filenames as identity. Verify media with UUID/content hash and keep references portable.

## UI and accessibility rules
- Build a reusable design system: colors, typography, spacing, radii, elevation, icon sizes, buttons, fields, cards, charts, and responsive layout primitives.
- No raw color literals scattered through feature widgets. Use centralized semantic design tokens.
- Avoid using color alone to communicate a state; pair it with text/icon/shape.
- Provide readable contrast, clear hierarchy, adequately sized touch targets, and visible focus/pressed states.
- Workout entry must be fast and usable with one hand. Prevent accidental loss of an active session.
- Timer behavior must remain reliable when the app is backgrounded; assess platform lifecycle and notification/alarm limitations before implementation.
- Treadmill UI must minimize interaction while the user is moving. Prioritize large legible information, safe controls, and audio/visual prompts that do not require prolonged attention.
- All user-facing strings must be localized; do not hardcode Arabic or English copy in widgets.

## Code quality and delivery checklist
Before considering a task complete:
1. Run `dart format` on changed Dart files.
2. Run `flutter analyze` and resolve new warnings/errors.
3. Run focused unit/widget tests, then the full test suite when practical.
4. Check Android and iOS compilation for platform-specific changes where environment permits.
5. Review database migration and backup compatibility implications.
6. Summarize changed files, behavior, tests actually run, and remaining limitations.

## Scope discipline
- Do not implement all product features in one giant change.
- Work in approved phases from `docs/implementation-roadmap.md`.
- First inspect the repository and present a concise implementation plan. Do not start a broad refactor until the plan is approved.
- Do not invent product behavior for unresolved requirements. Document the assumption and ask only when the decision materially affects data integrity or UX.
