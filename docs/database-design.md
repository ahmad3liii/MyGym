# LIFTRIQ — Local Database Architecture Proposal

**Status:** Proposed; awaiting owner approval  
**Scope:** Design only for Phase 2 and later feature phases  
**Persistence:** SQLite through Drift

## 1. Design summary

The database will be a normalized, local-first Drift schema organized around the existing feature boundaries:

- One installation has exactly one profile.
- Stable UUID strings are the identity of mergeable records.
- UTC integer timestamps (milliseconds) are used for `created_at` and `updated_at`.
- Foreign keys are explicit and SQLite foreign-key enforcement is enabled.
- Multi-record operations use Drift transactions.
- Mergeable entities use soft deletion (`deleted_at`) to prevent stale backups from restoring deleted data.
- Large media payloads remain in app-managed files. SQLite stores media metadata: SHA-256 `content_hash` is immutable physical-content identity, while `relative_path` and `integrity_status` are mutable operational metadata updated under the media lifecycle rules.
- Repositories are the source of truth. Widgets and Cubits do not access Drift tables or DAOs directly.

Canonical units are stored at the lowest stable boundary:

| Quantity | Canonical storage |
|---|---|
| Weight | kilograms as REAL |
| Distance | meters as REAL |
| Height | centimeters as REAL |
| Speed | kilometers/hour as REAL |
| Time/duration | milliseconds as INTEGER |
| Temperature | optional Celsius as REAL |
| Calories/energy | kcal as REAL |
| Macronutrients | grams as REAL |
| Body and limb dimensions | centimeters as REAL |

Human-readable display and locale-specific unit conversion belong at presentation boundaries.

## Change log

| Area | Correction |
|---|---|
| Profile merge | Defined canonical local-profile reconciliation and mapping of imported profile references |
| Conflict merge | Replaced backup-export tie-breaking with lossless conflict staging; candidates are recoverable records |
| Tombstones | Defined symmetric newer-tombstone and newer-live precedence rules |
| Relational integrity | Added same-template/same-session group validation and merge-wide FK validation |
| Scheduling | Added optional schedule linkage to sessions and clarified multiple sessions per date |
| Set modeling | Separated set classification, muscular-failure state, and ordered drop stages |
| Treadmill | Separated actual cardio, guided templates/phases, virtual journeys/checkpoints, and cues |
| Localization | Added locale-specific exercise names and instructions with fallback |
| Media lifecycle | Normalized physical blobs, SHA-256 deduplication, logical asset UUIDs, compression, thumbnails, and integrity |
| Consistency | Added UUID canonical form, calendar-date, timer config version, goals, PR source, and migration dependency rules |
| Final consistency | Normalized media blobs and program goals, corrected ERD cardinalities, strengthened workout/PR constraints, and clarified session and timer lifecycle |
| Final validation | Completed ERD/FK coverage, millisecond duration names, soft-delete partial uniqueness, canonical goals, and conflict timestamp naming |
| Owner corrections | Removed duplicate ERD edges, corrected mandatory media cardinalities, completed partial unique indexes, restored exact workout-group rules, clarified local calendar interpretation, and constrained profile/media lifecycle |
| Final consistency | Corrected thumbnail cardinality, clarified PR/session linkage, normalized progress-photo and physical-media uniqueness, and added owner/schedule invariants |
| Final profile/media correction | Removed profile tombstones, clarified generic-template profile ownership, strengthened PR source/session and schedule resolution rules, standardized blob rehydration and conflict uniqueness |
| Minimal consistency | Clarified profile editability, thumbnail physical retention, effective program-day resolution, and standalone program-template sessions |
| Final architecture consistency | Corrected migration dependency order, clarified profile-independent exercise references, finalized media metadata semantics, persisted resolved template provenance, and timestamped immutable exercise join records |

## 2. Entity relationship diagram

```mermaid
erDiagram
    APP_PROFILE ||--o{ PERSONAL_TRAINING_GOALS : has
    APP_PROFILE ||--o{ TRAINING_PROGRAMS : owns
    TRAINING_PROGRAMS ||--o{ PROGRAM_GOALS : defines
    TRAINING_PROGRAMS o|--o{ WORKOUT_TEMPLATES : may_own
    APP_PROFILE ||--o{ WORKOUT_TEMPLATES : owns
    APP_PROFILE ||--o{ TRAINING_SCHEDULES : owns
    APP_PROFILE ||--o{ TIMER_PRESETS : owns
    APP_PROFILE ||--o{ TIMER_RUNS : owns
    APP_PROFILE ||--o{ CARDIO_SESSIONS : owns
    APP_PROFILE ||--o{ CARDIO_GUIDED_TEMPLATES : owns
    APP_PROFILE ||--o{ VIRTUAL_JOURNEYS : owns
    APP_PROFILE ||--o{ NUTRITION_GOALS : owns
    APP_PROFILE ||--o{ PERSONAL_RECORDS : achieves
    APP_PROFILE ||--o{ WORKOUT_SESSIONS : owns
    APP_PROFILE ||--o{ BODY_MEASUREMENTS : has
    APP_PROFILE ||--o{ PROGRESS_PHOTOS : has
    APP_PROFILE ||--o{ MEAL_ENTRIES : logs
    APP_PROFILE ||--o{ WATER_ENTRIES : logs
    APP_PROFILE ||--o{ SLEEP_RECORDS : logs
    APP_PROFILE ||--o{ RECOVERY_RECORDS : logs

    MUSCLE_GROUPS ||--o{ EXERCISE_MUSCLE_GROUPS : classified_by
    EQUIPMENT ||--o{ EXERCISE_EQUIPMENT : required_for
    EXERCISES ||--o{ EXERCISE_MUSCLE_GROUPS : targets
    EXERCISES ||--o{ EXERCISE_EQUIPMENT : uses
    EXERCISES ||--o{ EXERCISE_MEDIA : has

    TRAINING_PROGRAMS ||--o{ PROGRAM_WEEKS : contains
    PROGRAM_WEEKS ||--o{ PROGRAM_DAYS : contains
    WORKOUT_TEMPLATES o|--o{ PROGRAM_DAYS : may_prescribe
    TRAINING_PROGRAMS ||--o{ TRAINING_SCHEDULES : may_schedule
    TRAINING_SCHEDULES }o--o| PROGRAM_WEEKS : may_target
    TRAINING_SCHEDULES }o--o| PROGRAM_DAYS : may_target
    TRAINING_SCHEDULES o|--o{ WORKOUT_SESSIONS : may_link
    WORKOUT_TEMPLATES o|--o{ WORKOUT_SESSIONS : may_create
    PROGRAM_DAYS o|--o{ WORKOUT_SESSIONS : may_reference
    WORKOUT_TEMPLATES ||--o{ TEMPLATE_GROUPS : contains
    TEMPLATE_GROUPS o|--o{ TEMPLATE_EXERCISES : may_contain
    TEMPLATE_EXERCISES ||--o{ TEMPLATE_SETS : contains
    TEMPLATE_SETS ||--o{ DROP_STAGES : may_define
    EXERCISES ||--o{ TEMPLATE_EXERCISES : referenced_by
    EXERCISES ||--o{ EXERCISE_LOCALIZATIONS : localized_as

    WORKOUT_SESSIONS ||--o{ SESSION_EXERCISES : contains
    WORKOUT_SESSIONS ||--o{ SESSION_EXERCISE_GROUPS : contains
    SESSION_EXERCISE_GROUPS o|--o{ SESSION_EXERCISES : may_group
    SESSION_EXERCISES ||--o{ SESSION_SETS : contains
    SESSION_EXERCISES ||--o{ REST_PERIODS : may_have
    SESSION_SETS ||--o{ SESSION_DROP_STAGES : may_record
    EXERCISES ||--o{ SESSION_EXERCISES : recorded_for
    WORKOUT_SESSIONS o|--o{ TIMER_RUNS : may_use
    TIMER_PRESETS o|--o{ TIMER_RUNS : may_create

    EXERCISES ||--o{ PERSONAL_RECORDS : achieves
    SESSION_SETS o|--o{ PERSONAL_RECORDS : source_of
    WORKOUT_SESSIONS o|--o{ PERSONAL_RECORDS : may_source
    WORKOUT_SESSIONS o|--o{ CARDIO_SESSIONS : may_include
    CARDIO_SESSIONS ||--o{ TREADMILL_SEGMENTS : contains
    CARDIO_GUIDED_TEMPLATES ||--o{ CARDIO_GUIDED_PHASES : contains
    CARDIO_GUIDED_PHASES o|--o{ AUDIO_CUE_REFERENCES : may_reference
    CARDIO_GUIDED_TEMPLATES o|--o{ CARDIO_SESSIONS : may_guide
    VIRTUAL_JOURNEYS ||--o{ JOURNEY_CHECKPOINTS : contains
    VIRTUAL_JOURNEYS o|--o{ CARDIO_SESSIONS : may_track
    MEDIA_ASSETS o|--o{ VIRTUAL_JOURNEYS : cover
    JOURNEY_CHECKPOINTS o|--o{ AUDIO_CUE_REFERENCES : may_reference
    MEDIA_ASSETS o|--o{ JOURNEY_CHECKPOINTS : may_illustrate
    MEDIA_ASSETS ||--o{ AUDIO_CUE_REFERENCES : provides

    MEDIA_BLOBS ||--o{ MEDIA_ASSETS : original_blob
    MEDIA_BLOBS o|--o{ MEDIA_ASSETS : compressed_blob
    MEDIA_ASSETS ||--o| MEDIA_THUMBNAILS : may_have
    MEDIA_BLOBS ||--o{ MEDIA_THUMBNAILS : may_source
    MEDIA_ASSETS ||--o{ EXERCISE_MEDIA : referenced_by
    MEDIA_ASSETS ||--o{ PROGRESS_PHOTOS : stored_as
    MEAL_ENTRIES ||--o{ MEAL_ITEMS : contains

    APP_PROFILE ||--o{ BACKUP_OPERATIONS : owns
    BACKUP_OPERATIONS ||--o{ IMPORT_CONFLICTS : reports
    BACKUP_OPERATIONS ||--o{ RECOVERY_SNAPSHOTS : creates
```

