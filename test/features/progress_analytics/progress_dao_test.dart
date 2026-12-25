import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:liftriq/core/database/app_database.dart';
import 'package:liftriq/core/database/uuid.dart';
import 'package:liftriq/features/progress_analytics/data/database/progress_dao.dart';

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
    'body measurement CRUD preserves nullable fields and orders history',
    () async {
      final blankId = newUuidV4();
      await database.progressDao.createBodyMeasurement(
        _measurement(
          id: blankId,
          profileId: profileId,
          measuredAt: 100,
          createdAt: 100,
        ),
      );
      var measurement = (await database.progressDao.getBodyMeasurement(
        blankId,
      ))!;
      expect(measurement.weightKg, isNull);
      expect(measurement.bodyFatPercent, isNull);
      expect(measurement.chestCm, isNull);
      expect(measurement.waistCm, isNull);
      expect(measurement.hipsCm, isNull);
      expect(measurement.armCm, isNull);
      expect(measurement.thighCm, isNull);
      expect(measurement.calfCm, isNull);
      expect(measurement.notes, isNull);

      expect(
        await database.progressDao.updateBodyMeasurement(
          measurement.copyWith(
            weightKg: const Value(70),
            bodyFatPercent: const Value(21),
            chestCm: const Value(90),
            waistCm: const Value(70),
            hipsCm: const Value(95),
            armCm: const Value(30),
            thighCm: const Value(55),
            calfCm: const Value(35),
            notes: const Value('Updated measurement'),
            updatedAt: 110,
          ),
        ),
        isTrue,
      );
      measurement = (await database.progressDao.getBodyMeasurement(blankId))!;
      expect(measurement.weightKg, 70);
      expect(measurement.bodyFatPercent, 21);
      expect(measurement.chestCm, 90);
      expect(measurement.waistCm, 70);
      expect(measurement.hipsCm, 95);
      expect(measurement.armCm, 30);
      expect(measurement.thighCm, 55);
      expect(measurement.calfCm, 35);
      expect(measurement.notes, 'Updated measurement');

      expect(
        await database.progressDao.updateBodyMeasurement(
          measurement.copyWith(
            weightKg: const Value(null),
            bodyFatPercent: const Value(null),
            chestCm: const Value(null),
            waistCm: const Value(null),
            hipsCm: const Value(null),
            armCm: const Value(null),
            thighCm: const Value(null),
            calfCm: const Value(null),
            notes: const Value(null),
            updatedAt: 111,
          ),
        ),
        isTrue,
      );
      final olderId = newUuidV4();
      final newerId = newUuidV4();
      await database.progressDao.createBodyMeasurement(
        _measurement(
          id: olderId,
          profileId: profileId,
          measuredAt: 200,
          createdAt: 200,
        ),
      );
      await database.progressDao.createBodyMeasurement(
        _measurement(
          id: newerId,
          profileId: profileId,
          measuredAt: 300,
          createdAt: 300,
        ),
      );
      expect(
        (await database.progressDao.getBodyMeasurementsForProfile(
          profileId,
        )).map((row) => row.id),
        [newerId, olderId, blankId],
      );
    },
  );

  test(
    'body measurements enforce profile FK and support tombstone restore',
    () async {
      final id = newUuidV4();
      await expectLater(
        database.progressDao.createBodyMeasurement(
          _measurement(
            id: id,
            profileId: newUuidV4(),
            measuredAt: 10,
            createdAt: 10,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database
            .into(database.bodyMeasurements)
            .insert(
              _measurement(
                profileId: newUuidV4(),
                measuredAt: 10,
                createdAt: 10,
              ),
            ),
        throwsA(anything),
      );

      await database.progressDao.createBodyMeasurement(
        _measurement(
          id: id,
          profileId: profileId,
          measuredAt: 10,
          createdAt: 10,
        ),
      );
      expect(await database.progressDao.softDeleteBodyMeasurement(id, 20), 1);
      expect(
        await database.progressDao.getBodyMeasurementsForProfile(profileId),
        isEmpty,
      );
      expect(await database.progressDao.getBodyMeasurement(id), isNotNull);
      expect(await database.progressDao.restoreBodyMeasurement(id, 30), 1);
      expect(
        (await database.progressDao.getBodyMeasurementsForProfile(
          profileId,
        )).single.id,
        id,
      );
      expect(
        (await database.progressDao.getBodyMeasurement(id))!.deletedAt,
        isNull,
      );
    },
  );

  test(
    'CRUD supports all approved record types and estimated labeling',
    () async {
      final source = await _createCompletedSourceSet(
        database,
        profileId,
        exerciseId,
      );
      final estimate = await database.progressDao
          .recordEstimatedOneRepMaxFromSet(
            source.setId,
            createdAt: 40,
            updatedAt: 40,
          );
      expect(estimate.recordType, 'estimated_1rm');
      expect(estimate.value, 80);
      expect(estimate.unit, 'kg');
      expect(estimate.achievedAt, 30);
      expect(PersonalRecordType.estimatedOneRepMax.isEstimate, isTrue);
      expect(PersonalRecordType.maxWeight.isEstimate, isFalse);
      expect(
        PersonalRecordType.estimatedOneRepMax.databaseValue,
        isNot(PersonalRecordType.maxWeight.databaseValue),
      );

      final sourceLessRecords = <String, PersonalRecordType>{
        'max-weight': PersonalRecordType.maxWeight,
        'max-reps': PersonalRecordType.maxReps,
        'max-volume': PersonalRecordType.maxVolume,
        'best-duration': PersonalRecordType.bestDuration,
        'best-distance': PersonalRecordType.bestDistance,
      };
      final ids = <String>[];
      var timestamp = 50;
      for (final entry in sourceLessRecords.entries) {
        final id = newUuidV4();
        ids.add(id);
        await database.progressDao.createPersonalRecord(
          _record(
            id: id,
            profileId: profileId,
            exerciseId: exerciseId,
            type: entry.value,
            value: timestamp.toDouble(),
            unit: entry.value == PersonalRecordType.bestDuration
                ? 'ms'
                : entry.value == PersonalRecordType.bestDistance
                ? 'm'
                : 'kg',
            achievedAt: timestamp,
            createdAt: timestamp,
          ),
        );
        timestamp++;
      }

      final records = await database.progressDao.getPersonalRecords(
        profileId: profileId,
        exerciseId: exerciseId,
      );
      expect(records, hasLength(6));
      final maxWeight = records.singleWhere(
        (record) => record.recordType == 'max_weight',
      );
      expect(
        await database.progressDao.updatePersonalRecord(
          maxWeight.copyWith(value: 99, updatedAt: 60),
        ),
        isTrue,
      );
      expect(
        (await database.progressDao.getPersonalRecord(maxWeight.id))!.value,
        99,
      );
      await database.progressDao.softDeletePersonalRecord(maxWeight.id, 61);
      expect(
        (await database.progressDao.getPersonalRecords(
          profileId: profileId,
          exerciseId: exerciseId,
        )).where((record) => record.id == maxWeight.id),
        isEmpty,
      );
      await database.progressDao.restorePersonalRecord(maxWeight.id, 62);
      expect(
        await database.progressDao.getPersonalRecord(maxWeight.id),
        isNotNull,
      );
      expect(
        (await database.progressDao.getPersonalRecord(maxWeight.id))!.id,
        maxWeight.id,
      );
    },
  );

  test(
    'source links validate session, exercise and profile ownership',
    () async {
      final source = await _createCompletedSourceSet(
        database,
        profileId,
        exerciseId,
      );
      final otherSource = await _createCompletedSourceSet(
        database,
        profileId,
        await _createExercise(database),
      );

      await expectLater(
        database.progressDao.createPersonalRecord(
          _record(
            profileId: profileId,
            exerciseId: exerciseId,
            type: PersonalRecordType.maxWeight,
            value: 80,
            unit: 'kg',
            achievedAt: 30,
            sessionId: otherSource.sessionId,
            sessionSetId: source.setId,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.progressDao.createPersonalRecord(
          _record(
            profileId: profileId,
            exerciseId: otherSource.exerciseId,
            type: PersonalRecordType.maxWeight,
            value: 80,
            unit: 'kg',
            achievedAt: 30,
            sessionId: source.sessionId,
            sessionSetId: source.setId,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.progressDao.createPersonalRecord(
          _record(
            profileId: newUuidV4(),
            exerciseId: exerciseId,
            type: PersonalRecordType.maxWeight,
            value: 80,
            unit: 'kg',
            achievedAt: 30,
            sessionId: source.sessionId,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.progressDao.createPersonalRecord(
          _record(
            profileId: newUuidV4(),
            exerciseId: exerciseId,
            type: PersonalRecordType.maxWeight,
            value: 80,
            unit: 'kg',
            achievedAt: 30,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.progressDao.createPersonalRecord(
          _record(
            profileId: profileId,
            exerciseId: exerciseId,
            type: PersonalRecordType.maxWeight,
            value: 80,
            unit: 'kg',
            achievedAt: 30,
            sessionSetId: source.setId,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database
            .into(database.personalRecords)
            .insert(
              _record(
                profileId: profileId,
                exerciseId: exerciseId,
                type: PersonalRecordType.maxWeight,
                value: 80,
                unit: 'kg',
                achievedAt: 30,
                sessionSetId: source.setId,
              ),
            ),
        throwsA(anything),
      );
      expect(
        await database.progressDao.getPersonalRecords(
          profileId: profileId,
          exerciseId: exerciseId,
        ),
        isEmpty,
      );
    },
  );

  test(
    'source uniqueness is partial and source-less UUIDs remain distinct',
    () async {
      final source = await _createCompletedSourceSet(
        database,
        profileId,
        exerciseId,
      );
      final sourceRecordId = newUuidV4();
      await database.progressDao.createPersonalRecord(
        _record(
          id: sourceRecordId,
          profileId: profileId,
          exerciseId: exerciseId,
          type: PersonalRecordType.maxWeight,
          value: 60,
          unit: 'kg',
          achievedAt: 30,
          sessionId: source.sessionId,
          sessionSetId: source.setId,
        ),
      );
      await expectLater(
        database.progressDao.createPersonalRecord(
          _record(
            profileId: profileId,
            exerciseId: exerciseId,
            type: PersonalRecordType.maxWeight,
            value: 60,
            unit: 'kg',
            achievedAt: 30,
            sessionId: source.sessionId,
            sessionSetId: source.setId,
          ),
        ),
        throwsA(anything),
      );
      await database.progressDao.softDeletePersonalRecord(sourceRecordId, 41);
      final replacementId = newUuidV4();
      await database.progressDao.createPersonalRecord(
        _record(
          id: replacementId,
          profileId: profileId,
          exerciseId: exerciseId,
          type: PersonalRecordType.maxWeight,
          value: 60,
          unit: 'kg',
          achievedAt: 30,
          sessionId: source.sessionId,
          sessionSetId: source.setId,
          createdAt: 42,
        ),
      );
      await expectLater(
        database.progressDao.restorePersonalRecord(sourceRecordId, 43),
        throwsA(anything),
      );
      expect(
        (await database.progressDao.getPersonalRecord(replacementId))!.id,
        replacementId,
      );

      final firstId = newUuidV4();
      final secondId = newUuidV4();
      final duplicateValues = _record(
        id: firstId,
        profileId: profileId,
        exerciseId: exerciseId,
        type: PersonalRecordType.maxReps,
        value: 15,
        unit: 'reps',
        achievedAt: 50,
        createdAt: 50,
      );
      await database.progressDao.createPersonalRecord(duplicateValues);
      await database.progressDao.createPersonalRecord(
        duplicateValues.copyWith(id: Value(secondId)),
      );
      expect(
        (await database.progressDao.getPersonalRecords(
          profileId: profileId,
          exerciseId: exerciseId,
          recordType: PersonalRecordType.maxReps,
        )).map((record) => record.id).toSet(),
        {firstId, secondId},
      );
      await database.progressDao.softDeletePersonalRecord(firstId, 51);
      await database.progressDao.restorePersonalRecord(firstId, 52);
      expect(
        (await database.progressDao.getPersonalRecord(firstId))!.id,
        firstId,
      );
    },
  );

  test('soft-deleting a source set preserves the achieved PR value', () async {
    final source = await _createCompletedSourceSet(
      database,
      profileId,
      exerciseId,
    );
    final recordId = newUuidV4();
    await database.progressDao.createPersonalRecord(
      _record(
        id: recordId,
        profileId: profileId,
        exerciseId: exerciseId,
        type: PersonalRecordType.maxWeight,
        value: 60,
        unit: 'kg',
        achievedAt: 30,
        sessionId: source.sessionId,
        sessionSetId: source.setId,
      ),
    );
    await database.workoutDao.softDeleteSessionSet(source.setId, 41);
    final record = (await database.progressDao.getPersonalRecord(recordId))!;
    expect(record.value, 60);
    expect(record.sessionSetId, source.setId);
    expect(record.deletedAt, isNull);
    expect(
      (await database.progressDao.getPersonalRecords(
        profileId: profileId,
        exerciseId: exerciseId,
      )).single.id,
      recordId,
    );
  });

  test('Epley estimation requires completed weight-reps source data', () async {
    final incomplete = await _createCompletedSourceSet(
      database,
      profileId,
      exerciseId,
      completed: false,
    );
    await expectLater(
      database.progressDao.calculateEstimatedOneRepMaxFromSet(incomplete.setId),
      throwsA(isA<StateError>()),
    );
    final timedExerciseId = await _createExercise(
      database,
      defaultMeasureType: 'duration',
    );
    final timedSource = await _createCompletedSourceSet(
      database,
      profileId,
      timedExerciseId,
    );
    await expectLater(
      database.progressDao.calculateEstimatedOneRepMaxFromSet(
        timedSource.setId,
      ),
      throwsA(isA<StateError>()),
    );
  });
}

PersonalRecordsCompanion _record({
  String? id,
  required String profileId,
  required String exerciseId,
  required PersonalRecordType type,
  required double value,
  required String unit,
  required int achievedAt,
  String? sessionId,
  String? sessionSetId,
  int? createdAt,
}) => PersonalRecordsCompanion.insert(
  id: Value(id ?? newUuidV4()),
  profileId: profileId,
  exerciseId: exerciseId,
  recordType: type.databaseValue,
  value: value,
  unit: unit,
  achievedAt: achievedAt,
  sessionId: Value(sessionId),
  sessionSetId: Value(sessionSetId),
  createdAt: createdAt ?? achievedAt,
  updatedAt: createdAt ?? achievedAt,
  deletedAt: const Value(null),
);

BodyMeasurementsCompanion _measurement({
  String? id,
  required String profileId,
  required int measuredAt,
  required int createdAt,
  double? weightKg,
  double? bodyFatPercent,
  double? chestCm,
  double? waistCm,
  double? hipsCm,
  double? armCm,
  double? thighCm,
  double? calfCm,
  String? notes,
}) => BodyMeasurementsCompanion.insert(
  id: Value(id ?? newUuidV4()),
  profileId: profileId,
  measuredAt: measuredAt,
  weightKg: Value(weightKg),
  bodyFatPercent: Value(bodyFatPercent),
  chestCm: Value(chestCm),
  waistCm: Value(waistCm),
  hipsCm: Value(hipsCm),
  armCm: Value(armCm),
  thighCm: Value(thighCm),
  calfCm: Value(calfCm),
  notes: Value(notes),
  createdAt: createdAt,
  updatedAt: createdAt,
  deletedAt: const Value(null),
);

Future<String> _createExercise(
  AppDatabase database, {
  String defaultMeasureType = 'weight_reps',
}) async {
  final id = newUuidV4();
  await database.exerciseLibraryDao.insertExercise(
    ExercisesCompanion.insert(
      id: Value(id),
      name: 'Exercise $id',
      nameNormalized: id,
      exerciseType: 'strength',
      defaultMeasureType: defaultMeasureType,
      isCustom: false,
      source: 'test',
      createdAt: 1,
      updatedAt: 1,
    ),
  );
  return id;
}

Future<_SourceFixture> _createCompletedSourceSet(
  AppDatabase database,
  String profileId,
  String exerciseId, {
  bool completed = true,
}) async {
  final sessionId = await database.workoutDao.startSession(
    profileId: profileId,
    startedAt: 10,
  );
  final sessionExerciseId = newUuidV4();
  await database.workoutDao.addSessionExercise(
    SessionExercisesCompanion.insert(
      id: Value(sessionExerciseId),
      sessionId: sessionId,
      groupId: const Value(null),
      exerciseId: exerciseId,
      sortOrder: 0,
      restMs: const Value(null),
      notes: const Value(null),
      createdAt: 20,
      updatedAt: 20,
    ),
  );
  final setId = newUuidV4();
  await database.workoutDao.addSessionSet(
    SessionSetsCompanion.insert(
      id: Value(setId),
      sessionExerciseId: sessionExerciseId,
      setNumber: 1,
      setType: 'working',
      completed: completed,
      reachedMuscularFailure: const Value(false),
      reps: const Value(10),
      weightKg: const Value(60),
      durationMs: const Value(null),
      distanceM: const Value(null),
      rpe: const Value(null),
      rir: const Value(null),
      completedAt: Value(completed ? 30 : null),
      notes: const Value(null),
      createdAt: 25,
      updatedAt: 30,
    ),
  );
  return _SourceFixture(
    sessionId: sessionId,
    sessionExerciseId: sessionExerciseId,
    setId: setId,
    exerciseId: exerciseId,
  );
}

class _SourceFixture {
  const _SourceFixture({
    required this.sessionId,
    required this.sessionExerciseId,
    required this.setId,
    required this.exerciseId,
  });

  final String sessionId;
  final String sessionExerciseId;
  final String setId;
  final String exerciseId;
}
