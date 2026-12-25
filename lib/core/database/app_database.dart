import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/exercise_library/data/database/exercise_library_dao.dart';
import '../../features/profile/data/database/profile_dao.dart';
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
  ],
  daos: [ProfileDao, ExerciseLibraryDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : this.withExecutor(driftDatabase(name: 'liftriq'));

  AppDatabase.forTesting() : this.withExecutor(NativeDatabase.memory());

  AppDatabase.withExecutor(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _createIndexes();
    },
    onUpgrade: (migrator, from, to) async {
      throw StateError(
        'No migration path is defined from schema $from to schema $to.',
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      final result = await customSelect('PRAGMA foreign_keys').getSingle();
      if (result.read<int>('foreign_keys') != 1) {
        throw StateError(
          'SQLite foreign-key enforcement could not be enabled.',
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