## 3. Table definitions

### 3.1 Profile and goals

| Table | Columns and constraints |
|---|---|
| `app_profile` | `id TEXT PK`, `singleton_key INTEGER NOT NULL UNIQUE CHECK(singleton_key = 1)`, `display_name TEXT NOT NULL`, `birth_date TEXT NULL`, `height_cm REAL NULL`, `preferred_language TEXT NOT NULL`, `preferred_weight_unit TEXT NOT NULL`, `preferred_distance_unit TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL` |
| `personal_training_goals` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `goal_type TEXT NOT NULL CHECK(goal_type IN ('hypertrophy','strength','fat_loss','fitness','hypertrophy_strength'))`, `target_value REAL NULL`, `target_unit TEXT NULL`, `target_date TEXT NULL`, `status TEXT NOT NULL`, `priority INTEGER NOT NULL DEFAULT 0 CHECK(priority >= 0)`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `program_goals` | `id TEXT PK`, `program_id TEXT NOT NULL FK -> training_programs(id) ON DELETE CASCADE`, `goal_type TEXT NOT NULL CHECK(goal_type IN ('hypertrophy','strength','fat_loss','fitness','hypertrophy_strength'))`, `target_value REAL NULL`, `target_unit TEXT NULL`, `status TEXT NOT NULL`, `priority INTEGER NOT NULL CHECK(priority >= 0)`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |

The profile has one stable canonical identity and can exist only once because of `singleton_key`. It is not immutable: user-facing profile attributes remain editable and mergeable using the same `updated_at` and equal-timestamp conflict rules as other mergeable records.

Profile merge identity is not inferred from profile fields or the install that created a backup:

- Each installation keeps one canonical local `app_profile.id`.
- The canonical ID is the profile ID already stored locally after the first successful initialization.
- Every imported profile row is parsed as profile data, never as a second profile record. It is mapped to the local canonical profile ID before relationship rows are imported.
- Imported `personal_training_goals.profile_id` and every imported row that points to an installation profile are rewritten to the canonical local ID inside the merge transaction.
- If the local and imported profile payload differ, keep the profile with the newer `updated_at`.
- If both profile versions have equal `updated_at` and differ, preserve both complete payload candidates in conflict staging rather than selecting the backup export time. The local profile remains active until a deterministic owner decision is available.
- The profile's `singleton_key` remains `1` in the canonical row. Duplicate profile UUIDs are never inserted.

The one-profile rule applies to mergeable profile fields and their FK graph. It does not prevent preservation of multiple historical goal or measurement UUIDs.

The canonical `app_profile` row cannot be soft-deleted or restored as an ordinary mergeable record. Ordinary profile deletion is prohibited. A full profile reset is a separate explicit destructive operation that removes or replaces local profile state and requires user confirmation; it is not represented by `deleted_at`.

Personal goals belong only to the profile. Programs have independent `program_goals` rows, ordered by a non-negative explicit priority. Priority uniqueness is per program; the same priority may be reused across different programs. There is no singular `goal_type` on `training_programs`; a program may define no, one, or many goals.

The initial canonical personal and program goal values are `hypertrophy`, `strength`, `fat_loss`, `fitness`, and `hypertrophy_strength`. Goal text is an enum/domain vocabulary, not a localized exercise or profile name.

The optional `sex` profile field is excluded from the initial schema unless a later approved feature documents a requirement. It is not needed by the current goal or workout model.

### 3.2 Exercise library

| Table | Columns and constraints |
|---|---|
| `muscle_groups` | `id TEXT PK`, `name_key TEXT NOT NULL`, `region TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `equipment` | `id TEXT PK`, `name_key TEXT NOT NULL`, `category TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `exercises` | `id TEXT PK`, `name TEXT NOT NULL`, `name_normalized TEXT NOT NULL`, `exercise_type TEXT NOT NULL`, `default_measure_type TEXT NOT NULL`, `instructions TEXT NULL`, `is_custom INTEGER NOT NULL CHECK(is_custom IN (0,1))`, `source TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `exercise_localizations` | `id TEXT PK`, `exercise_id TEXT NOT NULL FK -> exercises(id) ON DELETE CASCADE`, `locale TEXT NOT NULL`, `localized_name TEXT NOT NULL`, `localized_instructions TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL`, CHECK(locale IN ('en','ar')) |
| `exercise_muscle_groups` | `exercise_id TEXT NOT NULL FK -> exercises(id) ON DELETE CASCADE`, `muscle_group_id TEXT NOT NULL FK -> muscle_groups(id) ON DELETE RESTRICT`, `role TEXT NOT NULL`, `created_at INTEGER NOT NULL`, PRIMARY KEY(exercise_id, muscle_group_id, role) |
| `exercise_equipment` | `exercise_id TEXT NOT NULL FK -> exercises(id) ON DELETE CASCADE`, `equipment_id TEXT NOT NULL FK -> equipment(id) ON DELETE RESTRICT`, `created_at INTEGER NOT NULL`, PRIMARY KEY(exercise_id, equipment_id) |
| `exercise_media` | `exercise_id TEXT NOT NULL FK -> exercises(id) ON DELETE CASCADE`, `media_asset_id TEXT NOT NULL FK -> media_assets(id) ON DELETE RESTRICT`, `sort_order INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, PRIMARY KEY(exercise_id, media_asset_id), UNIQUE(exercise_id, sort_order) |

`exercise_muscle_groups`, `exercise_equipment`, and `exercise_media` are non-mergeable relationship rows with natural composite primary keys. They have `created_at` for relationship provenance, but no independent UUID, `updated_at`, or `deleted_at`. The `exercise_media.sort_order` value may be reordered transactionally; its `created_at` remains the association's creation time. A meaningful relationship change or reorder updates the owning exercise's `updated_at` in the same transaction.

`exercises.name` and `exercises.instructions` are legacy-neutral fallback fields for rows without a locale-specific entry; they must not become independent exercise identities. `exercise_localizations` is keyed by `(exercise_id, locale)`, with approved initial locales `en` and `ar`.

Lookup rule: exact locale, then English fallback, then Arabic fallback, then stored neutral fallback fields. Partial translations are valid. User-created exercises retain the same UUID and can add or update only the supported locales.

Starter, imported, and custom names keep seed identity in `source` and do not use names as identity.

### 3.3 Training programs and templates

