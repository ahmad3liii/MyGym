import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:liftriq/core/database/app_database.dart';
import 'package:liftriq/core/database/uuid.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase database;
  late String profileId;
  late String exerciseId;

  setUp(() async {
    database = AppDatabase.forTesting();
    await database.initialize();
    await database.profileDao.insertProfile(
      AppProfilesCompanion.insert(
        singletonKey: 1,
        displayName: 'LIFTRIQ User',
        preferredLanguage: 'en',
        preferredWeightUnit: 'kg',
        preferredDistanceUnit: 'km',
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    profileId = (await database.profileDao.getCanonicalProfile())!.id;
    exerciseId = await _createExercise(database);
  });

  tearDown(() => database.close());

  test(
    'template start snapshots structure and ad-hoc start stays untemplated',
    () async {
      final programId = newUuidV4();
      await database.programDao.insertProgram(
        TrainingProgramsCompanion.insert(
          id: Value(programId),
          profileId: profileId,
          name: 'Program',
          status: 'active',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final templateId = await _createTemplate(
        database,
        profileId,
        exerciseId,
        programId: programId,
      );
      final weekId = newUuidV4();
      await database.programDao.insertProgramWeek(
        ProgramWeeksCompanion.insert(
          id: Value(weekId),
          programId: programId,
          weekNumber: 1,
          createdAt: 2,
          updatedAt: 2,
        ),
      );
      final dayId = newUuidV4();
      await database.programDao.insertProgramDay(
        ProgramDaysCompanion.insert(
          id: Value(dayId),
          weekId: weekId,
          dayNumber: 1,
          isRestDay: false,
          templateId: Value(templateId),
          createdAt: 3,
          updatedAt: 3,
        ),
      );
      final scheduleId = newUuidV4();
      await database.programDao.insertTrainingSchedule(
        TrainingSchedulesCompanion.insert(
          id: Value(scheduleId),
          profileId: profileId,
          programId: programId,
          weekId: Value(weekId),
          scheduledDate: '2026-12-25',
          programDayId: Value(dayId),
          status: 'planned',
          createdAt: 4,
          updatedAt: 4,
        ),
      );

      final sessionId = await database.workoutDao.startSession(
        profileId: profileId,
        scheduleId: scheduleId,
        startedAt: 100,
      );
      final session = (await database.workoutDao.getSession(sessionId))!;
      expect(session.templateId, templateId);
      expect(session.programDayId, dayId);
      expect(
        (await database.workoutDao.getSessionExercises(sessionId)),
        hasLength(1),
      );
      expect(
        (await database.workoutDao.getSessionExerciseGroups(sessionId)),
        hasLength(1),
      );
      final sessionExercise = (await database.workoutDao.getSessionExercises(
        sessionId,
      )).single;
      expect(sessionExercise.restMs, 45);
      expect(sessionExercise.notes, 'Original notes');
      final sessionSet = (await database.workoutDao.getSessionSets(
        sessionExercise.id,
      )).single;
      expect(sessionSet.setType, 'drop');
      expect(sessionSet.reps, 10);
      expect(sessionSet.weightKg, 20);
      expect(sessionSet.completed, isFalse);
      expect(
        await database.workoutDao.getSessionDropStages(sessionSet.id),
        hasLength(1),
      );

      final templateExercise = (await database.programDao.getTemplateExercises(
        templateId,
      )).single;
      await database.programDao.updateTemplateExercise(
        templateExercise.copyWith(
          notes: const Value('Edited notes'),
          updatedAt: 50,
        ),
      );
      final templateSet = (await database.programDao.getTemplateSets(
        templateExercise.id,
      )).single;
      await database.programDao.updateTemplateSet(
        templateSet.copyWith(targetReps: const Value(20), updatedAt: 51),
      );
      expect(
        (await database.workoutDao.getSessionExercise(
          sessionExercise.id,
        ))!.notes,
        'Original notes',
      );
      expect(
        (await database.workoutDao.getSessionSet(sessionSet.id))!.reps,
        10,
      );
      final adhocId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 200,
      );
      expect(
        (await database.workoutDao.getSession(adhocId))!.templateId,
        isNull,
      );
      expect(await database.workoutDao.getSessionExercises(adhocId), isEmpty);

      await expectLater(
        database.workoutDao.startSession(
          profileId: profileId,
          scheduleId: scheduleId,
          programDayId: newUuidV4(),
          startedAt: 300,
        ),
        throwsA(isA<StateError>()),
      );
      final otherProgramId = newUuidV4();
      await database.programDao.insertProgram(
        TrainingProgramsCompanion.insert(
          id: Value(otherProgramId),
          profileId: profileId,
          name: 'Other program',
          status: 'active',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
      final incompatibleTemplateId = await _createTemplate(
        database,
        profileId,
        exerciseId,
        programId: otherProgramId,
      );
      await expectLater(
        database.workoutDao.startSession(
          profileId: profileId,
          scheduleId: scheduleId,
          templateId: incompatibleTemplateId,
          startedAt: 301,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        await database.workoutDao.getSessionsForProfile(profileId),
        hasLength(2),
      );
    },
  );

  test(
    'session lifecycle accounts for paused time and terminal timestamps',
    () async {
      final id = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 100,
      );
      final sessionExerciseId = await _addExercise(
        database,
        id,
        exerciseId,
        sortOrder: 0,
        updatedAt: 110,
      );
      final openRestId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(sessionExerciseId, id: openRestId, startedAt: 120),
      );
      await database.workoutDao.pauseSession(id, pausedAt: 150);
      final pausedRest = (await database.workoutDao.getRestPeriod(openRestId))!;
      expect(pausedRest.endedAt, 150);
      expect(pausedRest.elapsedMs, 30);
      expect(pausedRest.updatedAt, 150);
      expect(pausedRest.deletedAt, isNull);
      await expectLater(
        database.workoutDao.updateSessionDetails(
          id,
          updatedAt: 200,
          name: const Value('While paused'),
        ),
        throwsA(isA<StateError>()),
      );
      await database.workoutDao.resumeSession(id, resumedAt: 250);
      await database.workoutDao.pauseSession(id, pausedAt: 350);
      await database.workoutDao.completeSession(id, finishedAt: 400);
      final completed = (await database.workoutDao.getSession(id))!;
      expect(completed.status, 'completed');
      expect(completed.startedAt, 100);
      expect(completed.finishedAt, 400);
      expect(completed.pausedDurationMs, 150);
      expect(completed.updatedAt, 400);
      await expectLater(
        database.workoutDao.pauseSession(id, pausedAt: 500),
        throwsA(isA<StateError>()),
      );

      final abandonedId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 500,
      );
      await database.workoutDao.abandonSession(abandonedId, finishedAt: 550);
      expect(
        (await database.workoutDao.getSession(abandonedId))!.status,
        'abandoned',
      );
      expect(
        (await database.workoutDao.getSession(abandonedId))!.finishedAt,
        550,
      );
    },
  );

  test(
    'completion, abandonment and session deletion close open rests',
    () async {
      final completeId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final completeExerciseId = await _addExercise(
        database,
        completeId,
        exerciseId,
        sortOrder: 0,
        updatedAt: 2,
      );
      final completeRestId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(completeExerciseId, id: completeRestId, startedAt: 10),
      );
      await database.workoutDao.completeSession(completeId, finishedAt: 20);
      final completedRest = (await database.workoutDao.getRestPeriod(
        completeRestId,
      ))!;
      expect(completedRest.endedAt, 20);
      expect(completedRest.elapsedMs, 10);
      expect(completedRest.updatedAt, 20);
      expect(completedRest.deletedAt, isNull);

      final abandonId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 30,
      );
      final abandonExerciseId = await _addExercise(
        database,
        abandonId,
        await _createExercise(database),
        sortOrder: 0,
        updatedAt: 31,
      );
      final abandonRestId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(abandonExerciseId, id: abandonRestId, startedAt: 40),
      );
      await database.workoutDao.abandonSession(abandonId, finishedAt: 50);
      final abandonedRest = (await database.workoutDao.getRestPeriod(
        abandonRestId,
      ))!;
      expect(abandonedRest.endedAt, 50);
      expect(abandonedRest.elapsedMs, 10);
      expect(abandonedRest.updatedAt, 50);
      expect(abandonedRest.deletedAt, isNull);

      final deletedSessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 60,
      );
      final deletedSessionExerciseId = await _addExercise(
        database,
        deletedSessionId,
        await _createExercise(database),
        sortOrder: 0,
        updatedAt: 61,
      );
      final deletedSessionRestId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(
          deletedSessionExerciseId,
          id: deletedSessionRestId,
          startedAt: 70,
        ),
      );
      await database.workoutDao.softDeleteSession(deletedSessionId, 80);
      final deletedSessionRest = (await database.workoutDao.getRestPeriod(
        deletedSessionRestId,
      ))!;
      expect(deletedSessionRest.endedAt, 80);
      expect(deletedSessionRest.elapsedMs, 10);
      expect(deletedSessionRest.updatedAt, 80);
      expect(deletedSessionRest.deletedAt, isNull);
    },
  );

  test(
    'exercise deletion closes its open rest without deleting the record',
    () async {
      final sessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final sessionExerciseId = await _addExercise(
        database,
        sessionId,
        exerciseId,
        sortOrder: 0,
        updatedAt: 2,
      );
      final restId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(sessionExerciseId, id: restId, startedAt: 5),
      );
      await database.workoutDao.softDeleteSessionExercise(
        sessionExerciseId,
        10,
      );
      final rest = (await database.workoutDao.getRestPeriod(restId))!;
      expect(rest.endedAt, 10);
      expect(rest.elapsedMs, 5);
      expect(rest.updatedAt, 10);
      expect(rest.deletedAt, isNull);
    },
  );

  test(
    'rest closure rejects retroactive transition timestamps atomically',
    () async {
      final sessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final sessionExerciseId = await _addExercise(
        database,
        sessionId,
        exerciseId,
        sortOrder: 0,
        updatedAt: 2,
      );
      final restId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(sessionExerciseId, id: restId, startedAt: 20, updatedAt: 10),
      );
      await expectLater(
        database.workoutDao.pauseSession(sessionId, pausedAt: 15),
        throwsA(isA<ArgumentError>()),
      );
      var session = (await database.workoutDao.getSession(sessionId))!;
      var rest = (await database.workoutDao.getRestPeriod(restId))!;
      expect(session.status, 'active');
      expect(session.updatedAt, 10);
      expect(rest.endedAt, isNull);
      expect(rest.elapsedMs, 0);
      expect(rest.updatedAt, 10);

      await database.customStatement(
        'UPDATE rest_periods SET updated_at = 25 WHERE id = ?',
        [restId],
      );
      await expectLater(
        database.workoutDao.completeSession(sessionId, finishedAt: 21),
        throwsA(isA<ArgumentError>()),
      );
      session = (await database.workoutDao.getSession(sessionId))!;
      rest = (await database.workoutDao.getRestPeriod(restId))!;
      expect(session.status, 'active');
      expect(session.finishedAt, isNull);
      expect(rest.endedAt, isNull);
      expect(rest.elapsedMs, 0);
      expect(rest.updatedAt, 25);
    },
  );

  test(
    'all group cardinalities and session ownership are enforced atomically',
    () async {
      final sessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final exerciseIds = <String>[exerciseId];
      for (var index = 1; index < 4; index++) {
        exerciseIds.add(await _createExercise(database));
      }
      final sessionExerciseIds = <String>[];
      for (var index = 0; index < exerciseIds.length; index++) {
        sessionExerciseIds.add(
          await _addExercise(
            database,
            sessionId,
            exerciseIds[index],
            sortOrder: index,
            updatedAt: 10 + index,
          ),
        );
      }
      await expectLater(
        database.workoutDao.createSessionExerciseGroup(
          _group(sessionId, 'single', 0, 20),
          memberExerciseIds: sessionExerciseIds.take(2).toList(),
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        await database.workoutDao.getSessionExerciseGroups(sessionId),
        isEmpty,
      );

      await _createGroup(database, sessionId, 'single', 0, 26, [
        sessionExerciseIds[0],
      ]);
      await _createGroup(database, sessionId, 'superset', 1, 27, [
        sessionExerciseIds[1],
        sessionExerciseIds[2],
      ]);
      await _createGroup(database, sessionId, 'giant_set', 2, 31, [
        sessionExerciseIds[3],
        await _addExercise(
          database,
          sessionId,
          await _createExercise(database),
          sortOrder: 4,
          updatedAt: 28,
        ),
        await _addExercise(
          database,
          sessionId,
          await _createExercise(database),
          sortOrder: 5,
          updatedAt: 29,
        ),
        await _addExercise(
          database,
          sessionId,
          await _createExercise(database),
          sortOrder: 6,
          updatedAt: 30,
        ),
      ]);
      final singleGroup = (await database.workoutDao.getSessionExerciseGroups(
        sessionId,
      )).first;
      await expectLater(
        database.workoutDao.updateSessionExerciseGroup(
          id: singleGroup.id,
          groupType: 'superset',
          sortOrder: singleGroup.sortOrder,
          updatedAt: 32,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        (await database.workoutDao.getSessionExerciseGroup(
          singleGroup.id,
        ))!.groupType,
        'single',
      );
      expect(
        await database.workoutDao.updateSessionExerciseGroup(
          id: singleGroup.id,
          groupType: 'single',
          sortOrder: singleGroup.sortOrder,
          updatedAt: 32,
        ),
        isTrue,
      );
      final triSessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 30,
      );
      final triIds = <String>[];
      for (var index = 0; index < 3; index++) {
        triIds.add(
          await _addExercise(
            database,
            triSessionId,
            await _createExercise(database),
            sortOrder: index,
            updatedAt: 31 + index,
          ),
        );
      }
      await _createGroup(database, triSessionId, 'triset', 0, 40, triIds);
      expect(
        await database.workoutDao.getSessionExerciseGroups(sessionId),
        hasLength(3),
      );
      expect(
        await database.workoutDao.getSessionExerciseGroups(triSessionId),
        hasLength(1),
      );

      final otherSessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 50,
      );
      final otherExerciseId = await _addExercise(
        database,
        otherSessionId,
        await _createExercise(database),
        sortOrder: 0,
        updatedAt: 51,
      );
      final sameSessionGroup =
          (await database.workoutDao.getSessionExerciseGroups(sessionId)).first;
      await expectLater(
        database.workoutDao.addSessionExercise(
          _sessionExercise(
            otherSessionId,
            exerciseId: await _createExercise(database),
            sortOrder: 1,
            updatedAt: 52,
            groupId: sameSessionGroup.id,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.workoutDao.replaceSessionExerciseGroupMembers(
          groupId: sameSessionGroup.id,
          memberExerciseIds: [otherExerciseId],
          updatedAt: 53,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        await database.workoutDao.getSessionExerciseGroups(otherSessionId),
        isEmpty,
      );
    },
  );

  test(
    'session exercises and sets support updates, tombstones and restoration',
    () async {
      final sessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final exerciseRowId = await _addExercise(
        database,
        sessionId,
        exerciseId,
        sortOrder: 0,
        updatedAt: 2,
      );
      final exercise = (await database.workoutDao.getSessionExercise(
        exerciseRowId,
      ))!;
      expect(
        await database.workoutDao.updateSessionExercise(
          exercise.copyWith(notes: const Value('Updated'), updatedAt: 3),
        ),
        isTrue,
      );
      final setId = newUuidV4();
      await database.workoutDao.addSessionSet(
        _set(exerciseRowId, id: setId, setNumber: 1, updatedAt: 4),
      );
      final set = (await database.workoutDao.getSessionSet(setId))!;
      expect(
        await database.workoutDao.updateSessionSet(
          set.copyWith(reps: const Value(8), updatedAt: 5),
        ),
        isTrue,
      );
      await database.workoutDao.softDeleteSessionSet(setId, 6);
      expect(await database.workoutDao.getSessionSets(exerciseRowId), isEmpty);
      await database.workoutDao.restoreSessionSet(setId, 7);
      expect(
        (await database.workoutDao.getSessionSets(exerciseRowId)).single.reps,
        8,
      );
      await database.workoutDao.softDeleteSessionExercise(exerciseRowId, 8);
      expect(await database.workoutDao.getSessionExercises(sessionId), isEmpty);
      await database.workoutDao.restoreSessionExercise(exerciseRowId, 9);
      expect(
        await database.workoutDao.getSessionExercises(sessionId),
        hasLength(1),
      );
    },
  );

  test('drop stages require drop sets and remain ordered', () async {
    final sessionId = await database.workoutDao.startSession(
      profileId: profileId,
      startedAt: 1,
    );
    final exerciseIdInSession = await _addExercise(
      database,
      sessionId,
      exerciseId,
      sortOrder: 0,
      updatedAt: 2,
    );
    final setId = newUuidV4();
    await database.workoutDao.addSessionSet(
      _set(
        exerciseIdInSession,
        id: setId,
        setNumber: 1,
        setType: 'working',
        updatedAt: 3,
      ),
    );
    await expectLater(
      database.workoutDao.addSessionDropStage(
        _dropStage(setId, stageNumber: 1, updatedAt: 4),
      ),
      throwsA(isA<StateError>()),
    );
    final set = (await database.workoutDao.getSessionSet(setId))!;
    await database.workoutDao.updateSessionSet(
      set.copyWith(setType: 'drop', updatedAt: 4),
    );
    await database.workoutDao.addSessionDropStage(
      _dropStage(setId, stageNumber: 2, updatedAt: 5),
    );
    await database.workoutDao.addSessionDropStage(
      _dropStage(setId, stageNumber: 1, updatedAt: 6),
    );
    expect(
      (await database.workoutDao.getSessionDropStages(
        setId,
      )).map((stage) => stage.stageNumber),
      [1, 2],
    );
  });

  test(
    'rest periods are exclusive, elapsed and returned chronologically',
    () async {
      final sessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final exerciseRowId = await _addExercise(
        database,
        sessionId,
        exerciseId,
        sortOrder: 0,
        updatedAt: 2,
      );
      final firstId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(exerciseRowId, id: firstId, startedAt: 10),
      );
      await expectLater(
        database.workoutDao.startRestPeriod(
          _rest(exerciseRowId, id: newUuidV4(), startedAt: 11),
        ),
        throwsA(isA<StateError>()),
      );
      await database.workoutDao.endRestPeriod(firstId, endedAt: 25);
      final secondId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(exerciseRowId, id: secondId, startedAt: 30),
      );
      await database.workoutDao.endRestPeriod(secondId, endedAt: 38);
      final periods = await database.workoutDao.getRestPeriods(exerciseRowId);
      expect(periods.map((period) => period.id), [firstId, secondId]);
      expect(periods.map((period) => period.elapsedMs), [15, 8]);
      expect(periods.map((period) => period.endedAt), [25, 38]);
      final thirdId = newUuidV4();
      await database.workoutDao.startRestPeriod(
        _rest(exerciseRowId, id: thirdId, startedAt: 40),
      );
      await database.workoutDao.softDeleteRestPeriod(thirdId, 41);
      await database.workoutDao.startRestPeriod(
        _rest(exerciseRowId, id: newUuidV4(), startedAt: 50),
      );
      await expectLater(
        database.workoutDao.restoreRestPeriod(thirdId, 51),
        throwsA(isA<StateError>()),
      );
    },
  );

  test(
    'group, session and child tombstones restore without dangling links',
    () async {
      final sessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final exerciseRowId = await _addExercise(
        database,
        sessionId,
        exerciseId,
        sortOrder: 0,
        updatedAt: 2,
      );
      final groupId = newUuidV4();
      await _createGroup(database, sessionId, 'single', 0, 3, [
        exerciseRowId,
      ], id: groupId);
      await database.workoutDao.softDeleteSessionExerciseGroup(groupId, 4);
      expect(
        (await database.workoutDao.getSessionExercise(exerciseRowId))!.groupId,
        isNull,
      );
      await database.workoutDao.restoreSessionExerciseGroup(
        groupId,
        memberExerciseIds: [exerciseRowId],
        updatedAt: 5,
      );
      expect(
        (await database.workoutDao.getSessionExercise(exerciseRowId))!.groupId,
        groupId,
      );

      final setId = newUuidV4();
      await database.workoutDao.addSessionSet(
        _set(exerciseRowId, id: setId, setNumber: 1, updatedAt: 6),
      );
      await database.workoutDao.softDeleteSessionSet(setId, 7);
      await database.workoutDao.restoreSessionSet(setId, 8);
      await database.workoutDao.softDeleteSessionExercise(exerciseRowId, 9);
      expect(
        await database.workoutDao.getSessionExerciseGroups(sessionId),
        isEmpty,
      );
      await database.workoutDao.restoreSessionExercise(exerciseRowId, 10);
      expect(
        (await database.workoutDao.getSessionExercise(exerciseRowId))!.groupId,
        isNull,
      );
      await database.workoutDao.softDeleteSession(sessionId, 11);
      expect(
        await database.workoutDao.getSessionsForProfile(profileId),
        isEmpty,
      );
      await database.workoutDao.restoreSession(sessionId, 12);
      expect(
        await database.workoutDao.getSessionsForProfile(profileId),
        hasLength(1),
      );
    },
  );

  test(
    'invalid profile and schedule consistency roll back session creation',
    () async {
      final before = await database.workoutDao.getSessionsForProfile(profileId);
      await expectLater(
        database.workoutDao.startSession(profileId: newUuidV4(), startedAt: 1),
        throwsA(isA<StateError>()),
      );
      expect(
        await database.workoutDao.getSessionsForProfile(profileId),
        before,
      );
    },
  );
}

