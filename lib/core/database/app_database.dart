import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/exercise_library/data/database/exercise_library_dao.dart';
import '../../features/cardio/data/database/cardio_dao.dart';
import '../../features/profile/data/database/profile_dao.dart';
import '../../features/progress_analytics/data/database/progress_dao.dart';
import '../../features/timers/data/database/timer_dao.dart';
import '../../features/training_programs/data/database/program_dao.dart';
import '../../features/workout_sessions/data/database/workout_dao.dart';
import 'uuid.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    AppProfiles,
    PersonalTrainingGoals,
    MuscleGroups,
    Equipment,
    Exercises,
    ExerciseLocalizations,
    ExerciseMuscleGroups,
    ExerciseEquipment,
    TrainingPrograms,
    WorkoutTemplates,
    ProgramGoals,
    ProgramWeeks,
    ProgramDays,
    TrainingSchedules,
    TemplateGroups,
    TemplateExercises,
    TemplateSets,
    DropStages,
    WorkoutSessions,
    SessionExerciseGroups,
    SessionExercises,
    SessionSets,
    SessionDropStages,
    RestPeriods,
    PersonalRecords,
    BodyMeasurements,
    TimerPresets,
    TimerRuns,
    CardioGuidedTemplates,
    CardioGuidedPhases,
  ],
  daos: [
    ProfileDao,
    ExerciseLibraryDao,
    ProgramDao,
    WorkoutDao,
    ProgressDao,
    CardioDao,
    TimerDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : this.withExecutor(driftDatabase(name: 'liftriq'));

  AppDatabase.forTesting() : this.withExecutor(NativeDatabase.memory());

  AppDatabase.withExecutor(super.executor);

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _createIndexes();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 1 || to > 7 || from >= to) {
        throw StateError(
          'No migration path is defined from schema $from to schema $to.',
        );
      }
      if (from == 1) {
        await migrator.createTable(trainingPrograms);
        await migrator.createTable(workoutTemplates);
        await migrator.createTable(programGoals);
        await migrator.createTable(programWeeks);
        await migrator.createTable(programDays);
        await migrator.createTable(trainingSchedules);
        await _createProgramIndexes();
      }
      if (from < 3 && to >= 3) {
        await migrator.createTable(templateGroups);
        await migrator.createTable(templateExercises);
        await migrator.createTable(templateSets);
        await migrator.createTable(dropStages);
        await _createTemplateIndexes();
      }
      if (from < 4 && to >= 4) {
        await migrator.createTable(workoutSessions);
        await migrator.createTable(sessionExerciseGroups);
        await migrator.createTable(sessionExercises);
        await migrator.createTable(sessionSets);
        await migrator.createTable(sessionDropStages);
        await migrator.createTable(restPeriods);
        await _createSessionIndexes();
      }
      if (from < 5 && to >= 5) {
        await migrator.createTable(personalRecords);
        await _createPersonalRecordIndexes();
      }
      if (from < 6 && to >= 6) {
        await migrator.createTable(bodyMeasurements);
        await _createBodyMeasurementIndexes();
      }
      if (from < 7 && to >= 7) {
        await migrator.createTable(timerPresets);
        await migrator.createTable(timerRuns);
        await migrator.createTable(cardioGuidedTemplates);
        await migrator.createTable(cardioGuidedPhases);
        await _createCardioTimerIndexes();
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      final result = await customSelect('PRAGMA foreign_keys').getSingle();
      if (result.read<int>('foreign_keys') != 1) {
        throw StateError(
          'SQLite foreign-key enforcement could not be enabled.',
        );
      }
      final violations = await customSelect('PRAGMA foreign_key_check').get();
      if (violations.isNotEmpty) {
        throw StateError(
          'SQLite foreign-key integrity check found '
          '${violations.length} violation(s).',
        );
      }
    },
  );

  Future<void> initialize() async {
    await customSelect('SELECT 1').get();
  }

  Future<void> _createIndexes() async {
    await customStatement('''
      CREATE UNIQUE INDEX uq_personal_training_goal_priority_active
      ON personal_training_goals(profile_id, priority)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_muscle_group_name_active
      ON muscle_groups(name_key)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_equipment_name_active
      ON equipment(name_key)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_exercise_localization_active
      ON exercise_localizations(exercise_id, locale)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE INDEX idx_exercise_muscle_groups_muscle_group
      ON exercise_muscle_groups(muscle_group_id, exercise_id)
    ''');
    await customStatement('''
      CREATE INDEX idx_exercise_equipment_equipment
      ON exercise_equipment(equipment_id, exercise_id)
    ''');
    await _createProgramIndexes();
    await _createTemplateIndexes();
    await _createSessionIndexes();
    await _createPersonalRecordIndexes();
    await _createBodyMeasurementIndexes();
    await _createCardioTimerIndexes();
  }

  Future<void> _createCardioTimerIndexes() async {
    await customStatement('''
      CREATE UNIQUE INDEX uq_cardio_guided_phase_number_active
      ON cardio_guided_phases(template_id, phase_number)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE INDEX idx_timer_runs_profile_started
      ON timer_runs(profile_id, started_at)
    ''');
  }

  Future<void> _createProgramIndexes() async {
    await customStatement('''
      CREATE UNIQUE INDEX uq_program_goal_priority_active
      ON program_goals(program_id, priority)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_program_week_number_active
      ON program_weeks(program_id, week_number)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_program_day_number_active
      ON program_days(week_id, day_number)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE INDEX idx_training_schedules_profile_date
      ON training_schedules(profile_id, scheduled_date)
    ''');
    await customStatement('''
      CREATE INDEX idx_training_schedules_profile_date_status
      ON training_schedules(profile_id, scheduled_date, status)
    ''');
  }

  Future<void> _createTemplateIndexes() async {
    await customStatement('''
      CREATE UNIQUE INDEX uq_template_group_order_active
      ON template_groups(template_id, sort_order)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_template_exercise_order_active
      ON template_exercises(template_id, sort_order)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_template_set_number_active
      ON template_sets(template_exercise_id, set_number)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_drop_stage_number_active
      ON drop_stages(template_set_id, stage_number)
      WHERE deleted_at IS NULL
    ''');
  }

  Future<void> _createSessionIndexes() async {
    await customStatement('''
      CREATE INDEX idx_workout_sessions_profile_started
      ON workout_sessions(profile_id, started_at)
    ''');
    await customStatement('''
      CREATE INDEX idx_workout_sessions_status_updated
      ON workout_sessions(status, updated_at)
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_session_exercise_group_order_active
      ON session_exercise_groups(session_id, sort_order)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_session_exercise_order_active
      ON session_exercises(session_id, sort_order)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_session_set_number_active
      ON session_sets(session_exercise_id, set_number)
      WHERE deleted_at IS NULL
    ''');
    await customStatement('''
      CREATE INDEX idx_session_sets_completed_deleted
      ON session_sets(completed_at, deleted_at)
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_session_drop_stage_number_active
      ON session_drop_stages(session_set_id, stage_number)
      WHERE deleted_at IS NULL
    ''');
  }

  Future<void> _createPersonalRecordIndexes() async {
    await customStatement('''
      CREATE INDEX idx_personal_records_history
      ON personal_records(profile_id, exercise_id, record_type, achieved_at)
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX uq_personal_record_source
      ON personal_records(session_set_id, record_type)
      WHERE session_set_id IS NOT NULL AND deleted_at IS NULL
    ''');
  }

  Future<void> _createBodyMeasurementIndexes() async {
    await customStatement('''
      CREATE INDEX idx_body_measurements_profile_measured
      ON body_measurements(profile_id, measured_at)
    ''');
  }
}