| Table | Columns and constraints |
|---|---|
| `training_programs` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `name TEXT NOT NULL`, `description TEXT NULL`, `status TEXT NOT NULL`, `start_date TEXT NULL`, `end_date TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `program_weeks` | `id TEXT PK`, `program_id TEXT NOT NULL FK -> training_programs(id) ON DELETE CASCADE`, `week_number INTEGER NOT NULL`, `name TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `program_days` | `id TEXT PK`, `week_id TEXT NOT NULL FK -> program_weeks(id) ON DELETE CASCADE`, `day_number INTEGER NOT NULL`, `name TEXT NULL`, `is_rest_day INTEGER NOT NULL CHECK(is_rest_day IN (0,1))`, `template_id TEXT NULL FK -> workout_templates(id) ON DELETE SET NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `training_schedules` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `program_id TEXT NOT NULL FK -> training_programs(id) ON DELETE CASCADE`, `week_id TEXT NULL FK -> program_weeks(id) ON DELETE RESTRICT`, `scheduled_date TEXT NOT NULL`, `program_day_id TEXT NULL FK -> program_days(id) ON DELETE SET NULL`, `status TEXT NOT NULL CHECK(status IN ('planned','completed','cancelled','skipped'))`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL`, INDEX(profile_id, scheduled_date, status) |
| `workout_templates` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `program_id TEXT NULL FK -> training_programs(id) ON DELETE SET NULL`, `name TEXT NOT NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `template_groups` | `id TEXT PK`, `template_id TEXT NOT NULL FK -> workout_templates(id) ON DELETE CASCADE`, `group_type TEXT NOT NULL`, `sort_order INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL`, CHECK(group_type IN ('single','superset','triset','giant_set')) |
| `template_exercises` | `id TEXT PK`, `template_id TEXT NOT NULL FK -> workout_templates(id) ON DELETE CASCADE`, `group_id TEXT NULL FK -> template_groups(id) ON DELETE CASCADE`, `exercise_id TEXT NOT NULL FK -> exercises(id) ON DELETE RESTRICT`, `sort_order INTEGER NOT NULL`, `target_rest_ms INTEGER NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `template_sets` | `id TEXT PK`, `template_exercise_id TEXT NOT NULL FK -> template_exercises(id) ON DELETE CASCADE`, `set_number INTEGER NOT NULL`, `set_type TEXT NOT NULL`, `target_reps INTEGER NULL`, `target_weight_kg REAL NULL`, `target_rpe REAL NULL`, `target_rir INTEGER NULL`, `target_duration_ms INTEGER NULL`, `target_distance_m REAL NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `drop_stages` | `id TEXT PK`, `template_set_id TEXT NOT NULL FK -> template_sets(id) ON DELETE CASCADE`, `stage_number INTEGER NOT NULL`, `target_reps INTEGER NULL`, `target_weight_kg REAL NULL`, `target_duration_ms INTEGER NULL`, `target_distance_m REAL NULL`, `rest_ms INTEGER NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |

Supersets, trisets, and giant sets share `template_groups` and `session_exercise_groups`; group membership is explicit instead of duplicating set logic. `set_type` classifies planned or performed sets as `warm_up`, `working`, `drop`, `amrap`, `failure`, or future approved values. It does not imply that muscular failure occurred.

An optional `drop_stages` row set belongs to one template set. Each stage preserves its ordered stage number and target weight, repetitions, duration, or distance. Drop stages are plans only. Drop stages are valid only when their parent `template_set.set_type = 'drop'` or `session_set.set_type = 'drop'`. This is checked transactionally at insert/update and before merge.

`set_type` records programmed/observed set classification. For session sets, `set_type = 'failure'` means failure was programmed or selected as a set class, while `reached_muscular_failure` separately records whether the user actually reached muscular failure. These fields must not be inferred from one another.

Exercise-count rules are validated transactionally for both template and session group owners:

| Group type | Required exercise count |
|---|---:|
| `single` | Exactly 1 |
| `superset` | Exactly 2 |
| `triset` | Exactly 3 |
| `giant_set` | At least 4 |

Group cardinality counts only active `template_exercises` or `session_exercises` (`deleted_at IS NULL`). A group update that finishes outside these limits is rejected. A transaction may temporarily contain an incomplete group while membership is being constructed; the enclosing transaction must validate the final count before commit. Ungrouped exercises are valid and must have `group_id = NULL`.

### 3.4 Workout sessions

| Table | Columns and constraints |
|---|---|
| `workout_sessions` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `template_id TEXT NULL FK -> workout_templates(id) ON DELETE SET NULL`, `schedule_id TEXT NULL FK -> training_schedules(id) ON DELETE SET NULL`, `program_day_id TEXT NULL FK -> program_days(id) ON DELETE SET NULL`, `name TEXT NULL`, `status TEXT NOT NULL CHECK(status IN ('active','paused','completed','abandoned'))`, `started_at INTEGER NOT NULL`, `finished_at INTEGER NULL`, `paused_duration_ms INTEGER NOT NULL DEFAULT 0`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `session_exercise_groups` | `id TEXT PK`, `session_id TEXT NOT NULL FK -> workout_sessions(id) ON DELETE CASCADE`, `group_type TEXT NOT NULL`, `sort_order INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL`, CHECK(group_type IN ('single','superset','triset','giant_set')) |
| `session_exercises` | `id TEXT PK`, `session_id TEXT NOT NULL FK -> workout_sessions(id) ON DELETE CASCADE`, `group_id TEXT NULL FK -> session_exercise_groups(id) ON DELETE CASCADE`, `exercise_id TEXT NOT NULL FK -> exercises(id) ON DELETE RESTRICT`, `sort_order INTEGER NOT NULL`, `rest_ms INTEGER NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `session_sets` | `id TEXT PK`, `session_exercise_id TEXT NOT NULL FK -> session_exercises(id) ON DELETE CASCADE`, `set_number INTEGER NOT NULL`, `set_type TEXT NOT NULL`, `completed INTEGER NOT NULL CHECK(completed IN (0,1))`, `reached_muscular_failure INTEGER NOT NULL DEFAULT 0 CHECK(reached_muscular_failure IN (0,1))`, `reps INTEGER NULL`, `weight_kg REAL NULL`, `duration_ms INTEGER NULL`, `distance_m REAL NULL`, `rpe REAL NULL CHECK(rpe IS NULL OR rpe BETWEEN 1 AND 10)`, `rir INTEGER NULL CHECK(rir IS NULL OR rir BETWEEN 0 AND 10)`, `completed_at INTEGER NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `session_drop_stages` | `id TEXT PK`, `session_set_id TEXT NOT NULL FK -> session_sets(id) ON DELETE CASCADE`, `stage_number INTEGER NOT NULL`, `completed INTEGER NOT NULL CHECK(completed IN (0,1))`, `reached_muscular_failure INTEGER NOT NULL DEFAULT 0 CHECK(reached_muscular_failure IN (0,1))`, `reps INTEGER NULL`, `weight_kg REAL NULL`, `duration_ms INTEGER NULL`, `distance_m REAL NULL`, `rpe REAL NULL CHECK(rpe IS NULL OR rpe BETWEEN 1 AND 10)`, `rir INTEGER NULL CHECK(rir IS NULL OR rir BETWEEN 0 AND 10)`, `completed_at INTEGER NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `rest_periods` | `id TEXT PK`, `session_exercise_id TEXT NOT NULL FK -> session_exercises(id) ON DELETE CASCADE`, `started_at INTEGER NOT NULL`, `ended_at INTEGER NULL`, `planned_ms INTEGER NULL`, `elapsed_ms INTEGER NOT NULL DEFAULT 0`, `source TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |

Set values permit resistance, duration, or distance. `RPE` and `RIR` are optional and may be set independently. `workout_sessions.status` is restricted to active, paused, completed, or abandoned. Planning state belongs to `training_schedules`.

Multiple sessions may be created for the same calendar date. There is no unique constraint on `(scheduled_date)` or `(schedule_id)`. A session may reference one schedule row, and a schedule row may have zero or many completed or active sessions. `schedule_id` is optional so ad-hoc sessions remain valid.

Actual workout sessions use only `active`, `paused`, `completed`, or `abandoned`; no session status of `planned` or `scheduled` is permitted. Planned workouts belong exclusively to `training_schedules`.

`started_at` is the UTC timestamp at which the actual session first became active. It is not the planned calendar date. `finished_at` is the UTC timestamp for completed or abandoned end state and remains NULL for active or paused sessions. `scheduled_date` is a local calendar date (`YYYY-MM-DD`) and is not converted to UTC at storage time. Locale affects language and date formatting, not timezone; preserve an IANA timezone identifier with schedule records only if cross-device intended calendar interpretation requires it. Multiple schedules may share a date.

Template resolution and session provenance:

- When a session is created with an explicit `template_id`, that ID is persisted in `workout_sessions.template_id`.
- When no explicit template is supplied but the effective program day has an assigned template, resolve that template and persist its ID in `workout_sessions.template_id` during session creation.
- If no template is selected or available, `template_id` remains NULL.
- Resolving and persisting the template ID and copying the selected template's exercise/set structure into the session must occur in the same transaction.
- The copied `session_exercises` and `session_sets` are the session's historical snapshot. Later edits to the source template must not rewrite an existing session's exercises, set targets, or recorded performance.
- `template_id` remains provenance for the source template; the copied session rows remain authoritative for the actual session.

