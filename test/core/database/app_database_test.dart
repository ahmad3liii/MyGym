import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liftriq/core/database/app_database.dart';
import 'package:liftriq/core/database/uuid.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase database;

  setUp(() async {
    database = AppDatabase.forTesting();
    await database.initialize();
  });

  tearDown(() => database.close());

  test('initializes schema version 1 and reopens persistent data', () async {
    final directory = await Directory.systemTemp.createTemp('liftriq-db-');
    final file = File(
      '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
    );
    var persistentDatabase = AppDatabase.withExecutor(NativeDatabase(file));
    await persistentDatabase.initialize();
    expect(
      (await persistentDatabase.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version'),
      1,
    );
    await persistentDatabase
        .into(persistentDatabase.appProfiles)
        .insert(_profile());
    await persistentDatabase.close();

    persistentDatabase = AppDatabase.withExecutor(NativeDatabase(file));
    await persistentDatabase.initialize();
    expect(
      await persistentDatabase.profileDao.getCanonicalProfile(),
      isNotNull,
    );
    await persistentDatabase.close();
    await directory.delete(recursive: true);
  });

  test('enforces foreign keys and canonical profile singleton', () async {
    final foreignKeys = await database
        .customSelect('PRAGMA foreign_keys')
        .getSingle();
    expect(foreignKeys.read<int>('foreign_keys'), 1);

    await database.profileDao.insertProfile(_profile());
    await expectLater(
      database.profileDao.insertProfile(_profile()),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      database.profileDao.insertProfile(
        AppProfilesCompanion.insert(
          singletonKey: 2,
          displayName: 'Second key',
          preferredLanguage: 'en',
          preferredWeightUnit: 'kg',
          preferredDistanceUnit: 'km',
          createdAt: 1,
          updatedAt: 1,
        ),
      ),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      database.profileDao.insertGoal(
        PersonalTrainingGoalsCompanion.insert(
          id: Value(newUuidV4()),
          profileId: '00000000-0000-4000-8000-000000000000',
          goalType: 'strength',
          status: 'active',
          priority: const Value(0),
          createdAt: 1,
          updatedAt: 1,
        ),
      ),
      throwsA(isA<Exception>()),
    );
    final profileId = (await database.profileDao.getCanonicalProfile())!.id;
    await expectLater(
      database.profileDao.insertGoal(
        PersonalTrainingGoalsCompanion.insert(
          id: Value(newUuidV4()),
          profileId: profileId,
          goalType: 'unknown',
          status: 'active',
          priority: const Value(0),
          createdAt: 1,
          updatedAt: 1,
        ),
      ),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      database.profileDao.insertGoal(
        PersonalTrainingGoalsCompanion.insert(
          id: Value(newUuidV4()),
          profileId: profileId,
          goalType: 'strength',
          status: 'active',
          priority: const Value(-1),
          createdAt: 1,
          updatedAt: 1,
        ),
      ),
      throwsA(isA<Exception>()),
    );
  });

  test(
    'profile and goals support CRUD and active-priority restoration',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profile = await database.profileDao.getCanonicalProfile();
      expect(profile, isNotNull);
      expect(isCanonicalUuidV4(profile!.id), isTrue);
      final updatedProfile = profile.copyWith(
        displayName: 'Updated',
        updatedAt: 2,
      );
      expect(await database.profileDao.updateProfile(updatedProfile), isTrue);

      final profileId = updatedProfile.id;
      final goalId = newUuidV4();
      await database.profileDao.insertGoal(
        PersonalTrainingGoalsCompanion.insert(
          id: Value(goalId),
          profileId: profileId,
          goalType: 'strength',
          status: 'active',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final goal = await database.profileDao.getGoal(goalId);
      expect(goal, isNotNull);
      expect(goal!.priority, 0);
      await database.profileDao.updateGoal(
        goal.copyWith(status: 'paused', updatedAt: 2),
      );
      await database.profileDao.softDeleteGoal(goalId, 3);
      final replacementId = newUuidV4();
      await database.profileDao.insertGoal(
        PersonalTrainingGoalsCompanion.insert(
          id: Value(replacementId),
          profileId: profileId,
          goalType: 'hypertrophy',
          status: 'active',
          priority: const Value(0),
          createdAt: 4,
          updatedAt: 4,
        ),
      );
      await expectLater(
        database.profileDao.restoreGoal(goalId, 5),
        throwsA(isA<Exception>()),
      );
      await database.profileDao.softDeleteGoal(replacementId, 6);
      await database.profileDao.restoreGoal(goalId, 7);
      expect(
        (await database.profileDao.getGoalsForProfile(profileId)).single.id,
        goalId,
      );
    },
  );

  test(
    'exercise library CRUD enforces locales and active-name uniqueness',
    () async {
      final muscleId = newUuidV4();
      await database.exerciseLibraryDao.insertMuscleGroup(
        MuscleGroupsCompanion.insert(
          id: Value(muscleId),
          nameKey: 'chest',
          region: 'upper',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final muscle = await database.exerciseLibraryDao.getMuscleGroup(muscleId);
      expect(muscle, isNotNull);
      await database.exerciseLibraryDao.updateMuscleGroup(
        muscle!.copyWith(region: 'upper_body', updatedAt: 2),
      );
      await database.exerciseLibraryDao.softDeleteMuscleGroup(muscleId, 2);
      final restoredMuscle = newUuidV4();
      await database.exerciseLibraryDao.insertMuscleGroup(
        MuscleGroupsCompanion.insert(
          id: Value(restoredMuscle),
          nameKey: 'chest',
          region: 'upper',
          createdAt: 3,
          updatedAt: 3,
        ),
      );
      await expectLater(
        database.exerciseLibraryDao.restoreMuscleGroup(muscleId, 4),
        throwsA(isA<Exception>()),
      );

      final equipmentId = newUuidV4();
      await database.exerciseLibraryDao.insertEquipment(
        EquipmentCompanion.insert(
          id: Value(equipmentId),
          nameKey: 'barbell',
          category: 'free_weight',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final equipment = await database.exerciseLibraryDao.getEquipment(
        equipmentId,
      );
      expect(equipment, isNotNull);
      await database.exerciseLibraryDao.updateEquipment(
        equipment!.copyWith(category: 'barbell', updatedAt: 2),
      );
      await database.exerciseLibraryDao.softDeleteEquipment(equipmentId, 2);
      final replacementEquipmentId = newUuidV4();
      await database.exerciseLibraryDao.insertEquipment(
        EquipmentCompanion.insert(
          id: Value(replacementEquipmentId),
          nameKey: 'barbell',
          category: 'free_weight',
          createdAt: 3,
          updatedAt: 3,
        ),
      );
      await expectLater(
        database.exerciseLibraryDao.restoreEquipment(equipmentId, 4),
        throwsA(isA<Exception>()),
      );
      await database.exerciseLibraryDao.softDeleteEquipment(
        replacementEquipmentId,
        5,
      );
      await database.exerciseLibraryDao.restoreEquipment(equipmentId, 6);
      final exerciseId = newUuidV4();
      await database.exerciseLibraryDao.insertExercise(
        ExercisesCompanion.insert(
          id: Value(exerciseId),
          name: 'Bench press',
          nameNormalized: 'bench press',
          exerciseType: 'strength',
          defaultMeasureType: 'weight_reps',
          isCustom: false,
          source: 'starter',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final exercise = await database.exerciseLibraryDao.getExercise(
        exerciseId,
      );
      expect(exercise, isNotNull);
      await database.exerciseLibraryDao.updateExercise(
        exercise!.copyWith(name: 'Flat bench press', updatedAt: 2),
      );
      await database.exerciseLibraryDao.softDeleteExercise(exerciseId, 3);
      expect(
        await database.exerciseLibraryDao.searchExercises('bench'),
        isEmpty,
      );
      await database.exerciseLibraryDao.restoreExercise(exerciseId, 4);
      final localizationId = newUuidV4();
      await database.exerciseLibraryDao.insertLocalization(
        ExerciseLocalizationsCompanion.insert(
          id: Value(localizationId),
          exerciseId: exerciseId,
          locale: 'en',
          localizedName: 'Bench press',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      await database.exerciseLibraryDao.softDeleteLocalization(
        localizationId,
        2,
      );
      final activeLocalizationId = newUuidV4();
      await database.exerciseLibraryDao.insertLocalization(
        ExerciseLocalizationsCompanion.insert(
          id: Value(activeLocalizationId),
          exerciseId: exerciseId,
          locale: 'en',
          localizedName: 'Bench press',
          createdAt: 3,
          updatedAt: 3,
        ),
      );
      await expectLater(
        database.exerciseLibraryDao.restoreLocalization(localizationId, 4),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        database.exerciseLibraryDao.insertLocalization(
          ExerciseLocalizationsCompanion.insert(
            id: Value(newUuidV4()),
            exerciseId: exerciseId,
            locale: 'fr',
            localizedName: 'Développé couché',
            createdAt: 1,
            updatedAt: 1,
          ),
        ),
        throwsA(isA<Exception>()),
      );
      await database.exerciseLibraryDao.insertLocalization(
        ExerciseLocalizationsCompanion.insert(
          id: Value(newUuidV4()),
          exerciseId: exerciseId,
          locale: 'ar',
          localizedName: 'تمرين الضغط',
          createdAt: 5,
          updatedAt: 5,
        ),
      );

      await database.exerciseLibraryDao.insertMuscleGroup(
        MuscleGroupsCompanion.insert(
          id: Value(newUuidV4()),
          nameKey: 'triceps',
          region: 'upper',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final triceps =
          (await database.exerciseLibraryDao.getActiveMuscleGroups())
              .singleWhere((row) => row.nameKey == 'triceps');
      await database.exerciseLibraryDao.replaceMuscleGroups(
        exerciseId: exerciseId,
        links: [
          ExerciseMuscleGroupsCompanion.insert(
            exerciseId: exerciseId,
            muscleGroupId: triceps.id,
            role: 'primary',
            createdAt: 1,
          ),
        ],
        updatedAt: 2,
      );
      await database.exerciseLibraryDao.replaceEquipment(
        exerciseId: exerciseId,
        links: [
          ExerciseEquipmentCompanion.insert(
            exerciseId: exerciseId,
            equipmentId: equipmentId,
            createdAt: 1,
          ),
        ],
        updatedAt: 3,
      );

      expect(
        await database.exerciseLibraryDao.searchExercises('bench'),
        hasLength(1),
      );
      expect(
        await database.exerciseLibraryDao.getLocalizations(exerciseId),
        hasLength(2),
      );
      expect(
        await database.exerciseLibraryDao.getMuscleGroupsForExercise(
          exerciseId,
        ),
        hasLength(1),
      );
      expect(
        await database.exerciseLibraryDao.getEquipmentForExercise(exerciseId),
        hasLength(1),
      );
    },
  );

  test(
    'composite relationship keys and foreign-key deletion policies apply',
    () async {
      final exerciseId = newUuidV4();
      final muscleId = newUuidV4();
      await _insertExercise(database, exerciseId);
      await _insertMuscleGroup(database, muscleId);
      final link = ExerciseMuscleGroupsCompanion.insert(
        exerciseId: exerciseId,
        muscleGroupId: muscleId,
        role: 'primary',
        createdAt: 1,
      );
      await database.into(database.exerciseMuscleGroups).insert(link);
      await expectLater(
        database.into(database.exerciseMuscleGroups).insert(link),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        (database.delete(
          database.muscleGroups,
        )..where((row) => row.id.equals(muscleId))).go(),
        throwsA(isA<Exception>()),
      );
      await (database.delete(
        database.exercises,
      )..where((row) => row.id.equals(exerciseId))).go();
      expect(
        await database.exerciseLibraryDao.getMuscleGroupsForExercise(
          exerciseId,
        ),
        isEmpty,
      );
    },
  );

  test(
    'relationship reads hide soft-deleted endpoints and restore retained rows',
    () async {
      final exerciseId = newUuidV4();
      final muscleId = newUuidV4();
      final equipmentId = newUuidV4();
      await _insertExercise(database, exerciseId);
      await _insertMuscleGroup(database, muscleId);
      await database.exerciseLibraryDao.insertEquipment(
        EquipmentCompanion.insert(
          id: Value(equipmentId),
          nameKey: 'test_equipment',
          category: 'test',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      await database.exerciseLibraryDao.insertLocalization(
        ExerciseLocalizationsCompanion.insert(
          id: Value(newUuidV4()),
          exerciseId: exerciseId,
          locale: 'en',
          localizedName: 'Test exercise',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      await database.exerciseLibraryDao.replaceMuscleGroups(
        exerciseId: exerciseId,
        links: [
          ExerciseMuscleGroupsCompanion.insert(
            exerciseId: exerciseId,
            muscleGroupId: muscleId,
            role: 'primary',
            createdAt: 1,
          ),
        ],
        updatedAt: 1,
      );
      await database.exerciseLibraryDao.replaceEquipment(
        exerciseId: exerciseId,
        links: [
          ExerciseEquipmentCompanion.insert(
            exerciseId: exerciseId,
            equipmentId: equipmentId,
            createdAt: 1,
          ),
        ],
        updatedAt: 1,
      );

      expect(
        await database.exerciseLibraryDao.getLocalizations(exerciseId),
        hasLength(1),
      );
      expect(
        await database.exerciseLibraryDao.getMuscleGroupsForExercise(
          exerciseId,
        ),
        hasLength(1),
      );
      expect(
        await database.exerciseLibraryDao.getEquipmentForExercise(exerciseId),
        hasLength(1),
      );

      await database.exerciseLibraryDao.softDeleteMuscleGroup(muscleId, 2);
      expect(
        await database.exerciseLibraryDao.getMuscleGroupsForExercise(
          exerciseId,
        ),
        isEmpty,
      );
      expect(
        await (database.select(
          database.exerciseMuscleGroups,
        )..where((row) => row.exerciseId.equals(exerciseId))).get(),
        hasLength(1),
      );
      await database.exerciseLibraryDao.restoreMuscleGroup(muscleId, 3);
      expect(
        await database.exerciseLibraryDao.getMuscleGroupsForExercise(
          exerciseId,
        ),
        hasLength(1),
      );

      await database.exerciseLibraryDao.softDeleteEquipment(equipmentId, 4);
      expect(
        await database.exerciseLibraryDao.getEquipmentForExercise(exerciseId),
        isEmpty,
      );
      expect(
        await (database.select(
          database.exerciseEquipment,
        )..where((row) => row.exerciseId.equals(exerciseId))).get(),
        hasLength(1),
      );
      await database.exerciseLibraryDao.restoreEquipment(equipmentId, 5);
      expect(
        await database.exerciseLibraryDao.getEquipmentForExercise(exerciseId),
        hasLength(1),
      );

      await database.exerciseLibraryDao.softDeleteExercise(exerciseId, 6);
      expect(
        await database.exerciseLibraryDao.getLocalizations(exerciseId),
        isEmpty,
      );
      expect(
        await database.exerciseLibraryDao.getMuscleGroupsForExercise(
          exerciseId,
        ),
        isEmpty,
      );
      expect(
        await database.exerciseLibraryDao.getEquipmentForExercise(exerciseId),
        isEmpty,
      );
      expect(
        await (database.select(
          database.exerciseMuscleGroups,
        )..where((row) => row.exerciseId.equals(exerciseId))).get(),
        hasLength(1),
      );
      expect(
        await (database.select(
          database.exerciseEquipment,
        )..where((row) => row.exerciseId.equals(exerciseId))).get(),
        hasLength(1),
      );
      await database.exerciseLibraryDao.restoreExercise(exerciseId, 7);
      expect(
        await database.exerciseLibraryDao.getLocalizations(exerciseId),
        hasLength(1),
      );
      expect(
        await database.exerciseLibraryDao.getMuscleGroupsForExercise(
          exerciseId,
        ),
        hasLength(1),
      );
      expect(
        await database.exerciseLibraryDao.getEquipmentForExercise(exerciseId),
        hasLength(1),
      );
    },
  );

  test(
    'new localizations and relationships reject soft-deleted endpoints',
    () async {
      final exerciseId = newUuidV4();
      final muscleId = newUuidV4();
      final equipmentId = newUuidV4();
      await _insertExercise(database, exerciseId);
      await _insertMuscleGroup(database, muscleId);
      await database.exerciseLibraryDao.insertEquipment(
        EquipmentCompanion.insert(
          id: Value(equipmentId),
          nameKey: 'soft_deleted_equipment',
          category: 'test',
          createdAt: 1,
          updatedAt: 1,
        ),
      );

      await database.exerciseLibraryDao.softDeleteExercise(exerciseId, 2);
      await expectLater(
        database.exerciseLibraryDao.insertLocalization(
          ExerciseLocalizationsCompanion.insert(
            id: Value(newUuidV4()),
            exerciseId: exerciseId,
            locale: 'en',
            localizedName: 'Inactive',
            createdAt: 3,
            updatedAt: 3,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.exerciseLibraryDao.replaceMuscleGroups(
          exerciseId: exerciseId,
          links: const [],
          updatedAt: 3,
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.exerciseLibraryDao.replaceEquipment(
          exerciseId: exerciseId,
          links: const [],
          updatedAt: 3,
        ),
        throwsA(isA<StateError>()),
      );
      await database.exerciseLibraryDao.restoreExercise(exerciseId, 4);

      await database.exerciseLibraryDao.replaceMuscleGroups(
        exerciseId: exerciseId,
        links: [
          ExerciseMuscleGroupsCompanion.insert(
            exerciseId: exerciseId,
            muscleGroupId: muscleId,
            role: 'primary',
            createdAt: 5,
          ),
        ],
        updatedAt: 5,
      );
      await database.exerciseLibraryDao.replaceEquipment(
        exerciseId: exerciseId,
        links: [
          ExerciseEquipmentCompanion.insert(
            exerciseId: exerciseId,
            equipmentId: equipmentId,
            createdAt: 5,
          ),
        ],
        updatedAt: 5,
      );

      await database.exerciseLibraryDao.softDeleteMuscleGroup(muscleId, 6);
      await database.exerciseLibraryDao.softDeleteEquipment(equipmentId, 6);
      await expectLater(
        database.exerciseLibraryDao.replaceMuscleGroups(
          exerciseId: exerciseId,
          links: [
            ExerciseMuscleGroupsCompanion.insert(
              exerciseId: exerciseId,
              muscleGroupId: muscleId,
              role: 'primary',
              createdAt: 7,
            ),
          ],
          updatedAt: 7,
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.exerciseLibraryDao.replaceEquipment(
          exerciseId: exerciseId,
          links: [
            ExerciseEquipmentCompanion.insert(
              exerciseId: exerciseId,
              equipmentId: equipmentId,
              createdAt: 7,
            ),
          ],
          updatedAt: 7,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        await (database.select(
          database.exerciseMuscleGroups,
        )..where((row) => row.exerciseId.equals(exerciseId))).get(),
        hasLength(1),
      );
      expect(
        await (database.select(
          database.exerciseEquipment,
        )..where((row) => row.exerciseId.equals(exerciseId))).get(),
        hasLength(1),
      );
    },
  );

  test('DAOs reject explicitly supplied noncanonical IDs', () {
    expect(
      () => database.exerciseLibraryDao.insertExercise(
        ExercisesCompanion.insert(
          id: const Value('NOT-A-UUID'),
          name: 'Invalid ID exercise',
          nameNormalized: 'invalid id exercise',
          exerciseType: 'strength',
          defaultMeasureType: 'weight_reps',
          isCustom: false,
          source: 'test',
          createdAt: 1,
          updatedAt: 1,
        ),
      ),
      throwsArgumentError,
    );
  });

  test(
    'failed multi-table replacement rolls back the previous relationship',
    () async {
      const exerciseId = '00000000-0000-4000-8000-000000000001';
      const muscleId = '00000000-0000-4000-8000-000000000002';
      await _insertExercise(database, exerciseId);
      await _insertMuscleGroup(database, muscleId);
      await database
          .into(database.exerciseMuscleGroups)
          .insert(
            ExerciseMuscleGroupsCompanion.insert(
              exerciseId: exerciseId,
              muscleGroupId: muscleId,
              role: 'primary',
              createdAt: 1,
            ),
          );

      await expectLater(
        database.exerciseLibraryDao.replaceMuscleGroups(
          exerciseId: exerciseId,
          links: [
            ExerciseMuscleGroupsCompanion.insert(
              exerciseId: exerciseId,
              muscleGroupId: '00000000-0000-4000-8000-000000000003',
              role: 'primary',
              createdAt: 2,
            ),
          ],
          updatedAt: 2,
        ),
        throwsA(isA<StateError>()),
      );
      final links = await database.exerciseLibraryDao
          .getMuscleGroupsForExercise(exerciseId);
      expect(links, hasLength(1));
      expect(links.single.muscleGroupId, muscleId);
    },
  );
}

AppProfilesCompanion _profile() => AppProfilesCompanion.insert(
  singletonKey: 1,
  displayName: 'LIFTRIQ User',
  preferredLanguage: 'en',
  preferredWeightUnit: 'kg',
  preferredDistanceUnit: 'km',
  createdAt: 1,
  updatedAt: 1,
);

Future<void> _insertExercise(AppDatabase database, String id) async {
  await database.exerciseLibraryDao.insertExercise(
    ExercisesCompanion.insert(
      id: Value(id),
      name: 'Test exercise',
      nameNormalized: 'test exercise',
      exerciseType: 'strength',
      defaultMeasureType: 'weight_reps',
      isCustom: false,
      source: 'test',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
}

Future<void> _insertMuscleGroup(AppDatabase database, String id) async {
  await database.exerciseLibraryDao.insertMuscleGroup(
    MuscleGroupsCompanion.insert(
      id: Value(id),
      nameKey: 'test_muscle',
      region: 'upper',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
}
