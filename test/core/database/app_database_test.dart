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

  test('initializes schema version 2 and reopens persistent data', () async {
    final directory = await Directory.systemTemp.createTemp('liftriq-db-');
    final file = File(
      '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
    );
    var persistentDatabase = AppDatabase.withExecutor(NativeDatabase(file));
    await persistentDatabase.initialize();
    expect(
      (await persistentDatabase.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version'),
      2,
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

  test('program and goal CRUD preserve active partial uniqueness', () async {
    await database.profileDao.insertProfile(_profile());
    final profileId = (await database.profileDao.getCanonicalProfile())!.id;
    final programId = newUuidV4();
    await _insertProgram(database, programId, profileId);
    final program = await database.programDao.getProgram(programId);
    expect(program, isNotNull);
    await database.programDao.updateProgram(
      program!.copyWith(name: 'Updated program', updatedAt: 2),
    );
    expect(
      (await database.programDao.getProgram(programId))!.name,
      'Updated program',
    );

    final goalId = newUuidV4();
    await database.programDao.insertProgramGoal(
      ProgramGoalsCompanion.insert(
        id: Value(goalId),
        programId: programId,
        goalType: 'strength',
        status: 'active',
        priority: 1,
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    final goal = await database.programDao.getProgramGoal(goalId);
    expect(goal, isNotNull);
    await database.programDao.updateProgramGoal(
      goal!.copyWith(status: 'paused', updatedAt: 2),
    );
    expect(
      (await database.programDao.getGoalsForProgram(programId)).single.status,
      'paused',
    );

    await expectLater(
      database.programDao.insertProgramGoal(
        ProgramGoalsCompanion.insert(
          id: Value(newUuidV4()),
          programId: programId,
          goalType: 'hypertrophy',
          status: 'active',
          priority: 1,
          createdAt: 2,
          updatedAt: 2,
        ),
      ),
      throwsA(isA<Exception>()),
    );
    await database.programDao.softDeleteProgramGoal(goalId, 3);
    final replacementGoalId = newUuidV4();
    await database.programDao.insertProgramGoal(
      ProgramGoalsCompanion.insert(
        id: Value(replacementGoalId),
        programId: programId,
        goalType: 'hypertrophy',
        status: 'active',
        priority: 1,
        createdAt: 4,
        updatedAt: 4,
      ),
    );
    await expectLater(
      database.programDao.restoreProgramGoal(goalId, 5),
      throwsA(isA<Exception>()),
    );
    await database.programDao.softDeleteProgramGoal(replacementGoalId, 6);
    await database.programDao.restoreProgramGoal(goalId, 7);
    expect(
      (await database.programDao.getGoalsForProgram(programId)).single.id,
      goalId,
    );
  });

  test(
    'program weeks, days, templates, and schedules enforce ownership',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final firstProgramId = newUuidV4();
      final secondProgramId = newUuidV4();
      await _insertProgram(database, firstProgramId, profileId);
      await _insertProgram(database, secondProgramId, profileId);

      final genericTemplateId = newUuidV4();
      final firstProgramTemplateId = newUuidV4();
      final secondProgramTemplateId = newUuidV4();
      await _insertTemplate(database, genericTemplateId, profileId);
      await _insertTemplate(
        database,
        firstProgramTemplateId,
        profileId,
        programId: firstProgramId,
      );
      await _insertTemplate(
        database,
        secondProgramTemplateId,
        profileId,
        programId: secondProgramId,
      );
      await expectLater(
        _insertTemplate(
          database,
          newUuidV4(),
          newUuidV4(),
          programId: firstProgramId,
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.programDao.insertWorkoutTemplate(
          WorkoutTemplatesCompanion.insert(
            id: Value(newUuidV4()),
            profileId: newUuidV4(),
            programId: const Value(null),
            name: 'Foreign generic template',
            createdAt: 1,
            updatedAt: 1,
          ),
        ),
        throwsA(isA<StateError>()),
      );

      final firstWeekId = newUuidV4();
      final secondWeekId = newUuidV4();
      final otherFirstProgramWeekId = newUuidV4();
      await _insertProgramWeek(database, firstWeekId, firstProgramId, 1);
      await _insertProgramWeek(database, secondWeekId, secondProgramId, 1);
      await _insertProgramWeek(
        database,
        otherFirstProgramWeekId,
        firstProgramId,
        2,
      );
      final firstDayId = newUuidV4();
      final secondDayId = newUuidV4();
      final otherWeekDayId = newUuidV4();
      await _insertProgramDay(
        database,
        firstDayId,
        firstWeekId,
        templateId: genericTemplateId,
      );
      await _insertProgramDay(
        database,
        secondDayId,
        firstWeekId,
        dayNumber: 2,
        templateId: firstProgramTemplateId,
      );
      await _insertProgramDay(
        database,
        otherWeekDayId,
        otherFirstProgramWeekId,
      );
      final conflictingDayId = newUuidV4();
      await expectLater(
        _insertProgramDay(
          database,
          conflictingDayId,
          firstWeekId,
          templateId: secondProgramTemplateId,
        ),
        throwsA(isA<StateError>()),
      );
      expect(await database.programDao.getProgramDay(conflictingDayId), isNull);

      final date = '2026-12-25';
      final firstScheduleId = newUuidV4();
      final secondScheduleId = newUuidV4();
      await _insertSchedule(
        database,
        firstScheduleId,
        profileId,
        firstProgramId,
        date,
        weekId: firstWeekId,
        programDayId: firstDayId,
      );
      await _insertSchedule(
        database,
        secondScheduleId,
        profileId,
        firstProgramId,
        date,
        weekId: firstWeekId,
        programDayId: secondDayId,
      );
      expect(
        await database.programDao.getSchedulesForDate(profileId, date),
        hasLength(2),
      );

      final invalidScheduleId = newUuidV4();
      await expectLater(
        _insertSchedule(
          database,
          invalidScheduleId,
          profileId,
          firstProgramId,
          date,
          weekId: secondWeekId,
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        _insertSchedule(
          database,
          newUuidV4(),
          profileId,
          firstProgramId,
          date,
          weekId: firstWeekId,
          programDayId: otherWeekDayId,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        await database.programDao.getTrainingSchedule(invalidScheduleId),
        isNull,
      );
      await expectLater(
        _insertSchedule(
          database,
          newUuidV4(),
          newUuidV4(),
          firstProgramId,
          date,
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        _insertSchedule(
          database,
          newUuidV4(),
          profileId,
          firstProgramId,
          date,
          programDayId: firstDayId,
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        _insertSchedule(
          database,
          newUuidV4(),
          profileId,
          firstProgramId,
          date,
          weekId: firstWeekId,
          programDayId: newUuidV4(),
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test(
    'program week and day partial indexes allow tombstone replacement',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final programId = newUuidV4();
      await _insertProgram(database, programId, profileId);
      final weekId = newUuidV4();
      await _insertProgramWeek(database, weekId, programId, 1);
      final dayId = newUuidV4();
      await _insertProgramDay(database, dayId, weekId);

      await expectLater(
        _insertProgramWeek(database, newUuidV4(), programId, 1),
        throwsA(isA<Exception>()),
      );
      await database.programDao.softDeleteProgramWeek(weekId, 2);
      final replacementWeekId = newUuidV4();
      await _insertProgramWeek(database, replacementWeekId, programId, 1);
      await expectLater(
        database.programDao.restoreProgramWeek(weekId, 3),
        throwsA(isA<Exception>()),
      );
      await database.programDao.softDeleteProgramWeek(replacementWeekId, 4);
      await database.programDao.restoreProgramWeek(weekId, 5);

      await database.programDao.restoreProgramDay(dayId, 6);
      await database.programDao.softDeleteProgramDay(dayId, 7);
      final replacementDayId = newUuidV4();
      await _insertProgramDay(database, replacementDayId, weekId);
      await expectLater(
        database.programDao.restoreProgramDay(dayId, 8),
        throwsA(isA<Exception>()),
      );
      await database.programDao.softDeleteProgramDay(replacementDayId, 9);
      await database.programDao.restoreProgramDay(dayId, 10);
      expect(
        (await database.programDao.getDaysForWeek(weekId)).single.id,
        dayId,
      );
    },
  );

  test(
    'scheduled program day cannot move weeks while any schedule references it',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final programId = newUuidV4();
      await _insertProgram(database, programId, profileId);
      final originalWeekId = newUuidV4();
      final targetWeekId = newUuidV4();
      await _insertProgramWeek(database, originalWeekId, programId, 1);
      await _insertProgramWeek(database, targetWeekId, programId, 2);
      final dayId = newUuidV4();
      await _insertProgramDay(database, dayId, originalWeekId);
      final scheduleId = newUuidV4();
      await _insertSchedule(
        database,
        scheduleId,
        profileId,
        programId,
        '2026-12-25',
        weekId: originalWeekId,
        programDayId: dayId,
      );
      await database.programDao.softDeleteTrainingSchedule(scheduleId, 2);

      final day = await database.programDao.getProgramDay(dayId);
      await expectLater(
        database.programDao.updateProgramDay(
          day!.copyWith(weekId: targetWeekId, updatedAt: 3),
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        (await database.programDao.getProgramDay(dayId))!.weekId,
        originalWeekId,
      );
    },
  );

  test(
    'soft-deleting a shared generic template clears active day assignments only',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final firstProgramId = newUuidV4();
      final secondProgramId = newUuidV4();
      await _insertProgram(database, firstProgramId, profileId);
      await _insertProgram(database, secondProgramId, profileId);
      final genericTemplateId = newUuidV4();
      await _insertTemplate(database, genericTemplateId, profileId);
      final firstWeekId = newUuidV4();
      final secondWeekId = newUuidV4();
      await _insertProgramWeek(database, firstWeekId, firstProgramId, 1);
      await _insertProgramWeek(database, secondWeekId, secondProgramId, 1);
      final firstDayId = newUuidV4();
      final secondDayId = newUuidV4();
      await _insertProgramDay(
        database,
        firstDayId,
        firstWeekId,
        templateId: genericTemplateId,
      );
      await _insertProgramDay(
        database,
        secondDayId,
        secondWeekId,
        templateId: genericTemplateId,
      );
      final firstScheduleId = newUuidV4();
      final secondScheduleId = newUuidV4();
      await _insertSchedule(
        database,
        firstScheduleId,
        profileId,
        firstProgramId,
        '2026-12-25',
        weekId: firstWeekId,
        programDayId: firstDayId,
      );
      await _insertSchedule(
        database,
        secondScheduleId,
        profileId,
        secondProgramId,
        '2026-12-26',
        weekId: secondWeekId,
        programDayId: secondDayId,
      );

      await database.programDao.softDeleteWorkoutTemplate(
        genericTemplateId,
        10,
      );

      for (final dayId in [firstDayId, secondDayId]) {
        final day = await database.programDao.getProgramDay(dayId);
        expect(day!.deletedAt, isNull);
        expect(day.templateId, isNull);
        expect(day.updatedAt, 10);
      }
      for (final scheduleId in [firstScheduleId, secondScheduleId]) {
        final schedule = await database.programDao.getTrainingSchedule(
          scheduleId,
        );
        expect(schedule!.deletedAt, isNull);
      }
      expect(
        (await database.programDao.getWorkoutTemplate(
          genericTemplateId,
        ))!.deletedAt,
        10,
      );
    },
  );

  test('schedule insert and update require real YYYY-MM-DD dates', () async {
    await database.profileDao.insertProfile(_profile());
    final profileId = (await database.profileDao.getCanonicalProfile())!.id;
    final programId = newUuidV4();
    await _insertProgram(database, programId, profileId);
    final scheduleId = newUuidV4();

    for (final invalidDate in [
      '2024-02-30',
      '2024-2-09',
      '2024-02-09T00:00:00Z',
      'not-a-date',
    ]) {
      await expectLater(
        _insertSchedule(
          database,
          newUuidV4(),
          profileId,
          programId,
          invalidDate,
        ),
        throwsA(isA<FormatException>()),
      );
    }

    await _insertSchedule(
      database,
      scheduleId,
      profileId,
      programId,
      '2024-02-29',
    );
    final schedule = await database.programDao.getTrainingSchedule(scheduleId);
    await expectLater(
      database.programDao.updateTrainingSchedule(
        schedule!.copyWith(scheduledDate: '2023-02-29'),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      (await database.programDao.getTrainingSchedule(
        scheduleId,
      ))!.scheduledDate,
      '2024-02-29',
    );
  });

  test('schema v1 migration preserves profile and exercise data', () async {
    final directory = await Directory.systemTemp.createTemp('liftriq-v1-');
    final file = File(
      '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
    );
    final oldDatabase = AppDatabase.withExecutor(NativeDatabase(file));
    await oldDatabase.initialize();
    await oldDatabase.profileDao.insertProfile(_profile());
    final profileId = (await oldDatabase.profileDao.getCanonicalProfile())!.id;
    final exerciseId = newUuidV4();
    await _insertExercise(oldDatabase, exerciseId);
    await oldDatabase.exerciseLibraryDao.insertLocalization(
      ExerciseLocalizationsCompanion.insert(
        id: Value(newUuidV4()),
        exerciseId: exerciseId,
        locale: 'en',
        localizedName: 'Preserved exercise',
        createdAt: 1,
        updatedAt: 1,
      ),
    );

    for (final table in [
      'training_schedules',
      'program_days',
      'program_weeks',
      'program_goals',
      'workout_templates',
      'training_programs',
    ]) {
      await oldDatabase.customStatement('DROP TABLE $table');
    }
    await oldDatabase.customStatement('PRAGMA user_version = 1');
    await oldDatabase.close();

    final upgradedDatabase = AppDatabase.withExecutor(NativeDatabase(file));
    await upgradedDatabase.initialize();
    expect(
      (await upgradedDatabase.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version'),
      2,
    );
    expect(
      (await upgradedDatabase.profileDao.getCanonicalProfile())!.id,
      profileId,
    );
    expect(
      await upgradedDatabase.exerciseLibraryDao.getExercise(exerciseId),
      isNotNull,
    );
    expect(
      (await upgradedDatabase.exerciseLibraryDao.getLocalizations(
        exerciseId,
      )).single.localizedName,
      'Preserved exercise',
    );
    expect(
      await upgradedDatabase.customSelect('PRAGMA foreign_key_check').get(),
      isEmpty,
    );
    expect(
      (await upgradedDatabase.customSelect('PRAGMA foreign_keys').getSingle())
          .read<int>('foreign_keys'),
      1,
    );
    await upgradedDatabase.close();
    await directory.delete(recursive: true);
  });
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

Future<void> _insertProgram(
  AppDatabase database,
  String id,
  String profileId,
) async {
  await database.programDao.insertProgram(
    TrainingProgramsCompanion.insert(
      id: Value(id),
      profileId: profileId,
      name: 'Program',
      status: 'active',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
}

Future<void> _insertProgramWeek(
  AppDatabase database,
  String id,
  String programId,
  int weekNumber,
) async {
  await database.programDao.insertProgramWeek(
    ProgramWeeksCompanion.insert(
      id: Value(id),
      programId: programId,
      weekNumber: weekNumber,
      createdAt: 1,
      updatedAt: 1,
    ),
  );
}

Future<void> _insertTemplate(
  AppDatabase database,
  String id,
  String profileId, {
  String? programId,
}) async {
  await database.programDao.insertWorkoutTemplate(
    WorkoutTemplatesCompanion.insert(
      id: Value(id),
      profileId: profileId,
      programId: Value(programId),
      name: 'Template',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
}

Future<void> _insertProgramDay(
  AppDatabase database,
  String id,
  String weekId, {
  int dayNumber = 1,
  String? templateId,
}) async {
  await database.programDao.insertProgramDay(
    ProgramDaysCompanion.insert(
      id: Value(id),
      weekId: weekId,
      dayNumber: dayNumber,
      isRestDay: false,
      templateId: Value(templateId),
      createdAt: 1,
      updatedAt: 1,
    ),
  );
}

Future<void> _insertSchedule(
  AppDatabase database,
  String id,
  String profileId,
  String programId,
  String date, {
  String? weekId,
  String? programDayId,
}) async {
  await database.programDao.insertTrainingSchedule(
    TrainingSchedulesCompanion.insert(
      id: Value(id),
      profileId: profileId,
      programId: programId,
      weekId: Value(weekId),
      scheduledDate: date,
      programDayId: Value(programDayId),
      status: 'planned',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
}