### 3.5 Cardio, treadmill, and timers

| Table | Columns and constraints |
|---|---|
| `cardio_sessions` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `workout_session_id TEXT NULL FK -> workout_sessions(id) ON DELETE SET NULL`, `guided_template_id TEXT NULL FK -> cardio_guided_templates(id) ON DELETE SET NULL`, `journey_id TEXT NULL FK -> virtual_journeys(id) ON DELETE SET NULL`, `activity_type TEXT NOT NULL`, `status TEXT NOT NULL`, `started_at INTEGER NOT NULL`, `finished_at INTEGER NULL`, `duration_ms INTEGER NULL`, `distance_m REAL NULL`, `calories_kcal REAL NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `treadmill_segments` | `id TEXT PK`, `cardio_session_id TEXT NOT NULL FK -> cardio_sessions(id) ON DELETE CASCADE`, `segment_number INTEGER NOT NULL`, `started_at INTEGER NOT NULL`, `duration_ms INTEGER NOT NULL`, `distance_m REAL NULL`, `speed_kph REAL NULL`, `incline_percent REAL NULL`, `heart_rate_bpm INTEGER NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `timer_presets` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `name TEXT NOT NULL`, `timer_type TEXT NOT NULL`, `configuration_json TEXT NOT NULL`, `configuration_version INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `timer_runs` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `preset_id TEXT NULL FK -> timer_presets(id) ON DELETE SET NULL`, `workout_session_id TEXT NULL FK -> workout_sessions(id) ON DELETE SET NULL`, `timer_type TEXT NOT NULL`, `started_at INTEGER NOT NULL`, `ended_at INTEGER NULL`, `elapsed_ms INTEGER NOT NULL DEFAULT 0`, `configuration_json TEXT NOT NULL`, `configuration_version INTEGER NOT NULL`, `status TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `cardio_guided_templates` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `name TEXT NOT NULL`, `activity_type TEXT NOT NULL`, `description TEXT NULL`, `configuration_version INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `cardio_guided_phases` | `id TEXT PK`, `template_id TEXT NOT NULL FK -> cardio_guided_templates(id) ON DELETE CASCADE`, `phase_number INTEGER NOT NULL`, `phase_type TEXT NOT NULL`, `duration_ms INTEGER NULL`, `distance_m REAL NULL`, `target_speed_kph REAL NULL`, `target_incline_percent REAL NULL`, `target_heart_rate_bpm INTEGER NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `virtual_journeys` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `name TEXT NOT NULL`, `description TEXT NULL`, `total_distance_m REAL NOT NULL CHECK(total_distance_m >= 0)`, `media_asset_id TEXT NULL FK -> media_assets(id) ON DELETE SET NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `journey_checkpoints` | `id TEXT PK`, `journey_id TEXT NOT NULL FK -> virtual_journeys(id) ON DELETE CASCADE`, `checkpoint_number INTEGER NOT NULL`, `distance_m REAL NOT NULL CHECK(distance_m >= 0)`, `name TEXT NULL`, `description TEXT NULL`, `media_asset_id TEXT NULL FK -> media_assets(id) ON DELETE SET NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `audio_cue_references` | `id TEXT PK`, `locale TEXT NOT NULL`, `trigger_type TEXT NOT NULL`, `trigger_value TEXT NULL`, `media_asset_id TEXT NOT NULL FK -> media_assets(id) ON DELETE RESTRICT`, `guided_phase_id TEXT NULL FK -> cardio_guided_phases(id) ON DELETE CASCADE`, `journey_checkpoint_id TEXT NULL FK -> journey_checkpoints(id) ON DELETE CASCADE`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL`, CHECK((guided_phase_id IS NULL) <> (journey_checkpoint_id IS NULL)) |

`configuration_json` is validated by the domain model and is not used for relational joins. `configuration_version` is an integer contract version, incremented for breaking timer JSON shape or semantics changes. A preset stores the version of the configuration it currently contains. A run stores the version used when the run started. On load:

- identical version: apply directly;
- known older compatible version: migrate through explicit domain version adapters;
- unknown/future version: keep the run/preset recoverable, but do not execute or silently reinterpret it.

Cardio guided-template configuration remains feature-specific and uses `configuration_version` similarly; a later migration must preserve planned phases and mark incompatible templates instead of dropping them.

Actual cardio performance is stored only in `cardio_sessions` and `treadmill_segments`. Guided speeds, inclines, durations, distances, and heart-rate targets live in `cardio_guided_templates` and `cardio_guided_phases`. Virtual route definitions live in `virtual_journeys` and `journey_checkpoints`. An optional session may reference a guided template and journey, but never copies planned values into actual segment rows.

### 3.6 Personal records

| Table | Columns and constraints |
|---|---|
| `personal_records` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `exercise_id TEXT NOT NULL FK -> exercises(id) ON DELETE RESTRICT`, `record_type TEXT NOT NULL`, `value REAL NOT NULL`, `unit TEXT NOT NULL`, `achieved_at INTEGER NOT NULL`, `session_id TEXT NULL FK -> workout_sessions(id) ON DELETE SET NULL`, `session_set_id TEXT NULL FK -> session_sets(id) ON DELETE SET NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL`, INDEX(exercise_id, record_type, achieved_at), CHECK(session_set_id IS NULL OR session_id IS NOT NULL) |

The `exercises` table is a profile-independent library/reference table and has no profile owner. A personal record must reference an existing exercise. The PR itself belongs to the single canonical local profile. When a workout session is supplied, the PR's `profile_id` must match that session's owner.

The source set remains traceable, while the derived record is not recomputed blindly. Canonical record types are max weight, estimated 1RM, max reps, max volume, best duration, and best distance.

The initial estimated 1RM formula is Epley: `estimated 1RM = weight_kg * (1 + reps / 30)`. This is explicitly an estimate, not a measured maximum. PR presentation must label or trace it as estimated.

A PR may retain links to both the workout session and source set. Deleting or tombstoning the source set does not silently change the PR; archive or analytics rebuild logic must mark that lineage as missing and preserve the PR's achieved value. Duplicate PR insertions use UUID identity plus the source `(session_set_id, record_type)` relation rather than a broad uniqueness constraint.

When `session_set_id` is supplied, a transaction must verify that the set belongs to the supplied `session_id`, `personal_records.exercise_id` equals the exercise of the set's owning session exercise, and `personal_records.profile_id` equals the profile owning the supplied session. The `CHECK` constraint requires `session_id` whenever `session_set_id` is present. If both source links are NULL, the PR remains a source-less record belonging to the canonical local profile.

A partial unique index prevents duplicate source-backed records:

`CREATE UNIQUE INDEX uq_personal_record_source ON personal_records(session_set_id, record_type) WHERE session_set_id IS NOT NULL AND deleted_at IS NULL`

PRs without a source set have no partial-index uniqueness. They retain UUID identity and are mergeable as normal records. Repository logic may deduplicate source-less PRs explicitly only by canonical payload and merge policy; it must not silently collapse equal content with an arbitrary UUID.

### 3.7 Body, nutrition, sleep, and recovery

| Table | Columns and constraints |
|---|---|
| `body_measurements` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `measured_at INTEGER NOT NULL`, `weight_kg REAL NULL`, `body_fat_percent REAL NULL`, `chest_cm REAL NULL`, `waist_cm REAL NULL`, `hips_cm REAL NULL`, `arm_cm REAL NULL`, `thigh_cm REAL NULL`, `calf_cm REAL NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `progress_photos` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `measurement_id TEXT NULL FK -> body_measurements(id) ON DELETE SET NULL`, `media_asset_id TEXT NOT NULL FK -> media_assets(id) ON DELETE RESTRICT`, `captured_at INTEGER NOT NULL`, `pose TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `nutrition_goals` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `effective_date TEXT NOT NULL`, `calories_kcal REAL NULL`, `protein_g REAL NULL`, `carbohydrate_g REAL NULL`, `fat_g REAL NULL`, `fiber_g REAL NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `meal_entries` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `logged_at INTEGER NOT NULL`, `meal_type TEXT NOT NULL`, `name TEXT NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `meal_items` | `id TEXT PK`, `meal_entry_id TEXT NOT NULL FK -> meal_entries(id) ON DELETE CASCADE`, `name TEXT NOT NULL`, `quantity REAL NOT NULL`, `quantity_unit TEXT NOT NULL`, `calories_kcal REAL NOT NULL DEFAULT 0`, `protein_g REAL NOT NULL DEFAULT 0`, `carbohydrate_g REAL NOT NULL DEFAULT 0`, `fat_g REAL NOT NULL DEFAULT 0`, `fiber_g REAL NOT NULL DEFAULT 0`, `sort_order INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `water_entries` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `logged_at INTEGER NOT NULL`, `amount_ml REAL NOT NULL CHECK(amount_ml > 0)`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `sleep_records` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `sleep_date TEXT NOT NULL`, `started_at INTEGER NOT NULL`, `ended_at INTEGER NULL`, `duration_ms INTEGER NULL`, `quality INTEGER NULL CHECK(quality IS NULL OR quality BETWEEN 1 AND 10)`, `awake_count INTEGER NULL`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `recovery_records` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `recorded_at INTEGER NOT NULL`, `fatigue_score INTEGER NULL CHECK(fatigue_score IS NULL OR fatigue_score BETWEEN 1 AND 10)`, `soreness_score INTEGER NULL CHECK(soreness_score IS NULL OR soreness_score BETWEEN 1 AND 10)`, `stress_score INTEGER NULL CHECK(stress_score IS NULL OR stress_score BETWEEN 1 AND 10)`, `mood_score INTEGER NULL CHECK(mood_score IS NULL OR mood_score BETWEEN 1 AND 10)`, `notes TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |

### 3.8 Media and backup metadata

| Table | Columns and constraints |
|---|---|
| `media_blobs` | `id TEXT PK`, `content_hash TEXT NOT NULL UNIQUE`, `relative_path TEXT NOT NULL UNIQUE`, `mime_type TEXT NOT NULL`, `codec TEXT NULL`, `file_size_bytes INTEGER NOT NULL CHECK(file_size_bytes >= 0)`, `width INTEGER NULL`, `height INTEGER NULL`, `duration_ms INTEGER NULL`, `integrity_status TEXT NOT NULL CHECK(integrity_status IN ('verified','pending','missing','invalid'))`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `media_assets` | `id TEXT PK`, `media_kind TEXT NOT NULL`, `original_blob_id TEXT NOT NULL FK -> media_blobs(id) ON DELETE RESTRICT`, `compressed_blob_id TEXT NULL FK -> media_blobs(id) ON DELETE SET NULL`, `captured_at INTEGER NULL`, `compression_status TEXT NOT NULL CHECK(compression_status IN ('none','pending','completed','failed','unsupported'))`, `compression_error TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL`, CHECK(compressed_blob_id IS NULL OR compressed_blob_id <> original_blob_id) |
| `media_thumbnails` | `id TEXT PK`, `media_asset_id TEXT NOT NULL FK -> media_assets(id) ON DELETE CASCADE`, `blob_id TEXT NOT NULL FK -> media_blobs(id) ON DELETE RESTRICT`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `backup_operations` | `id TEXT PK`, `profile_id TEXT NOT NULL FK -> app_profile(id) ON DELETE RESTRICT`, `operation_type TEXT NOT NULL`, `mode TEXT NULL`, `status TEXT NOT NULL`, `source_location TEXT NULL`, `archive_relative_path TEXT NULL`, `manifest_hash TEXT NULL`, `schema_version INTEGER NOT NULL`, `app_version TEXT NOT NULL`, `exported_at INTEGER NULL`, `started_at INTEGER NOT NULL`, `completed_at INTEGER NULL`, `summary_json TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `import_conflicts` | `id TEXT PK`, `operation_id TEXT NOT NULL FK -> backup_operations(id) ON DELETE CASCADE`, `entity_type TEXT NOT NULL`, `entity_id TEXT NOT NULL`, `candidate_source TEXT NOT NULL`, `candidate_payload_json TEXT NOT NULL`, `live_record_updated_at INTEGER NULL`, `tombstone_deleted_at INTEGER NULL`, `payload_hash TEXT NOT NULL`, `local_resolution_status TEXT NOT NULL`, `reviewed_at INTEGER NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |
| `recovery_snapshots` | `id TEXT PK`, `operation_id TEXT NOT NULL FK -> backup_operations(id) ON DELETE CASCADE`, `database_relative_path TEXT NOT NULL`, `media_manifest_hash TEXT NULL`, `verified INTEGER NOT NULL CHECK(verified IN (0,1))`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`, `deleted_at INTEGER NULL` |

