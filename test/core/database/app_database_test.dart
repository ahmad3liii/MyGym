import 'dart:io';

import 'package:drift/drift.dart' show Value, Variable, driftRuntimeOptions;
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

  test('initializes schema version 7 and reopens persistent data', () async {
    final directory = await Directory.systemTemp.createTemp('liftriq-db-');
    final file = File(
      '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
    );
    var persistentDatabase = AppDatabase.withExecutor(NativeDatabase(file));
    await persistentDatabase.initialize();
    expect(
      (await persistentDatabase.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version'),
      7,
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

  test(
    'template composition CRUD returns active rows in display order',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final templateId = newUuidV4();
      await _insertTemplate(database, templateId, profileId);
      final exerciseIds = List.generate(3, (_) => newUuidV4());
      for (final id in exerciseIds) {
        await _insertExercise(database, id);
      }
      final templateExerciseIds = [newUuidV4(), newUuidV4(), newUuidV4()];
      await database.programDao.addTemplateExercise(
        _templateExercise(
          id: templateExerciseIds[0],
          templateId: templateId,
          exerciseId: exerciseIds[0],
          sortOrder: 3,
        ),
      );
      await database.programDao.addTemplateExercise(
        _templateExercise(
          id: templateExerciseIds[1],
          templateId: templateId,
          exerciseId: exerciseIds[1],
          sortOrder: 1,
        ),
      );
      await database.programDao.addTemplateExercise(
        _templateExercise(
          id: templateExerciseIds[2],
          templateId: templateId,
          exerciseId: exerciseIds[2],
          sortOrder: 2,
        ),
      );
      final supersetId = newUuidV4();
      final singleId = newUuidV4();
      await database.programDao.createTemplateGroup(
        TemplateGroupsCompanion.insert(
          id: Value(supersetId),
          templateId: templateId,
          groupType: 'superset',
          sortOrder: 1,
          createdAt: 1,
          updatedAt: 1,
        ),
        memberExerciseIds: [templateExerciseIds[0], templateExerciseIds[1]],
      );
      await database.programDao.createTemplateGroup(
        TemplateGroupsCompanion.insert(
          id: Value(singleId),
          templateId: templateId,
          groupType: 'single',
          sortOrder: 0,
          createdAt: 1,
          updatedAt: 1,
        ),
        memberExerciseIds: [templateExerciseIds[2]],
      );

      final firstSetId = newUuidV4();
      final dropSetId = newUuidV4();
      await database.programDao.addTemplateSet(
        TemplateSetsCompanion.insert(
          id: Value(firstSetId),
          templateExerciseId: templateExerciseIds[1],
          setNumber: 2,
          setType: 'working',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      await database.programDao.addTemplateSet(
        TemplateSetsCompanion.insert(
          id: Value(dropSetId),
          templateExerciseId: templateExerciseIds[1],
          setNumber: 1,
          setType: 'drop',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final laterStageId = newUuidV4();
      final earlierStageId = newUuidV4();
      await database.programDao.addDropStage(
        DropStagesCompanion.insert(
          id: Value(laterStageId),
          templateSetId: dropSetId,
          stageNumber: 2,
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      await database.programDao.addDropStage(
        DropStagesCompanion.insert(
          id: Value(earlierStageId),
          templateSetId: dropSetId,
          stageNumber: 1,
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      await expectLater(
        database.programDao.addDropStage(
          DropStagesCompanion.insert(
            id: Value(newUuidV4()),
            templateSetId: firstSetId,
            stageNumber: 3,
            createdAt: 1,
            updatedAt: 1,
          ),
        ),
        throwsA(isA<StateError>()),
      );

      final composition = await database.programDao
          .getActiveTemplateComposition(templateId);
      expect(composition.groups.map((group) => group.id), [
        singleId,
        supersetId,
      ]);
      expect(composition.exercises.map((exercise) => exercise.id), [
        templateExerciseIds[1],
        templateExerciseIds[2],
        templateExerciseIds[0],
      ]);
      expect(composition.sets.map((set) => set.id), [dropSetId, firstSetId]);
      expect(composition.dropStages.map((stage) => stage.id), [
        earlierStageId,
        laterStageId,
      ]);

      final set = await database.programDao.getTemplateSet(dropSetId);
      expect(set, isNotNull);
      await database.programDao.updateTemplateSet(
        set!.copyWith(targetReps: const Value(8), updatedAt: 2),
      );
      expect(
        (await database.programDao.getTemplateSets(
          templateExerciseIds[1],
        )).first.targetReps,
        8,
      );
      final stage = await database.programDao.getDropStage(laterStageId);
      expect(stage, isNotNull);
      await database.programDao.updateDropStage(
        stage!.copyWith(restMs: const Value(30000), updatedAt: 2),
      );
      expect(
        (await database.programDao.getDropStages(dropSetId)).last.restMs,
        30000,
      );
    },
  );

  test('template group cardinalities are enforced atomically', () async {
    await database.profileDao.insertProfile(_profile());
    final profileId = (await database.profileDao.getCanonicalProfile())!.id;
    final templateId = newUuidV4();
    await _insertTemplate(database, templateId, profileId);

    var nextSortOrder = 0;
    for (final entry in <(String, int)>[
      ('single', 1),
      ('superset', 2),
      ('triset', 3),
      ('giant_set', 4),
    ]) {
      final members = <String>[];
      for (var i = 0; i < entry.$2; i++) {
        final exerciseId = newUuidV4();
        await _insertExercise(database, exerciseId);
        final templateExerciseId = newUuidV4();
        await database.programDao.addTemplateExercise(
          _templateExercise(
            id: templateExerciseId,
            templateId: templateId,
            exerciseId: exerciseId,
            sortOrder: nextSortOrder++,
          ),
        );
        members.add(templateExerciseId);
      }
      await database.programDao.createTemplateGroup(
        TemplateGroupsCompanion.insert(
          id: Value(newUuidV4()),
          templateId: templateId,
          groupType: entry.$1,
          sortOrder: entry.$2,
          createdAt: 1,
          updatedAt: 1,
        ),
        memberExerciseIds: members,
      );
    }

    final ungroupedExerciseId = newUuidV4();
    await _insertExercise(database, ungroupedExerciseId);
    final ungroupedTemplateExerciseId = newUuidV4();
    await database.programDao.addTemplateExercise(
      _templateExercise(
        id: ungroupedTemplateExerciseId,
        templateId: templateId,
        exerciseId: ungroupedExerciseId,
        sortOrder: 10,
      ),
    );

    final invalidMemberExerciseId = newUuidV4();
    final invalidSourceExerciseId = newUuidV4();
    await _insertExercise(database, invalidSourceExerciseId);
    await database.programDao.addTemplateExercise(
      _templateExercise(
        id: invalidMemberExerciseId,
        templateId: templateId,
        exerciseId: invalidSourceExerciseId,
        sortOrder: 11,
      ),
    );
    final invalidGroupId = newUuidV4();
    await expectLater(
      database.programDao.createTemplateGroup(
        TemplateGroupsCompanion.insert(
          id: Value(invalidGroupId),
          templateId: templateId,
          groupType: 'superset',
          sortOrder: 11,
          createdAt: 1,
          updatedAt: 1,
        ),
        memberExerciseIds: [invalidMemberExerciseId],
      ),
      throwsA(isA<StateError>()),
    );
    expect(await database.programDao.getTemplateGroup(invalidGroupId), isNull);
  });

  test(
    'template groups enforce owner, atomic membership, and soft-delete rules',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final templateId = newUuidV4();
      final otherTemplateId = newUuidV4();
      await _insertTemplate(database, templateId, profileId);
      await _insertTemplate(database, otherTemplateId, profileId);
      final memberIds = <String>[];
      for (var i = 0; i < 2; i++) {
        final exerciseId = newUuidV4();
        await _insertExercise(database, exerciseId);
        final templateExerciseId = newUuidV4();
        await database.programDao.addTemplateExercise(
          _templateExercise(
            id: templateExerciseId,
            templateId: templateId,
            exerciseId: exerciseId,
            sortOrder: i,
          ),
        );
        memberIds.add(templateExerciseId);
      }
      final foreignExerciseId = newUuidV4();
      final foreignLibraryExerciseId = newUuidV4();
      await _insertExercise(database, foreignLibraryExerciseId);
      await database.programDao.addTemplateExercise(
        _templateExercise(
          id: foreignExerciseId,
          templateId: otherTemplateId,
          exerciseId: foreignLibraryExerciseId,
          sortOrder: 0,
        ),
      );

      final groupId = newUuidV4();
      await database.programDao.createTemplateGroup(
        TemplateGroupsCompanion.insert(
          id: Value(groupId),
          templateId: templateId,
          groupType: 'superset',
          sortOrder: 0,
          createdAt: 1,
          updatedAt: 1,
        ),
        memberExerciseIds: memberIds,
      );
      await expectLater(
        database.programDao.replaceTemplateGroupMembers(
          groupId: groupId,
          memberExerciseIds: [memberIds.first, foreignExerciseId],
          updatedAt: 2,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        (await database.programDao.getTemplateExercise(
          memberIds.last,
        ))!.groupId,
        groupId,
      );

      await database.programDao.softDeleteTemplateGroup(groupId, 3);
      for (final id in memberIds) {
        final member = await database.programDao.getTemplateExercise(id);
        expect(member!.groupId, isNull);
      }
      final deletedGroup = await database.programDao.getTemplateGroup(groupId);
      expect(deletedGroup!.deletedAt, 3);
      await database.programDao.restoreTemplateGroup(
        groupId,
        memberExerciseIds: memberIds,
        updatedAt: 4,
      );
      for (final id in memberIds) {
        expect(
          (await database.programDao.getTemplateExercise(id))!.groupId,
          groupId,
        );
      }
    },
  );

  test(
    'deleting a grouped exercise rolls back if it breaks group cardinality',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final templateId = newUuidV4();
      await _insertTemplate(database, templateId, profileId);
      final members = <String>[];
      for (var i = 0; i < 2; i++) {
        final libraryExerciseId = newUuidV4();
        await _insertExercise(database, libraryExerciseId);
        final templateExerciseId = newUuidV4();
        await database.programDao.addTemplateExercise(
          _templateExercise(
            id: templateExerciseId,
            templateId: templateId,
            exerciseId: libraryExerciseId,
            sortOrder: i,
          ),
        );
        members.add(templateExerciseId);
      }
      final groupId = newUuidV4();
      await database.programDao.createTemplateGroup(
        TemplateGroupsCompanion.insert(
          id: Value(groupId),
          templateId: templateId,
          groupType: 'superset',
          sortOrder: 0,
          createdAt: 1,
          updatedAt: 1,
        ),
        memberExerciseIds: members,
      );

      await expectLater(
        database.programDao.softDeleteTemplateExercise(members.first, 2),
        throwsA(isA<StateError>()),
      );
      expect(
        (await database.programDao.getTemplateExercise(
          members.first,
        ))!.deletedAt,
        isNull,
      );
      expect(
        (await database.programDao.getTemplateGroups(templateId)).single.id,
        groupId,
      );
    },
  );

  test(
    'template groups require an active template and survive restoration',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final templateId = newUuidV4();
      await _insertTemplate(database, templateId, profileId);
      final libraryExerciseId = newUuidV4();
      await _insertExercise(database, libraryExerciseId);
      final templateExerciseId = newUuidV4();
      await database.programDao.addTemplateExercise(
        _templateExercise(
          id: templateExerciseId,
          templateId: templateId,
          exerciseId: libraryExerciseId,
          sortOrder: 0,
        ),
      );
      final groupId = newUuidV4();
      await database.programDao.createTemplateGroup(
        TemplateGroupsCompanion.insert(
          id: Value(groupId),
          templateId: templateId,
          groupType: 'single',
          sortOrder: 0,
          createdAt: 1,
          updatedAt: 1,
        ),
        memberExerciseIds: [templateExerciseId],
      );

      await database.programDao.softDeleteWorkoutTemplate(templateId, 2);
      await expectLater(
        database.programDao.getTemplateGroups(templateId),
        throwsA(isA<StateError>()),
      );
      expect(await database.programDao.getTemplateGroup(groupId), isNotNull);

      await database.programDao.restoreWorkoutTemplate(templateId, 3);
      expect(
        (await database.programDao.getTemplateGroups(templateId)).single.id,
        groupId,
      );
    },
  );

  test(
    'template exercise and set tombstones filter reads and can be restored',
    () async {
      await database.profileDao.insertProfile(_profile());
      final profileId = (await database.profileDao.getCanonicalProfile())!.id;
      final templateId = newUuidV4();
      await _insertTemplate(database, templateId, profileId);
      final libraryExerciseId = newUuidV4();
      await _insertExercise(database, libraryExerciseId);
      final templateExerciseId = newUuidV4();
      await database.programDao.addTemplateExercise(
        _templateExercise(
          id: templateExerciseId,
          templateId: templateId,
          exerciseId: libraryExerciseId,
          sortOrder: 0,
        ),
      );
      final setId = newUuidV4();
      await database.programDao.addTemplateSet(
        TemplateSetsCompanion.insert(
          id: Value(setId),
          templateExerciseId: templateExerciseId,
          setNumber: 1,
          setType: 'working',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      expect(
        (await database.programDao.getActiveTemplateComposition(
          templateId,
        )).sets,
        hasLength(1),
      );

      await database.programDao.softDeleteTemplateExercise(
        templateExerciseId,
        2,
      );
      expect(
        (await database.programDao.getActiveTemplateComposition(
          templateId,
        )).exercises,
        isEmpty,
      );
      await database.programDao.restoreTemplateExercise(templateExerciseId, 3);
      await database.programDao.softDeleteTemplateSet(setId, 4);
      expect(
        await database.programDao.getTemplateSets(templateExerciseId),
        isEmpty,
      );
      await database.programDao.restoreTemplateSet(setId, 5);
      expect(
        await database.programDao.getTemplateSets(templateExerciseId),
        hasLength(1),
      );

      await expectLater(
        database.programDao.addTemplateSet(
          TemplateSetsCompanion.insert(
            id: Value(newUuidV4()),
            templateExerciseId: templateExerciseId,
            setNumber: 1,
            setType: 'working',
            createdAt: 6,
            updatedAt: 6,
          ),
        ),
        throwsA(isA<Exception>()),
      );
      await database.programDao.softDeleteTemplateSet(setId, 7);
      await database.programDao.addTemplateSet(
        TemplateSetsCompanion.insert(
          id: Value(newUuidV4()),
          templateExerciseId: templateExerciseId,
          setNumber: 1,
          setType: 'working',
          createdAt: 8,
          updatedAt: 8,
        ),
      );
      await expectLater(
        database.programDao.restoreTemplateSet(setId, 9),
        throwsA(isA<Exception>()),
      );
    },
  );

  test('drop stages require drop sets and preserve active order', () async {
    await database.profileDao.insertProfile(_profile());
    final profileId = (await database.profileDao.getCanonicalProfile())!.id;
    final templateId = newUuidV4();
    await _insertTemplate(database, templateId, profileId);
    final libraryExerciseId = newUuidV4();
    await _insertExercise(database, libraryExerciseId);
    final templateExerciseId = newUuidV4();
    await database.programDao.addTemplateExercise(
      _templateExercise(
        id: templateExerciseId,
        templateId: templateId,
        exerciseId: libraryExerciseId,
        sortOrder: 0,
      ),
    );
    final setId = newUuidV4();
    await database.programDao.addTemplateSet(
      TemplateSetsCompanion.insert(
        id: Value(setId),
        templateExerciseId: templateExerciseId,
        setNumber: 1,
        setType: 'drop',
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    final firstId = newUuidV4();
    final secondId = newUuidV4();
    await database.programDao.addDropStage(
      DropStagesCompanion.insert(
        id: Value(secondId),
        templateSetId: setId,
        stageNumber: 2,
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    await database.programDao.addDropStage(
      DropStagesCompanion.insert(
        id: Value(firstId),
        templateSetId: setId,
        stageNumber: 1,
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    expect(
      (await database.programDao.getDropStages(setId)).map((stage) => stage.id),
      [firstId, secondId],
    );
    final set = await database.programDao.getTemplateSet(setId);
    await expectLater(
      database.programDao.updateTemplateSet(
        set!.copyWith(setType: 'working', updatedAt: 2),
      ),
      throwsA(isA<StateError>()),
    );
    expect((await database.programDao.getTemplateSet(setId))!.setType, 'drop');

    await database.programDao.softDeleteDropStage(firstId, 3);
    expect(await database.programDao.getDropStages(setId), hasLength(1));
    await database.programDao.restoreDropStage(firstId, 4);
    expect(await database.programDao.getDropStages(setId), hasLength(2));
  });

  test(
    'schema v2 migration preserves existing data and creates composition',
    () async {
      final directory = await Directory.systemTemp.createTemp('liftriq-v2-');
      final file = File(
        '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
      );
      final v2Database = AppDatabase.withExecutor(NativeDatabase(file));
      await v2Database.initialize();
      await v2Database.profileDao.insertProfile(_profile());
      final profileId = (await v2Database.profileDao.getCanonicalProfile())!.id;
      final exerciseId = newUuidV4();
      await _insertExercise(v2Database, exerciseId);
      final programId = newUuidV4();
      await _insertProgram(v2Database, programId, profileId);
      final templateId = newUuidV4();
      await _insertTemplate(
        v2Database,
        templateId,
        profileId,
        programId: programId,
      );
      final weekId = newUuidV4();
      await _insertProgramWeek(v2Database, weekId, programId, 1);
      final dayId = newUuidV4();
      await _insertProgramDay(
        v2Database,
        dayId,
        weekId,
        templateId: templateId,
      );
      final scheduleId = newUuidV4();
      await _insertSchedule(
        v2Database,
        scheduleId,
        profileId,
        programId,
        '2026-12-25',
        weekId: weekId,
        programDayId: dayId,
      );

      for (final table in [
        'cardio_guided_phases',
        'timer_runs',
        'cardio_guided_templates',
        'timer_presets',
        'body_measurements',
        'personal_records',
        'rest_periods',
        'session_drop_stages',
        'session_sets',
        'session_exercises',
        'session_exercise_groups',
        'workout_sessions',
        'drop_stages',
        'template_sets',
        'template_exercises',
        'template_groups',
      ]) {
        await v2Database.customStatement('DROP TABLE $table');
      }
      await v2Database.customStatement('PRAGMA user_version = 2');
      await v2Database.close();

      final upgradedDatabase = AppDatabase.withExecutor(NativeDatabase(file));
      await upgradedDatabase.initialize();
      expect(
        (await upgradedDatabase.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        7,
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
        await upgradedDatabase.programDao.getProgram(programId),
        isNotNull,
      );
      expect(
        await upgradedDatabase.programDao.getWorkoutTemplate(templateId),
        isNotNull,
      );
      expect(await upgradedDatabase.programDao.getProgramDay(dayId), isNotNull);
      expect(
        await upgradedDatabase.programDao.getTrainingSchedule(scheduleId),
        isNotNull,
      );
      expect(
        await upgradedDatabase.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
      await upgradedDatabase.close();
      await directory.delete(recursive: true);
    },
  );

  test(
    'schema v5 migration preserves PR data and creates measurements',
    () async {
      final directory = await Directory.systemTemp.createTemp('liftriq-v5-');
      final file = File(
        '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
      );
      final v5Database = AppDatabase.withExecutor(NativeDatabase(file));
      await v5Database.initialize();
      await v5Database.profileDao.insertProfile(_profile());
      final profileId = (await v5Database.profileDao.getCanonicalProfile())!.id;
      final exerciseId = newUuidV4();
      await _insertExercise(v5Database, exerciseId);
      final recordId = newUuidV4();
      await v5Database.progressDao.createPersonalRecord(
        PersonalRecordsCompanion.insert(
          id: Value(recordId),
          profileId: profileId,
          exerciseId: exerciseId,
          recordType: 'max_weight',
          value: 75,
          unit: 'kg',
          achievedAt: 20,
          sessionId: const Value(null),
          sessionSetId: const Value(null),
          createdAt: 20,
          updatedAt: 20,
        ),
      );
      for (final table in [
        'cardio_guided_phases',
        'timer_runs',
        'cardio_guided_templates',
        'timer_presets',
      ]) {
        await v5Database.customStatement('DROP TABLE $table');
      }
      await v5Database.customStatement('DROP TABLE body_measurements');
      await v5Database.customStatement('PRAGMA user_version = 5');
      await v5Database.close();

      final upgradedDatabase = AppDatabase.withExecutor(NativeDatabase(file));
      await upgradedDatabase.initialize();
      expect(
        (await upgradedDatabase.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        7,
      );
      final preservedRecord = await upgradedDatabase.progressDao
          .getPersonalRecord(recordId);
      expect(preservedRecord, isNotNull);
      expect(preservedRecord!.value, 75);
      expect(preservedRecord.exerciseId, exerciseId);
      expect(
        await upgradedDatabase
            .customSelect(
              "SELECT name FROM sqlite_master "
              "WHERE type = 'table' AND name = 'body_measurements'",
            )
            .getSingleOrNull(),
        isNotNull,
      );
      expect(
        await upgradedDatabase.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
      await upgradedDatabase.close();
      await directory.delete(recursive: true);
    },
  );

  test(
    'schema v6 migration preserves PRs and measurements and creates timer/guided-cardio tables',
    () async {
      final directory = await Directory.systemTemp.createTemp('liftriq-v6-');
      final file = File(
        '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
      );
      final v6Database = AppDatabase.withExecutor(NativeDatabase(file));
      await v6Database.initialize();
      await v6Database.profileDao.insertProfile(_profile());
      final profileId = (await v6Database.profileDao.getCanonicalProfile())!.id;
      final exerciseId = newUuidV4();
      await _insertExercise(v6Database, exerciseId);
      final recordId = newUuidV4();
      await v6Database.progressDao.createPersonalRecord(
        PersonalRecordsCompanion.insert(
          id: Value(recordId),
          profileId: profileId,
          exerciseId: exerciseId,
          recordType: 'max_weight',
          value: 75,
          unit: 'kg',
          achievedAt: 20,
          sessionId: const Value(null),
          sessionSetId: const Value(null),
          createdAt: 20,
          updatedAt: 20,
        ),
      );
      final measurementId = newUuidV4();
      await v6Database.progressDao.createBodyMeasurement(
        BodyMeasurementsCompanion.insert(
          id: Value(measurementId),
          profileId: profileId,
          measuredAt: 30,
          weightKg: const Value(71.5),
          bodyFatPercent: const Value(null),
          chestCm: const Value(null),
          waistCm: const Value(null),
          hipsCm: const Value(null),
          armCm: const Value(null),
          thighCm: const Value(null),
          calfCm: const Value(null),
          notes: const Value('Preserved measurement'),
          createdAt: 30,
          updatedAt: 30,
          deletedAt: const Value(null),
        ),
      );
      for (final table in [
        'cardio_guided_phases',
        'timer_runs',
        'cardio_guided_templates',
        'timer_presets',
      ]) {
        await v6Database.customStatement('DROP TABLE $table');
      }
      await v6Database.customStatement('PRAGMA user_version = 6');
      await v6Database.close();

      final upgradedDatabase = AppDatabase.withExecutor(NativeDatabase(file));
      await upgradedDatabase.initialize();
      expect(
        (await upgradedDatabase.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        7,
      );
      final preservedRecord = await upgradedDatabase.progressDao
          .getPersonalRecord(recordId);
      expect(preservedRecord, isNotNull);
      expect(preservedRecord!.value, 75);
      final measurement = await upgradedDatabase.progressDao.getBodyMeasurement(
        measurementId,
      );
      expect(measurement, isNotNull);
      expect(measurement!.weightKg, 71.5);
      expect(measurement.notes, 'Preserved measurement');
      for (final table in [
        'timer_presets',
        'timer_runs',
        'cardio_guided_templates',
        'cardio_guided_phases',
      ]) {
        expect(
          await upgradedDatabase
              .customSelect(
                "SELECT name FROM sqlite_master "
                "WHERE type = 'table' AND name = ?",
                variables: [Variable.withString(table)],
              )
              .getSingleOrNull(),
          isNotNull,
          reason: '$table should be created by v7.',
        );
      }
      final indexes = await upgradedDatabase
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
          .get();
      expect(
        indexes.map((row) => row.read<String>('name')),
        containsAll([
          'uq_cardio_guided_phase_number_active',
          'idx_timer_runs_profile_started',
        ]),
      );
      expect(
        await upgradedDatabase.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
      await upgradedDatabase.close();
      await directory.delete(recursive: true);
    },
  );

  test('schema v4 migration preserves data through v7', () async {
    final directory = await Directory.systemTemp.createTemp('liftriq-v4-');
    final file = File(
      '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
    );
    final v4Database = AppDatabase.withExecutor(NativeDatabase(file));
    await v4Database.initialize();
    await v4Database.profileDao.insertProfile(_profile());
    final profileId = (await v4Database.profileDao.getCanonicalProfile())!.id;
    final exerciseId = newUuidV4();
    await _insertExercise(v4Database, exerciseId);
    final sessionId = await v4Database.workoutDao.startSession(
      profileId: profileId,
      startedAt: 10,
    );
    final sessionExerciseId = newUuidV4();
    await v4Database.workoutDao.addSessionExercise(
      SessionExercisesCompanion.insert(
        id: Value(sessionExerciseId),
        sessionId: sessionId,
        groupId: const Value(null),
        exerciseId: exerciseId,
        sortOrder: 0,
        restMs: const Value(null),
        notes: const Value(null),
        createdAt: 11,
        updatedAt: 11,
      ),
    );
    await v4Database.workoutDao.addSessionSet(
      SessionSetsCompanion.insert(
        id: Value(newUuidV4()),
        sessionExerciseId: sessionExerciseId,
        setNumber: 1,
        setType: 'working',
        completed: false,
        reachedMuscularFailure: const Value(false),
        reps: const Value(5),
        weightKg: const Value(20),
        durationMs: const Value(null),
        distanceM: const Value(null),
        rpe: const Value(null),
        rir: const Value(null),
        completedAt: const Value(null),
        notes: const Value(null),
        createdAt: 12,
        updatedAt: 12,
      ),
    );
    for (final table in [
      'cardio_guided_phases',
      'timer_runs',
      'cardio_guided_templates',
      'timer_presets',
    ]) {
      await v4Database.customStatement('DROP TABLE $table');
    }
    await v4Database.customStatement('DROP TABLE personal_records');
    await v4Database.customStatement('DROP TABLE body_measurements');
    await v4Database.customStatement('PRAGMA user_version = 4');
    await v4Database.close();

    final upgradedDatabase = AppDatabase.withExecutor(NativeDatabase(file));
    await upgradedDatabase.initialize();
    expect(
      (await upgradedDatabase.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version'),
      7,
    );
    expect(
      (await upgradedDatabase.profileDao.getCanonicalProfile())!.id,
      profileId,
    );
    expect(
      await upgradedDatabase.exerciseLibraryDao.getExercise(exerciseId),
      isNotNull,
    );
    expect(await upgradedDatabase.workoutDao.getSession(sessionId), isNotNull);
    expect(
      await upgradedDatabase.workoutDao.getSessionExercises(sessionId),
      hasLength(1),
    );
    expect(
      await upgradedDatabase.workoutDao.getSessionSets(sessionExerciseId),
      hasLength(1),
    );
    expect(
      await upgradedDatabase
          .customSelect(
            "SELECT name FROM sqlite_master "
            "WHERE type = 'table' AND name = 'personal_records'",
          )
          .getSingleOrNull(),
      isNotNull,
    );
    expect(
      await upgradedDatabase
          .customSelect(
            "SELECT name FROM sqlite_master "
            "WHERE type = 'table' AND name = 'body_measurements'",
          )
          .getSingleOrNull(),
      isNotNull,
    );
    expect(
      await upgradedDatabase.customSelect('PRAGMA foreign_key_check').get(),
      isEmpty,
    );
    await upgradedDatabase.close();
    await directory.delete(recursive: true);
  });

  test(
    'schema v3 migration preserves data and creates session tables',
    () async {
      final directory = await Directory.systemTemp.createTemp('liftriq-v3-');
      final file = File(
        '${directory.path}${Platform.pathSeparator}liftriq.sqlite',
      );
      final v3Database = AppDatabase.withExecutor(NativeDatabase(file));
      await v3Database.initialize();
      await v3Database.profileDao.insertProfile(_profile());
      final profileId = (await v3Database.profileDao.getCanonicalProfile())!.id;
      final exerciseId = newUuidV4();
      await _insertExercise(v3Database, exerciseId);
      final programId = newUuidV4();
      await _insertProgram(v3Database, programId, profileId);
      for (final table in [
        'cardio_guided_phases',
        'timer_runs',
        'cardio_guided_templates',
        'timer_presets',
        'body_measurements',
        'personal_records',
        'rest_periods',
        'session_drop_stages',
        'session_sets',
        'session_exercises',
        'session_exercise_groups',
        'workout_sessions',
      ]) {
        await v3Database.customStatement('DROP TABLE $table');
      }
      await v3Database.customStatement('PRAGMA user_version = 3');
      await v3Database.close();

      final upgradedDatabase = AppDatabase.withExecutor(NativeDatabase(file));
      await upgradedDatabase.initialize();
      expect(
        (await upgradedDatabase.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        7,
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
        await upgradedDatabase.programDao.getProgram(programId),
        isNotNull,
      );
      for (final table in [
        'workout_sessions',
        'session_exercise_groups',
        'session_exercises',
        'session_sets',
        'session_drop_stages',
        'rest_periods',
        'personal_records',
        'body_measurements',
        'timer_presets',
        'timer_runs',
        'cardio_guided_templates',
        'cardio_guided_phases',
      ]) {
        final result = await upgradedDatabase
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
              variables: [Variable.withString(table)],
            )
            .getSingleOrNull();
        expect(result, isNotNull, reason: '$table should be created by v4.');
      }
      expect(
        await upgradedDatabase.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
      await upgradedDatabase.close();
      await directory.delete(recursive: true);
    },
  );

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
      'cardio_guided_phases',
      'timer_runs',
      'cardio_guided_templates',
      'timer_presets',
      'rest_periods',
      'personal_records',
      'body_measurements',
      'session_drop_stages',
      'session_sets',
      'session_exercises',
      'session_exercise_groups',
      'workout_sessions',
      'drop_stages',
      'template_sets',
      'template_exercises',
      'template_groups',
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
      7,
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

TemplateExercisesCompanion _templateExercise({
  required String id,
  required String templateId,
  required String exerciseId,
  required int sortOrder,
}) => TemplateExercisesCompanion.insert(
  id: Value(id),
  templateId: templateId,
  exerciseId: exerciseId,
  sortOrder: sortOrder,
  createdAt: 1,
  updatedAt: 1,
);