Future<String> _createExercise(AppDatabase database) async {
  final id = newUuidV4();
  await database.exerciseLibraryDao.insertExercise(
    ExercisesCompanion.insert(
      id: Value(id),
      name: 'Test exercise',
      nameNormalized: id,
      exerciseType: 'strength',
      defaultMeasureType: 'weight_reps',
      isCustom: false,
      source: 'test',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
  return id;
}

Future<String> _createTemplate(
  AppDatabase database,
  String profileId,
  String exerciseId, {
  String? programId,
}) async {
  final templateId = newUuidV4();
  await database.programDao.insertWorkoutTemplate(
    WorkoutTemplatesCompanion.insert(
      id: Value(templateId),
      profileId: profileId,
      programId: Value(programId),
      name: 'Template',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
  final templateExerciseId = newUuidV4();
  await database.programDao.addTemplateExercise(
    TemplateExercisesCompanion.insert(
      id: Value(templateExerciseId),
      templateId: templateId,
      groupId: const Value(null),
      exerciseId: exerciseId,
      sortOrder: 0,
      targetRestMs: const Value(45),
      notes: const Value('Original notes'),
      createdAt: 2,
      updatedAt: 2,
    ),
  );
  await database.programDao.addTemplateSet(
    TemplateSetsCompanion.insert(
      id: Value(newUuidV4()),
      templateExerciseId: templateExerciseId,
      setNumber: 1,
      setType: 'drop',
      targetReps: const Value(10),
      targetWeightKg: const Value(20),
      targetRpe: const Value(8),
      targetRir: const Value(2),
      targetDurationMs: const Value(null),
      targetDistanceM: const Value(null),
      createdAt: 3,
      updatedAt: 3,
    ),
  );
  await database.programDao.createTemplateGroup(
    TemplateGroupsCompanion.insert(
      id: Value(newUuidV4()),
      templateId: templateId,
      groupType: 'single',
      sortOrder: 0,
      createdAt: 4,
      updatedAt: 4,
    ),
    memberExerciseIds: [templateExerciseId],
  );
  final templateSetId = (await database.programDao.getTemplateSets(
    templateExerciseId,
  )).single.id;
  await database.programDao.addDropStage(
    DropStagesCompanion.insert(
      id: Value(newUuidV4()),
      templateSetId: templateSetId,
      stageNumber: 1,
      targetReps: const Value(12),
      targetWeightKg: const Value(10),
      targetDurationMs: const Value(null),
      targetDistanceM: const Value(null),
      restMs: const Value(0),
      createdAt: 5,
      updatedAt: 5,
    ),
  );
  return templateId;
}

Future<String> _addExercise(
  AppDatabase database,
  String sessionId,
  String exerciseId, {
  required int sortOrder,
  required int updatedAt,
}) async {
  final id = newUuidV4();
  await database.workoutDao.addSessionExercise(
    _sessionExercise(
      sessionId,
      id: id,
      exerciseId: exerciseId,
      sortOrder: sortOrder,
      updatedAt: updatedAt,
    ),
  );
  return id;
}

SessionExercisesCompanion _sessionExercise(
  String sessionId, {
  String? id,
  required String exerciseId,
  required int sortOrder,
  required int updatedAt,
  String? groupId,
}) => SessionExercisesCompanion.insert(
  id: Value(id ?? newUuidV4()),
  sessionId: sessionId,
  groupId: Value(groupId),
  exerciseId: exerciseId,
  sortOrder: sortOrder,
  restMs: const Value(null),
  notes: const Value(null),
  createdAt: updatedAt,
  updatedAt: updatedAt,
);

SessionExerciseGroupsCompanion _group(
  String sessionId,
  String type,
  int order,
  int timestamp, {
  String? id,
}) => SessionExerciseGroupsCompanion.insert(
  id: Value(id ?? newUuidV4()),
  sessionId: sessionId,
  groupType: type,
  sortOrder: order,
  createdAt: timestamp,
  updatedAt: timestamp,
);

Future<void> _createGroup(
  AppDatabase database,
  String sessionId,
  String type,
  int order,
  int timestamp,
  List<String> memberIds, {
  String? id,
}) async {
  await database.workoutDao.createSessionExerciseGroup(
    _group(sessionId, type, order, timestamp, id: id),
    memberExerciseIds: memberIds,
  );
}

SessionSetsCompanion _set(
  String sessionExerciseId, {
  required String id,
  required int setNumber,
  required int updatedAt,
  String setType = 'working',
}) => SessionSetsCompanion.insert(
  id: Value(id),
  sessionExerciseId: sessionExerciseId,
  setNumber: setNumber,
  setType: setType,
  completed: false,
  reachedMuscularFailure: const Value(false),
  reps: const Value(null),
  weightKg: const Value(null),
  durationMs: const Value(null),
  distanceM: const Value(null),
  rpe: const Value(null),
  rir: const Value(null),
  completedAt: const Value(null),
  notes: const Value(null),
  createdAt: updatedAt,
  updatedAt: updatedAt,
);

SessionDropStagesCompanion _dropStage(
  String setId, {
  required int stageNumber,
  required int updatedAt,
}) => SessionDropStagesCompanion.insert(
  id: Value(newUuidV4()),
  sessionSetId: setId,
  stageNumber: stageNumber,
  completed: false,
  reachedMuscularFailure: const Value(false),
  reps: const Value(null),
  weightKg: const Value(null),
  durationMs: const Value(null),
  distanceM: const Value(null),
  rpe: const Value(null),
  rir: const Value(null),
  completedAt: const Value(null),
  createdAt: updatedAt,
  updatedAt: updatedAt,
);

RestPeriodsCompanion _rest(
  String exerciseId, {
  required String id,
  required int startedAt,
  int? updatedAt,
}) => RestPeriodsCompanion.insert(
  id: Value(id),
  sessionExerciseId: exerciseId,
  startedAt: startedAt,
  endedAt: const Value(null),
  plannedMs: const Value(60),
  elapsedMs: const Value(0),
  source: 'manual',
  createdAt: startedAt,
  updatedAt: updatedAt ?? startedAt,
);