Archive and snapshot contents remain outside SQLite. `relative_path` values must be app-root relative and contain no path traversal.

Media lifecycle rules:

- `media_blobs` owns physical file metadata and a unique SHA-256 content hash. `media_assets` owns logical UUID identity and references an original blob plus an optional compressed blob.
- Multiple logical assets may reference the same original or compressed `media_blob_id`; identical content is stored once at the physical layer.
- Blob role is relationship-derived: `media_assets.original_blob_id` is original, `media_assets.compressed_blob_id` is compressed, and `media_thumbnails.blob_id` is thumbnail. A shared blob may participate in more than one role.
- Compression status records `none`, `pending`, `completed`, `failed`, or `unsupported`. Failure never destroys or detaches the original blob.
- Each `media_thumbnails` relationship row belongs to exactly one logical `media_asset` and references one physical `media_blob`. Identical thumbnail content may be deduplicated by SHA-256, so the same physical thumbnail blob may be referenced by multiple thumbnail relationship rows belonging to different assets. The partial unique index allows at most one active thumbnail relationship per asset.
- Do not physically purge a blob while any active or tombstoned `media_asset` or `media_thumbnail` references it, or while a recovery snapshot or backup snapshot manifest still requires it.
- ERD thumbnail cardinality of zero-or-one describes active thumbnail relationships; tombstoned historical thumbnail rows may remain until safe purge is separately approved.
- No fixed application media quota is imposed. Available operations are checked against free device storage immediately before copy/compression. Insufficient space aborts the operation cleanly and preserves existing files.
- Backup validation verifies every referenced original or required compressed/thumbnail entry against its manifest hash and size before database commit.
- Restore stages files outside live media directories, verifies hashes, then atomically renames or transactionally switches references. Existing files are never removed until verified import completion.
- Missing media is recorded as an integrity failure; database merge must not claim successful restoration of a media-backed reference.

Physical blob reconciliation uses SHA-256 as the canonical content identity:

- SHA-256 `content_hash` is immutable physical-content identity. `media_blobs.relative_path` is a mutable app-relative storage locator, and `integrity_status` is mutable operational state.
- `media_blobs.content_hash` and `media_blobs.relative_path` are globally unique, including tombstoned rows.
- If imported content matches an existing live or tombstoned blob by SHA-256, verify size and file integrity. When verified, reuse and restore the existing blob record (`deleted_at = NULL`) and remap imported logical media references to the same blob UUID.
- If rehydration changes the storage locator, update `relative_path` and `updated_at` on the existing blob record. The matching imported file must be hash-verified before rehydration.
- When a physical file is unavailable but its database record is retained, set `integrity_status = 'missing'`.
- Logical `media_assets` always merge by their own UUID and remain distinct even when they share a blob.
- If a hash matches but metadata or verified file content conflicts, stage an integrity conflict and do not overwrite or relabel the local blob.
- Imported blobs with a different hash receive a staged blob UUID; after verified copy, the blob is committed. Filenames and paths are never the primary physical identity.

## 4. Primary, foreign-key, and deletion rules