class AppProfiles extends Table {
  @override
  String get tableName => 'app_profile';

  TextColumn get id => text().clientDefault(newUuidV4)();
  IntColumn get singletonKey => integer().unique().check(
    const CustomExpression<bool>('singleton_key = 1'),
  )();
  TextColumn get displayName => text()();
  TextColumn get birthDate => text().nullable()();
  RealColumn get heightCm => real().nullable()();
  TextColumn get preferredLanguage => text()();
  TextColumn get preferredWeightUnit => text()();
  TextColumn get preferredDistanceUnit => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PersonalTrainingGoals extends Table {
  @override
  String get tableName => 'personal_training_goals';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get goalType => text().check(
    const CustomExpression<bool>(
      "goal_type IN ('hypertrophy', 'strength', 'fat_loss', 'fitness', "
      "'hypertrophy_strength')",
    ),
  )();
  RealColumn get targetValue => real().nullable()();
  TextColumn get targetUnit => text().nullable()();
  TextColumn get targetDate => text().nullable()();
  TextColumn get status => text()();
  IntColumn get priority => integer()
      .withDefault(const Constant(0))
      .check(const CustomExpression<bool>('priority >= 0'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MuscleGroups extends Table {
  @override
  String get tableName => 'muscle_groups';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get nameKey => text()();
  TextColumn get region => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Equipment extends Table {
  @override
  String get tableName => 'equipment';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get nameKey => text()();
  TextColumn get category => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Exercises extends Table {
  @override
  String get tableName => 'exercises';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get name => text()();
  TextColumn get nameNormalized => text()();
  TextColumn get exerciseType => text()();
  TextColumn get defaultMeasureType => text()();
  TextColumn get instructions => text().nullable()();
  BoolColumn get isCustom => boolean()();
  TextColumn get source => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ExerciseLocalizations extends Table {
  @override
  String get tableName => 'exercise_localizations';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get locale =>
      text().check(const CustomExpression<bool>("locale IN ('en', 'ar')"))();
  TextColumn get localizedName => text()();
  TextColumn get localizedInstructions => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ExerciseMuscleGroups extends Table {
  @override
  String get tableName => 'exercise_muscle_groups';

  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get muscleGroupId =>
      text().references(MuscleGroups, #id, onDelete: KeyAction.restrict)();
  TextColumn get role => text()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {exerciseId, muscleGroupId, role};
}

class ExerciseEquipment extends Table {
  @override
  String get tableName => 'exercise_equipment';

  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get equipmentId =>
      text().references(Equipment, #id, onDelete: KeyAction.restrict)();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {exerciseId, equipmentId};
}

class TrainingPrograms extends Table {
  @override
  String get tableName => 'training_programs';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get status => text()();
  TextColumn get startDate => text().nullable()();
  TextColumn get endDate => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class WorkoutTemplates extends Table {
  @override
  String get tableName => 'workout_templates';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get programId => text().nullable().references(
    TrainingPrograms,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get name => text()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ProgramGoals extends Table {
  @override
  String get tableName => 'program_goals';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get programId =>
      text().references(TrainingPrograms, #id, onDelete: KeyAction.cascade)();
  TextColumn get goalType => text().check(
    const CustomExpression<bool>(
      "goal_type IN ('hypertrophy', 'strength', 'fat_loss', 'fitness', "
      "'hypertrophy_strength')",
    ),
  )();
  RealColumn get targetValue => real().nullable()();
  TextColumn get targetUnit => text().nullable()();
  TextColumn get status => text()();
  IntColumn get priority =>
      integer().check(const CustomExpression<bool>('priority >= 0'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ProgramWeeks extends Table {
  @override
  String get tableName => 'program_weeks';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get programId =>
      text().references(TrainingPrograms, #id, onDelete: KeyAction.cascade)();
  IntColumn get weekNumber => integer()();
  TextColumn get name => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ProgramDays extends Table {
  @override
  String get tableName => 'program_days';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get weekId =>
      text().references(ProgramWeeks, #id, onDelete: KeyAction.cascade)();
  IntColumn get dayNumber => integer()();
  TextColumn get name => text().nullable()();
  BoolColumn get isRestDay => boolean()();
  TextColumn get templateId => text().nullable().references(
    WorkoutTemplates,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TrainingSchedules extends Table {
  @override
  String get tableName => 'training_schedules';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get programId =>
      text().references(TrainingPrograms, #id, onDelete: KeyAction.cascade)();
  TextColumn get weekId => text().nullable().references(
    ProgramWeeks,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get scheduledDate => text()();
  TextColumn get programDayId => text().nullable().references(
    ProgramDays,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get status => text().check(
    const CustomExpression<bool>(
      "status IN ('planned', 'completed', 'cancelled', 'skipped')",
    ),
  )();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TemplateGroups extends Table {
  @override
  String get tableName => 'template_groups';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get templateId =>
      text().references(WorkoutTemplates, #id, onDelete: KeyAction.cascade)();
  TextColumn get groupType => text().check(
    const CustomExpression<bool>(
      "group_type IN ('single', 'superset', 'triset', 'giant_set')",
    ),
  )();
  IntColumn get sortOrder => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TemplateExercises extends Table {
  @override
  String get tableName => 'template_exercises';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get templateId =>
      text().references(WorkoutTemplates, #id, onDelete: KeyAction.cascade)();
  TextColumn get groupId => text().nullable().references(
    TemplateGroups,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.restrict)();
  IntColumn get sortOrder => integer()();
  IntColumn get targetRestMs => integer().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TemplateSets extends Table {
  @override
  String get tableName => 'template_sets';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get templateExerciseId =>
      text().references(TemplateExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get setNumber => integer()();
  TextColumn get setType => text()();
  IntColumn get targetReps => integer().nullable()();
  RealColumn get targetWeightKg => real().nullable()();
  RealColumn get targetRpe => real().nullable()();
  IntColumn get targetRir => integer().nullable()();
  IntColumn get targetDurationMs => integer().nullable()();
  RealColumn get targetDistanceM => real().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class DropStages extends Table {
  @override
  String get tableName => 'drop_stages';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get templateSetId =>
      text().references(TemplateSets, #id, onDelete: KeyAction.cascade)();
  IntColumn get stageNumber => integer()();
  IntColumn get targetReps => integer().nullable()();
  RealColumn get targetWeightKg => real().nullable()();
  IntColumn get targetDurationMs => integer().nullable()();
  RealColumn get targetDistanceM => real().nullable()();
  IntColumn get restMs => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class WorkoutSessions extends Table {
  @override
  String get tableName => 'workout_sessions';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get templateId => text().nullable().references(
    WorkoutTemplates,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get scheduleId => text().nullable().references(
    TrainingSchedules,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get programDayId => text().nullable().references(
    ProgramDays,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get name => text().nullable()();
  TextColumn get status => text().check(
    const CustomExpression<bool>(
      "status IN ('active', 'paused', 'completed', 'abandoned')",
    ),
  )();
  IntColumn get startedAt => integer()();
  IntColumn get finishedAt => integer().nullable()();
  IntColumn get pausedDurationMs => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SessionExerciseGroups extends Table {
  @override
  String get tableName => 'session_exercise_groups';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get sessionId =>
      text().references(WorkoutSessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get groupType => text().check(
    const CustomExpression<bool>(
      "group_type IN ('single', 'superset', 'triset', 'giant_set')",
    ),
  )();
  IntColumn get sortOrder => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SessionExercises extends Table {
  @override
  String get tableName => 'session_exercises';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get sessionId =>
      text().references(WorkoutSessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get groupId => text().nullable().references(
    SessionExerciseGroups,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.restrict)();
  IntColumn get sortOrder => integer()();
  IntColumn get restMs => integer().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SessionSets extends Table {
  @override
  String get tableName => 'session_sets';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get sessionExerciseId =>
      text().references(SessionExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get setNumber => integer()();
  TextColumn get setType => text()();
  BoolColumn get completed => boolean()();
  BoolColumn get reachedMuscularFailure =>
      boolean().withDefault(const Constant(false))();
  IntColumn get reps => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get durationMs => integer().nullable()();
  RealColumn get distanceM => real().nullable()();
  RealColumn get rpe => real().nullable().check(
    const CustomExpression<bool>('rpe IS NULL OR rpe BETWEEN 1 AND 10'),
  )();
  IntColumn get rir => integer().nullable().check(
    const CustomExpression<bool>('rir IS NULL OR rir BETWEEN 0 AND 10'),
  )();
  IntColumn get completedAt => integer().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SessionDropStages extends Table {
  @override
  String get tableName => 'session_drop_stages';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get sessionSetId =>
      text().references(SessionSets, #id, onDelete: KeyAction.cascade)();
  IntColumn get stageNumber => integer()();
  BoolColumn get completed => boolean()();
  BoolColumn get reachedMuscularFailure =>
      boolean().withDefault(const Constant(false))();
  IntColumn get reps => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get durationMs => integer().nullable()();
  RealColumn get distanceM => real().nullable()();
  RealColumn get rpe => real().nullable().check(
    const CustomExpression<bool>('rpe IS NULL OR rpe BETWEEN 1 AND 10'),
  )();
  IntColumn get rir => integer().nullable().check(
    const CustomExpression<bool>('rir IS NULL OR rir BETWEEN 0 AND 10'),
  )();
  IntColumn get completedAt => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class RestPeriods extends Table {
  @override
  String get tableName => 'rest_periods';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get sessionExerciseId =>
      text().references(SessionExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get startedAt => integer()();
  IntColumn get endedAt => integer().nullable()();
  IntColumn get plannedMs => integer().nullable()();
  IntColumn get elapsedMs => integer().withDefault(const Constant(0))();
  TextColumn get source => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PersonalRecords extends Table {
  @override
  String get tableName => 'personal_records';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.restrict)();
  TextColumn get recordType => text()();
  RealColumn get value => real()();
  TextColumn get unit => text()();
  IntColumn get achievedAt => integer()();
  TextColumn get sessionId => text().nullable().references(
    WorkoutSessions,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get sessionSetId => text().nullable().references(
    SessionSets,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (session_set_id IS NULL OR session_id IS NOT NULL)',
  ];
}

class BodyMeasurements extends Table {
  @override
  String get tableName => 'body_measurements';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  IntColumn get measuredAt => integer()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get bodyFatPercent => real().nullable()();
  RealColumn get chestCm => real().nullable()();
  RealColumn get waistCm => real().nullable()();
  RealColumn get hipsCm => real().nullable()();
  RealColumn get armCm => real().nullable()();
  RealColumn get thighCm => real().nullable()();
  RealColumn get calfCm => real().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TimerPresets extends Table {
  @override
  String get tableName => 'timer_presets';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get name => text()();
  TextColumn get timerType => text()();
  TextColumn get configurationJson => text()();
  IntColumn get configurationVersion => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TimerRuns extends Table {
  @override
  String get tableName => 'timer_runs';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get presetId => text().nullable().references(
    TimerPresets,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get workoutSessionId => text().nullable().references(
    WorkoutSessions,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get timerType => text()();
  IntColumn get startedAt => integer()();
  IntColumn get endedAt => integer().nullable()();
  IntColumn get elapsedMs => integer().withDefault(const Constant(0))();
  TextColumn get configurationJson => text()();
  IntColumn get configurationVersion => integer()();
  TextColumn get status => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CardioGuidedTemplates extends Table {
  @override
  String get tableName => 'cardio_guided_templates';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get profileId =>
      text().references(AppProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get name => text()();
  TextColumn get activityType => text()();
  TextColumn get description => text().nullable()();
  IntColumn get configurationVersion => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CardioGuidedPhases extends Table {
  @override
  String get tableName => 'cardio_guided_phases';

  TextColumn get id => text().clientDefault(newUuidV4)();
  TextColumn get templateId => text().references(
    CardioGuidedTemplates,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get phaseNumber => integer()();
  TextColumn get phaseType => text()();
  IntColumn get durationMs => integer().nullable()();
  RealColumn get distanceM => real().nullable()();
  RealColumn get targetSpeedKph => real().nullable()();
  RealColumn get targetInclinePercent => real().nullable()();
  IntColumn get targetHeartRateBpm => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