- Primary keys: every independent table uses a TEXT UUID primary key. Join tables use natural composite primary keys where no independent lifecycle is needed.
- Foreign keys: all relationship columns use explicit `REFERENCES`; cross-feature IDs are also foreign keys when both records are in the local database.
- Enforcement: execute `PRAGMA foreign_keys = ON` on every database connection before the first query.
- Merge validation must confirm every imported FK points to an existing retained row or is mapped to the canonical profile ID before applying inserts.
- A `template_exercises.group_id`, when set, must reference a `template_groups.id` whose `template_id` equals the exercise's `template_id`. This is enforced transactionally with a single insert/update check because SQLite cannot express that cross-table pair with a simple FK.
- A `session_exercises.group_id`, when set, must reference a `session_exercise_groups.id` whose `session_id` equals the exercise's `session_id`. The session write repository validates this atomically.
- `template_sets.template_exercise_id`, `drop_stages.template_set_id`, `session_sets.session_exercise_id`, and `session_drop_stages.session_set_id` preserve their owner chain by FK plus repository/transaction validation.
- For `training_schedules`, if `program_day_id` is non-NULL, `week_id` is required. The selected program day must have `program_days.week_id = training_schedules.week_id`, and that week must have `program_weeks.program_id = training_schedules.program_id`.
- A `program_days.template_id`, when supplied, must reference a template owned by the same profile as the program containing that day. A generic template (`program_id IS NULL`) is allowed only when its `profile_id` matches the program owner; a program-bound template must additionally have `program_id` equal to the owning program.
- When `week_id` is supplied without `program_day_id`, it must still belong to `training_schedules.program_id`.
- A generic `workout_template` (`program_id IS NULL`) may be used as an override for a program day. A program-bound template may be used only when `workout_templates.program_id` equals the program that owns the day.
- For `workout_sessions`:
  - `schedule_id`, `program_day_id`, and `template_id` may each be supplied independently.
  - `workout_sessions.profile_id` must ALWAYS equal `workout_templates.profile_id` when `template_id` is supplied. Generic templates (`program_id IS NULL`) are profile-owned and may bypass program matching, never profile ownership.
  - Effective template selection: when `template_id` is NULL, use the linked program day's assigned template if it is available. When `template_id` is explicit, it may be the day's assigned template, a generic template owned by the same profile, or another program-bound template owned by the same profile and the same program as the day/schedule.
  - Templates from another profile or an incompatible program are rejected.
  - A standalone/ad-hoc session may be started directly from a program-bound template even when `schedule_id` and `program_day_id` are NULL. The session profile must equal the template profile; the template's program remains provenance only, and no schedule or program-day association is invented.
  - If a session uses a template inherited from its effective program day, the resolved template ID is persisted in `workout_sessions.template_id` as part of session creation. An explicitly selected template ID is also persisted. If no template is selected or available, `template_id` remains NULL.
  - If `schedule_id` and `program_day_id` are both supplied and the schedule has an assigned `program_day_id`, they must resolve to the same day; silently switching to a different day is prohibited.
  - If the schedule has no assigned program day (`training_schedules.program_day_id IS NULL`), the session may supply one if that day belongs to the schedule's exact week and program chain.
- Effective program day resolution: prefer `workout_sessions.program_day_id` when explicitly supplied. Otherwise, inherit `training_schedules.program_day_id` when the linked schedule has an assigned day. If neither supplies a day, the session has no program-day association unless the user explicitly selects one. An explicitly supplied session day must never conflict with a day already assigned to the linked schedule.
- Composite-key join records have no independent merge authority. They are staged and merged as payload members of their owning aggregate. On a meaningful child change, update the parent `updated_at` in the same transaction.
- Merge/deletion must not leave a join child pointing to a tombstoned or incompatible owner. Invalid combinations are rejected before commit.
- Deleting a template or session exercise group must transactionally ungroup, reassign, or tombstone every active member. An active `template_exercise.group_id` or `session_exercise.group_id` must never reference a soft-deleted group.
- Final active group membership cardinalities are validated at transaction completion: single exactly 1, superset exactly 2, triset exactly 3, and giant_set at least 4.
- Repository/domain transaction invariants also validate owner/profile compatibility even when all individual foreign keys exist:
  - `training_schedules.profile_id` must equal `training_programs.profile_id`.
  - A program-bound `workout_templates.program_id` must belong to a program owned by the same profile. A generic template has `program_id IS NULL` but remains profile-owned through `workout_templates.profile_id`.
  - `workout_sessions.profile_id` must ALWAYS equal `workout_templates.profile_id` when `template_id` is supplied, including generic-template overrides. It must also equal the optional schedule and effective program-day owners.
  - `timer_runs.profile_id` must equal optional `timer_presets.profile_id` and optional `workout_sessions.profile_id`.
  - `cardio_sessions.profile_id` must equal optional `workout_sessions.profile_id`, `cardio_guided_templates.profile_id`, and `virtual_journeys.profile_id`.
  - `personal_records` references profile-independent exercise-library entities, so exercises have no profile owner to compare. The referenced exercise must exist. A source-less PR belongs to the canonical local profile. When `session_id` is supplied, `personal_records.profile_id` must equal the session owner. If `session_set_id` is supplied, it must belong to the supplied `session_id`, and `personal_records.exercise_id` must equal the source set's session exercise's exercise.
  - `progress_photos.profile_id` must equal `body_measurements.profile_id` when `measurement_id` is supplied.
- Merge and restore apply these same invariants after profile-ID remapping and before commit; cross-profile or cross-program combinations are staged as conflicts/integrity failures rather than repaired by a guessed owner.
- Merge and restore perform `PRAGMA foreign_key_check` and domain-level orphan checks before commit.
- Parent deletion behavior:
  - `CASCADE` for owned children (weeks -> days, sessions -> sets, meals -> items).
  - `RESTRICT` for library and profile references that are important to preserve.
  - `SET NULL` for optional provenance (template or session links).
- Soft deletion:
  - `app_profile` is explicitly excluded from soft deletion.
  - Business and mergeable entities set `deleted_at` instead of deleting.
  - `media_assets` follows the same rule unless an asset is orphaned and already known to be safely unreferenced.
  - Join and child rows are hard-deleted only when their owner is permanently deleted or replaced; they are not merge identities.
- Tombstone retention: no automatic purge is proposed for an initial release. Cleanup only after manifest-safe reference analysis and owner approval.

## 5. Indexes and constraints

The following indexes cover expected history, scheduling, filtering, and merge queries:

| Table or column | Index |
|---|---|
| `workout_sessions(profile_id, started_at)` | Query session history and incomplete sessions |
| `workout_sessions(status, updated_at)` | Recover active/paused sessions |
| `session_exercises(session_id, sort_order)` | Ordered session rendering |
| `session_sets(session_exercise_id, set_number)` | Ordered set rendering |
| `session_sets(completed_at, deleted_at)` | PR and performance scans |
| `exercises(name_normalized, deleted_at)` | Search and custom/library filtering |
| `exercise_muscle_groups(muscle_group_id, exercise_id)` | Muscle filtering |
| `exercise_equipment(equipment_id, exercise_id)` | Equipment filtering |
| `training_schedules(profile_id, scheduled_date)` | Calendar/schedule lookup |
| `program_weeks(program_id, week_number)` | Ordered program history |
| `personal_records(profile_id, exercise_id, record_type, achieved_at)` | PR history |
| `uq_personal_record_source(session_set_id, record_type) WHERE session_set_id IS NOT NULL AND deleted_at IS NULL` | Partial unique index preventing duplicate active source-backed PR records |
| `body_measurements(profile_id, measured_at)` | Progress history |
| `meal_entries(profile_id, logged_at)` | Daily nutrition history |
| `water_entries(profile_id, logged_at)` | Daily hydration history |
| `sleep_records(profile_id, sleep_date)` | Sleep history |
| `recovery_records(profile_id, recorded_at)` | Recovery history |
| `timer_runs(profile_id, started_at)` | Timer history |
| `cardio_sessions(profile_id, started_at)` | Cardio history |
| `backup_operations(status, started_at)` | Operation diagnostics |
| `exercise_localizations(exercise_id, locale)` | Covered by the active partial unique index listed below; no separate non-unique index is required |
| `media_assets(original_blob_id, deleted_at)` | Locate logical assets for a physical original |
| `media_blobs(content_hash)` | Unique constraint; no redundant index |
| `media_blobs(integrity_status, deleted_at)` | Integrity and orphan review |
| `uq_media_thumbnail_asset(media_asset_id) WHERE deleted_at IS NULL` | One active thumbnail per logical media asset |
| `uq_progress_photo_measured(measurement_id, media_asset_id) WHERE deleted_at IS NULL AND measurement_id IS NOT NULL` | One active measured photo reference |
| `uq_progress_photo_unassociated(profile_id, media_asset_id) WHERE deleted_at IS NULL AND measurement_id IS NULL` | One active unassociated photo reference per profile |
| `uq_import_conflict_active(operation_id, entity_type, entity_id, candidate_source, payload_hash) WHERE deleted_at IS NULL` | One active conflict candidate per operation/entity/source/payload |

Required uniqueness constraints include one profile, one nutrition goal per profile/date, unique schedule UUIDs, unique ordering of program/template/session children, unique exercise-locales, and unique media content hashes.

No schedule uniqueness is imposed by calendar date: multiple training schedules or sessions may intentionally occur on one date.

`media_blobs.content_hash` is the only physical-content deduplication identity and is globally unique, including tombstoned rows. `media_blobs.relative_path` is also globally unique, including tombstoned rows. Logical media UUIDs remain independent and may reference the same blob. These are full unique constraints, not partial unique indexes.

Soft-deleted rows require partial unique indexes with `WHERE deleted_at IS NULL`:

- `muscle_groups(name_key)`
- `equipment(name_key)`
- `exercise_localizations(exercise_id, locale)`
- `personal_training_goals(profile_id, priority)`
- `program_goals(program_id, priority)`
- `program_weeks(program_id, week_number)`
- `program_days(week_id, day_number)`
- `template_groups(template_id, sort_order)`
- `template_exercises(template_id, sort_order)`
- `template_sets(template_exercise_id, set_number)`
- `drop_stages(template_set_id, stage_number)`
- `session_exercise_groups(session_id, sort_order)`
- `session_exercises(session_id, sort_order)`
- `session_sets(session_exercise_id, set_number)`
- `session_drop_stages(session_set_id, stage_number)`
- `cardio_guided_phases(template_id, phase_number)`
- `treadmill_segments(cardio_session_id, segment_number)`
- `journey_checkpoints(journey_id, checkpoint_number)` and `(journey_id, distance_m)`
- `nutrition_goals(profile_id, effective_date)`
- `meal_items(meal_entry_id, sort_order)`
- `sleep_records(profile_id, started_at)`
- `uq_personal_record_source(session_set_id, record_type) WHERE session_set_id IS NOT NULL AND deleted_at IS NULL`
- `uq_import_conflict_active(operation_id, entity_type, entity_id, candidate_source, payload_hash) WHERE deleted_at IS NULL`
- `media_thumbnails(media_asset_id) WHERE deleted_at IS NULL`
- `progress_photos(measured index)`: `(measurement_id, media_asset_id) WHERE deleted_at IS NULL AND measurement_id IS NOT NULL`
- `progress_photos(unassociated index)`: `(profile_id, media_asset_id) WHERE deleted_at IS NULL AND measurement_id IS NULL`

For measured photos, the measurement-linked uniqueness key never treats NULL as a value. For unassociated photos, the profile-plus-media key prevents duplicate active unassociated references. A referenced `body_measurements.id` must belong to the same `profile_id` as `progress_photos.profile_id`; this cross-owner rule is enforced transactionally before insert/update/merge.

`import_conflicts` uses the partial unique index `uq_import_conflict_active(operation_id, entity_type, entity_id, candidate_source, payload_hash) WHERE deleted_at IS NULL`. It does not prevent a tombstoned conflict row from being restored or an independent replacement conflict from receiving a new UUID.

For a deleted row with the same stable key, default behavior is to restore and update that row when the domain operation represents reuse. If the operation represents an independent replacement, leave the old row tombstoned and insert a new UUID. Ordered child rows may reuse or renumber the slot only within a transaction and must update the owning aggregate `updated_at`.

## 6. UUID and timestamp strategy

- Generate canonical UUID v4 values at the domain or repository boundary before persistence. Database IDs must never be generated from names or timestamps.
- Canonical UUID text uses lowercase RFC 4122 hyphenated form (`xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx`) and repository mappers reject malformed or mixed-format IDs.
- Drift stores UUIDs as TEXT. The domain model remains independent of Drift types.
- `created_at` and `updated_at` are UTC milliseconds since epoch as INTEGER. `updated_at` changes for every mergeable entity mutation.
- Date-only fields are ISO 8601 `YYYY-MM-DD` TEXT values. These are local calendar dates: language/locale controls formatting and language, not timezone interpretation.
- A local calendar date is stored without converting it to UTC. An IANA timezone identifier is needed only when the intended day interpretation must be preserved across devices or daylight-saving boundaries, for example scheduling that depends on a user's home timezone. The timezone identifier belongs beside the scheduling feature data, not inside every date-only field.
- `deleted_at` is nullable UTC milliseconds.
- Immutable join records and provenance rows need `created_at`, but only independent mergeable records require both timestamps and tombstones. The `exercise_muscle_groups`, `exercise_equipment`, and `exercise_media` join records use `created_at` without independent UUIDs, `updated_at`, or `deleted_at`.
- Canonical payload comparisons for merge exclude timestamps and volatile operational fields, but include user-visible and relationship payload fields.

## 7. Repository and DAO architecture

Database implementation remains behind repositories:

```text
lib/core/database/
  app_database.dart
  migrations/
  daos/

lib/features/<feature>/domain/
  immutable entities and repository contracts

lib/features/<feature>/data/
  repository implementations
  Drift row mapping
  DAOs if owned by the feature
```

Suggested DAO ownership:

| DAO | Responsibility |
|---|---|
| `ProfileDao` | Profile and training goals |
| `ExerciseDao` | Exercises, muscles, equipment, media relationships |
| `ProgramDao` | Programs, weeks, days, schedules, templates |
| `WorkoutDao` | Sessions, exercise groups, exercises, sets, rest periods |
| `CardioDao` | Cardio and treadmill records |
| `TimerDao` | Presets and timer runs |
| `ProgressDao` | Personal records and body measurements |
| `NutritionDao` | Meal entries/items, nutrition goals, water |
| `RecoveryDao` | Sleep and recovery records |
| `MediaDao` | Asset metadata and reference-safe operations |
| `BackupDao` | Operations, conflicts, recovery snapshots |

The DAO list is ownership-oriented, not a mandate for one-table-one-DAO. Repository contracts return immutable domain entities and accept domain inputs. Mappers translate Drift rows into domain models and vice versa.

Cross-feature operations use explicit application services or repository orchestration. DAOs remain internal to data implementations.

## 8. Initialization and dependency injection

Database initialization belongs in the app composition root:

1. Resolve an application support/document directory.
2. Open `AppDatabase` with the Drift native SQLite executor.
3. Enable foreign keys on the connection.
4. Run the required migrations to create or upgrade the schema.
5. On first initialization, create the single canonical `app_profile` row transactionally, or validate that the existing singleton row is present before profile-dependent repositories are used.
6. Validate a small integrity and foreign-key check.
7. Register the database, media storage adapter, data sources/DAOs, repositories, and BLoCs/Cubits.
8. Do not expose the database object to widgets or presentation state.

One database instance will be shared by all repositories. Constructor injection is preferred; no service locator is called from widgets.

WAL or busy-timeout settings may be considered during implementation, but are not a reason to weaken transaction or foreign-key guarantees.

## 9. Transaction policy

Use transactions for:

- Program/week/day/template creation or replacement.
- Starting a session: resolve the effective day and template, persist the resolved `template_id`, and copy the template's exercises and set targets into session snapshot rows atomically.
- Saving or deleting a session exercise and its sets.
- Completing a session and writing linked personal records.
- Importing, merging, or replacing archive records.
- Importing media metadata and copying files.
- Deleting media only after the database and archive state are verified.

UI set changes should autosave quickly and independently to reduce loss. Higher-level session completion remains transactional.

## 10. Migration strategy

### Initial phase

- Drift schema version begins at `1`.
- The initial migration creates all tables selected for the implemented pilot/phase, not speculative empty feature folders.
- Foreign key pragmas are enabled outside migration statements.
- Every migration must include a forward step and a tested upgrade state.
- Schema version and backup format version are separate numeric versions.

### Future migrations

- Add migrations incrementally and preserve IDs, timestamps, and tombstones.
- Use Drift migration APIs for transactional DDL where supported.
- Use staged table/reindex operations for SQLite column and constraint changes that SQLite cannot alter directly.
- Backfill canonical columns with explicit SQL and verify zero null/invalid values.
- Never downgrade or destructively rewrite a database silently.
- Create a recovery snapshot before a migration that requires high-risk structural reconstruction.

Migration dependency order (parents before dependent tables):

1. **Root/reference tables:** `app_profile`, `muscle_groups`, `equipment`, `exercises`, and `media_blobs`.
2. **Direct profile/blob children:** `personal_training_goals`, `training_programs`, `media_assets`, `timer_presets`, `cardio_guided_templates`, `body_measurements`, `nutrition_goals`, `meal_entries`, `water_entries`, `sleep_records`, `recovery_records`, and `backup_operations`.
3. **Exercise and media children:** `exercise_localizations`, `exercise_muscle_groups`, `exercise_equipment`, and `media_thumbnails`.
4. **Program structure and templates:** `workout_templates`, `program_goals`, `program_weeks`, then `program_days`; `training_schedules` follows after both `program_weeks` and `program_days` exist.
5. **Template contents:** `template_groups`, `template_exercises`, `template_sets`, and `drop_stages`, in that order.
6. **Workout sessions and contents:** `workout_sessions`, `session_exercise_groups`, `session_exercises`, `session_sets`, `session_drop_stages`, and `rest_periods`, in dependency order.
7. **Timer and guided-cardio children:** `timer_runs` after `timer_presets` and `workout_sessions`; `cardio_guided_phases` after `cardio_guided_templates`.
8. **Journey and cardio records:** `virtual_journeys` after `media_assets`; `journey_checkpoints` after `virtual_journeys` and `media_assets`; `cardio_sessions` after `workout_sessions`, `cardio_guided_templates`, and `virtual_journeys`; `treadmill_segments` after `cardio_sessions`.
9. **Cross-feature media and records:** `exercise_media` after `exercises` and `media_assets`; `audio_cue_references` after `media_assets`, `cardio_guided_phases`, and `journey_checkpoints`; `personal_records` after `exercises`, `workout_sessions`, and `session_sets`; `progress_photos` after `body_measurements` and `media_assets`.
10. **Remaining owned children:** `meal_items` after `meal_entries`; `import_conflicts` and `recovery_snapshots` after `backup_operations`.

This order satisfies the declared foreign-key dependencies without introducing circular foreign keys. A migration may create independent tables in the same batch, but every referenced table must exist before a dependent table is created. Cross-table invariants that cannot be represented by simple foreign keys remain repository/domain validations and migration backfill checks.

### Migration testing

- Test every migration from the immediately previous schema version.
- Test an empty database and the oldest supported database schema.
- Preserve known UUIDs and timestamps in migration fixtures.
- Verify foreign-key integrity after each migration.
- Test backup restore against both current and older supported schemas.
- Include migration fixtures that exercise deferred relationship tables such as `exercise_media` and `audio_cue_references` after their referenced tables have been created.

## 11. Backup merge strategy

Merge is performed against a validated archive snapshot:

1. Validate manifest, schema compatibility, counts, media paths, hashes, and all foreign-key references.
2. Map the archive profile to the one canonical local profile ID and rewrite profile-dependent FKs inside the staged merge.
3. Parse mergeable entities into canonical payloads, excluding volatile timestamps and operational staging fields.
4. For a UUID present in only one side, stage the record for insert.
5. For a UUID present on both sides:
   - identical canonical payload: deduplicate and count once;
   - differing payload and different `updated_at`: keep the record with the newer `updated_at`;
   - differing payload and equal `updated_at`:
     - preserve the complete local candidate and complete imported candidate in `import_conflicts`;
     - do not overwrite either candidate silently;
     - stage no data loss resolution and keep the current local record active until review.
6. Apply tombstones against live records according to payload-independent timestamps:
   - a tombstone with `deleted_at` newer than a live record's `updated_at` wins;
   - a live record with `updated_at` newer than an older tombstone wins and restores it;
   - equal tombstone and live timestamps with different payloads produce a conflict in staging.
7. Apply profile, database, and media changes in a transaction or staged transaction with rollback/recovery.
8. Run `PRAGMA foreign_key_check`, `template_exercises`/`session_exercises` owner checks, profile-singleton checks, and orphan/media checks before commit.
9. Produce inserted, updated, duplicate, tombstone, conflict, media, and failure counts.

The backup manifest export timestamp is metadata only. It is never compared as a substitute for `updated_at` or `deleted_at`.

`import_conflicts.candidate_payload_json` stores each complete recoverable candidate rather than hashes alone. Candidate source is either `local` or `imported`. `live_record_updated_at` and `tombstone_deleted_at` remain separate, so tombstone/live precedence is auditable. Later conflict resolution is append-only and updates the conflict status after a reviewed decision. No candidate is discarded merely because it was not selected.

Media merge uses logical media UUIDs, physical blob UUIDs, unique content hashes, relative paths, and verified payload metadata. Filenames are never identity. Imported blobs are staged by hash; existing identical blobs are reused and missing logical original blobs are merge failures.

## 12. Database testing strategy

Tests will use an in-memory Drift SQLite connection for most cases and native SQLite for migration/platform-focused cases.

Required unit tests:
- UUID and timestamp generation/mapping.
- Canonical payload equality and same-timestamp merge conflicts.
- Tombstone precedence.
- Repository/DAO CRUD for pilot entities.
- Mapper round trips.

Required integration tests:
- Foreign-key enforcement and cascade/restrict/set-null behavior.
- Same-template/same-session group ownership checks for valid and mismatched group IDs.
- Profile merge with distinct profile UUIDs and profile-FK rewriting.
- Merge candidates for UUID-only, equal-payload, newer, tombstone, and equal-timestamp conflict cases.
- Complete candidate payload recovery after equal-timestamp conflicts.
- Multiple scheduled sessions on one calendar date.
- Drop-set staging and ordered drop-stage preservation.
- Exercise locale exact-match and English/Arabic/neutral fallback behavior.
- Cardio guided phase versus actual segment separation.
- Virtual journey checkpoint and audio-cue references.
- Media exact-hash deduplication and insufficient-space rollback.
- Media blob sharing across multiple logical assets and original/compressed integrity checks.
- SHA-256 blob reconciliation with existing local blobs and logical UUID preservation.
- Partial unique indexes with soft-deleted rows and restore-versus-replacement behavior.
- Schedule/program/week/day/template consistency, including program-day template profile ownership, and inconsistent session-link rejection.
- Program goal priority uniqueness and personal-versus-program goal separation.
- Epley estimated 1RM labeling and partial-unique PR source deduplication.
- Drop-stage parent set classification and template/session group minimum counts.
- Timer preset/run configuration-version compatibility and unknown-version behavior.
- Transaction rollback on multi-table failure.
- Session start, resolved-template provenance, copied session snapshot immutability, set update/autosave, session completion, and PR creation.
- Program/week/day/template copy and schedule creation.
- Meal and water totals with known fixture data.
- Media metadata and missing/orphaned file detection.
- Backup validation, merge, replace, wrong password, corrupt archive, missing media, and rollback.

Required migration tests:
- Upgrade each supported schema to the current version.
- Verify UUIDs, timestamps, relationships, and data counts.
- Verify foreign-key checks after migrations.
- Verify every dependent table is created only after its referenced tables are available.

Required performance checks:
- Indexed session-history queries.
- Large workout session set inserts.
- Bulk import and merge without UI blocking.
- Repeated PR and recovery queries.

No tests should verify implementation constants or trivial getters. Tests should cover behavior that would fail under incorrect persistence or merge logic.

## 13. Approved decisions

The following corrections are approved design decisions and require no owner choice:

- Exactly one canonical local profile is retained; imported profile UUID and profile-dependent references are reconciled to it.
- Merge uses only record `updated_at` and tombstone `deleted_at`; backup export time is not a merge tie-breaker.
- Equal-timestamp payload conflicts remain recoverable in conflict staging; candidates are complete payloads, not hashes.
- Newer tombstones beat older live records; newer live records beat older tombstones.
- Template/session exercise groups must belong to the same template/session.
- Sessions may reference an optional schedule; multiple sessions per calendar date are valid.
- Set class, muscular failure, and drop stages are independent.
- Cardio plans, actual segments, journeys, and cues are separate models.
- Exercise localization preserves UUID identity with partial translations and fallback.
- Media has no fixed application quota.
- Migration and backup schema versions remain separate.
- Physical media uses `media_blobs`; multiple logical assets may share exact content.
- Epley estimated 1RM is the initial formula and is stored as an estimate.
- Source-backed PRs use a partial unique index on `(session_set_id, record_type) WHERE session_set_id IS NOT NULL AND deleted_at IS NULL`.
- Personal and program goals are separate; program goals have explicit priority.
- Initial canonical goals are hypertrophy, strength, fat_loss, fitness, and hypertrophy_strength.
- The initial schema excludes the optional sex profile field.
- Duration fields use milliseconds; seconds are presentation/input units only.
- Media physical blobs use SHA-256 and logical media assets preserve UUID identity.
- The canonical app_profile row is not soft-deletable; profile reset is a confirmed destructive operation.
- A media asset's compressed blob must differ from its original blob.
- Workout groups enforce exact counts for single/superset/triset and at least four for giant_set.
- Exercise library records are profile-independent; personal records belong to the canonical local profile and may optionally trace to a session/source set.
- Session creation persists the resolved template ID as provenance and copies template contents into immutable historical session snapshot rows.

## 14. Unresolved future enhancements

These items remain owner decisions and are not required for the approved initial database design:

1. **Sex collection:** confirm only if a future documented feature requires this profile field.
2. **Nutrition scope:** confirm whether food/ingredient database or barcode search is in scope; the proposed schema supports manual meal items only.
3. **Sleep granularity:** confirm whether nap records, sleep stages, or connected-device imports are required.
4. **Treadmill state:** confirm whether paused segments and incline/speed changes need independent segment events beyond the proposed rows.
5. **Recovery features:** confirm whether fatigue/soreness/mood remain in scope for initial release.
6. **Tombstone cleanup:** define the earliest safe purge policy before adding an automatic cleanup job.
7. **Conflict UX:** confirm whether equal-timestamp conflicts remain lossless pending a later manual-resolution feature, as proposed.
