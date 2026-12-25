import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/uuid.dart';

part 'progress_dao.g.dart';

@DriftAccessor(
  tables: [
    AppProfiles,
    Exercises,
    WorkoutSessions,
    SessionExercises,
    SessionSets,
    PersonalRecords,
    BodyMeasurements,
  ],
)
class ProgressDao extends DatabaseAccessor<AppDatabase>
    with _$ProgressDaoMixin {
  ProgressDao(super.db);

  Future<int> createBodyMeasurement(BodyMeasurementsCompanion measurement) =>
      transaction(() async {
        _validateOptionalId(measurement.id);
        await _requireProfile(measurement.profileId.value);
        return into(bodyMeasurements).insert(measurement);
      });

  Future<BodyMeasurement?> getBodyMeasurement(String id) => (select(
    bodyMeasurements,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<BodyMeasurement>> getBodyMeasurementsForProfile(
    String profileId,
  ) =>
      (select(bodyMeasurements)
            ..where(
              (row) => row.profileId.equals(profileId) & row.deletedAt.isNull(),
            )
            ..orderBy([
              (row) => OrderingTerm.desc(row.measuredAt),
              (row) => OrderingTerm.desc(row.createdAt),
            ]))
          .get();

  Future<bool> updateBodyMeasurement(BodyMeasurement measurement) =>
      transaction(() async {
        requireCanonicalUuidV4(measurement.id, 'id');
        final previous = await (select(
          bodyMeasurements,
        )..where((row) => row.id.equals(measurement.id))).getSingleOrNull();
        if (previous == null) return false;
        if (measurement.updatedAt < previous.updatedAt) {
          throw ArgumentError.value(
            measurement.updatedAt,
            'updatedAt',
            'Must not precede ${previous.updatedAt}.',
          );
        }
        await _requireProfile(measurement.profileId);
        final changed =
            await (update(
              bodyMeasurements,
            )..where((row) => row.id.equals(measurement.id))).write(
              BodyMeasurementsCompanion(
                profileId: Value(measurement.profileId),
                measuredAt: Value(measurement.measuredAt),
                weightKg: Value(measurement.weightKg),
                bodyFatPercent: Value(measurement.bodyFatPercent),
                chestCm: Value(measurement.chestCm),
                waistCm: Value(measurement.waistCm),
                hipsCm: Value(measurement.hipsCm),
                armCm: Value(measurement.armCm),
                thighCm: Value(measurement.thighCm),
                calfCm: Value(measurement.calfCm),
                notes: Value(measurement.notes),
                createdAt: Value(measurement.createdAt),
                updatedAt: Value(measurement.updatedAt),
                deletedAt: Value(measurement.deletedAt),
              ),
            );
        return changed == 1;
      });

  Future<int> softDeleteBodyMeasurement(String id, int deletedAt) =>
      transaction(() async {
        requireCanonicalUuidV4(id, 'id');
        final measurement =
            await (select(bodyMeasurements)
                  ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
                .getSingleOrNull();
        if (measurement == null) return 0;
        if (deletedAt < measurement.updatedAt) {
          throw ArgumentError.value(
            deletedAt,
            'deletedAt',
            'Must not precede ${measurement.updatedAt}.',
          );
        }
        return (update(
          bodyMeasurements,
        )..where((row) => row.id.equals(id))).write(
          BodyMeasurementsCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreBodyMeasurement(
    String id,
    int updatedAt,
  ) => transaction(() async {
    requireCanonicalUuidV4(id, 'id');
    final measurement =
        await (select(bodyMeasurements)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNotNull()))
            .getSingleOrNull();
    if (measurement == null) return 0;
    if (updatedAt < measurement.updatedAt) {
      throw ArgumentError.value(
        updatedAt,
        'updatedAt',
        'Must not precede ${measurement.updatedAt}.',
      );
    }
    await _requireProfile(measurement.profileId);
    return (update(bodyMeasurements)..where((row) => row.id.equals(id))).write(
      BodyMeasurementsCompanion(
        updatedAt: Value(updatedAt),
        deletedAt: const Value(null),
      ),
    );
  });

  Future<int> createPersonalRecord(PersonalRecordsCompanion record) =>
      transaction(() async {
        _validateOptionalId(record.id);
        await _validatePersonalRecord(
          profileId: record.profileId.value,
          exerciseId: record.exerciseId.value,
          recordType: record.recordType.value,
          sessionId: _nullableValue(record.sessionId),
          sessionSetId: _nullableValue(record.sessionSetId),
        );
        return into(personalRecords).insert(record);
      });

  Future<PersonalRecord?> getPersonalRecord(String id) => (select(
    personalRecords,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<PersonalRecord>> getPersonalRecords({
    required String profileId,
    required String exerciseId,
    PersonalRecordType? recordType,
  }) =>
      (select(personalRecords)
            ..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.exerciseId.equals(exerciseId) &
                  row.deletedAt.isNull() &
                  (recordType == null
                      ? const Constant(true)
                      : row.recordType.equals(recordType.databaseValue)),
            )
            ..orderBy([(row) => OrderingTerm.desc(row.achievedAt)]))
          .get();

  Future<bool> updatePersonalRecord(PersonalRecord record) =>
      transaction(() async {
        requireCanonicalUuidV4(record.id, 'id');
        final previous = await (select(
          personalRecords,
        )..where((row) => row.id.equals(record.id))).getSingleOrNull();
        if (previous == null) return false;
        if (record.updatedAt < previous.updatedAt) {
          throw ArgumentError.value(
            record.updatedAt,
            'updatedAt',
            'Must not precede ${previous.updatedAt}.',
          );
        }
        await _validatePersonalRecord(
          profileId: record.profileId,
          exerciseId: record.exerciseId,
          recordType: record.recordType,
          sessionId: record.sessionId,
          sessionSetId: record.sessionSetId,
        );
        final changed =
            await (update(
              personalRecords,
            )..where((row) => row.id.equals(record.id))).write(
              PersonalRecordsCompanion(
                profileId: Value(record.profileId),
                exerciseId: Value(record.exerciseId),
                recordType: Value(record.recordType),
                value: Value(record.value),
                unit: Value(record.unit),
                achievedAt: Value(record.achievedAt),
                sessionId: Value(record.sessionId),
                sessionSetId: Value(record.sessionSetId),
                createdAt: Value(record.createdAt),
                updatedAt: Value(record.updatedAt),
                deletedAt: Value(record.deletedAt),
              ),
            );
        return changed == 1;
      });

  Future<int> softDeletePersonalRecord(String id, int deletedAt) => transaction(
    () async {
      requireCanonicalUuidV4(id, 'id');
      final record =
          await (select(personalRecords)
                ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (record == null) return 0;
      if (deletedAt < record.updatedAt) {
        throw ArgumentError.value(
          deletedAt,
          'deletedAt',
          'Must not precede ${record.updatedAt}.',
        );
      }
      return (update(personalRecords)..where((row) => row.id.equals(id))).write(
        PersonalRecordsCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );
    },
  );

  Future<int> restorePersonalRecord(String id, int updatedAt) => transaction(
    () async {
      requireCanonicalUuidV4(id, 'id');
      final record =
          await (select(personalRecords)
                ..where((row) => row.id.equals(id) & row.deletedAt.isNotNull()))
              .getSingleOrNull();
      if (record == null) return 0;
      if (updatedAt < record.updatedAt) {
        throw ArgumentError.value(
          updatedAt,
          'updatedAt',
          'Must not precede ${record.updatedAt}.',
        );
      }
      await _validatePersonalRecord(
        profileId: record.profileId,
        exerciseId: record.exerciseId,
        recordType: record.recordType,
        sessionId: record.sessionId,
        sessionSetId: record.sessionSetId,
      );
      return (update(personalRecords)..where((row) => row.id.equals(id))).write(
        PersonalRecordsCompanion(
          updatedAt: Value(updatedAt),
          deletedAt: const Value(null),
        ),
      );
    },
  );

  Future<double> calculateEstimatedOneRepMaxFromSet(String sessionSetId) =>
      transaction(() async {
        final source = await _requireValidResistanceSet(sessionSetId);
        return _calculateEpleyOneRepMax(
          weightKg: source.set.weightKg!,
          reps: source.set.reps!,
        );
      });

  Future<PersonalRecord> recordEstimatedOneRepMaxFromSet(
    String sessionSetId, {
    String? id,
    required int createdAt,
    required int updatedAt,
  }) => transaction(() async {
    final recordId = id ?? newUuidV4();
    requireCanonicalUuidV4(recordId, 'id');
    final source = await _requireValidResistanceSet(sessionSetId);
    final value = _calculateEpleyOneRepMax(
      weightKg: source.set.weightKg!,
      reps: source.set.reps!,
    );
    await _validatePersonalRecord(
      profileId: source.session.profileId,
      exerciseId: source.exercise.id,
      recordType: PersonalRecordType.estimatedOneRepMax.databaseValue,
      sessionId: source.session.id,
      sessionSetId: source.set.id,
    );
    await into(personalRecords).insert(
      PersonalRecordsCompanion.insert(
        id: Value(recordId),
        profileId: source.session.profileId,
        exerciseId: source.exercise.id,
        recordType: PersonalRecordType.estimatedOneRepMax.databaseValue,
        value: value,
        unit: 'kg',
        achievedAt: source.set.completedAt!,
        sessionId: Value(source.session.id),
        sessionSetId: Value(source.set.id),
        createdAt: createdAt,
        updatedAt: updatedAt,
      ),
    );
    return (await getPersonalRecord(recordId))!;
  });

  Future<void> _requireProfile(String id) async {
    final profile = await (select(
      appProfiles,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (profile == null) throw StateError('Profile $id does not exist.');
  }

  Future<void> _validatePersonalRecord({
    required String profileId,
    required String exerciseId,
    required String recordType,
    required String? sessionId,
    required String? sessionSetId,
  }) async {
    _validateRecordType(recordType);
    if (sessionSetId != null && sessionId == null) {
      throw StateError('A source set requires its workout session.');
    }

    final exercise = await (select(
      exercises,
    )..where((row) => row.id.equals(exerciseId))).getSingleOrNull();
    if (exercise == null) {
      throw StateError('Exercise $exerciseId does not exist.');
    }

    if (sessionId == null) {
      final canonical = await (select(
        appProfiles,
      )..where((row) => row.singletonKey.equals(1))).getSingleOrNull();
      if (canonical == null || canonical.id != profileId) {
        throw StateError(
          'A source-less record must belong to the local profile.',
        );
      }
    } else {
      final session = await (select(
        workoutSessions,
      )..where((row) => row.id.equals(sessionId))).getSingleOrNull();
      if (session == null) {
        throw StateError('Workout session $sessionId does not exist.');
      }
      if (session.profileId != profileId) {
        throw StateError(
          'Personal record profile must match its session owner.',
        );
      }
    }

    if (sessionSetId != null) {
      final set = await (select(
        sessionSets,
      )..where((row) => row.id.equals(sessionSetId))).getSingleOrNull();
      if (set == null) {
        throw StateError('Source session set $sessionSetId does not exist.');
      }
      final sessionExercise =
          await (select(sessionExercises)
                ..where((row) => row.id.equals(set.sessionExerciseId)))
              .getSingleOrNull();
      if (sessionExercise == null || sessionExercise.sessionId != sessionId) {
        throw StateError('Source set must belong to the supplied session.');
      }
      if (sessionExercise.exerciseId != exerciseId) {
        throw StateError('Record exercise must match the source set exercise.');
      }
    }
  }

  Future<_ResistanceSetSource> _requireValidResistanceSet(
    String sessionSetId,
  ) async {
    final set =
        await (select(sessionSets)..where(
              (row) => row.id.equals(sessionSetId) & row.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (set == null) {
      throw StateError(
        'Session set $sessionSetId does not exist or is deleted.',
      );
    }
    if (!set.completed ||
        set.completedAt == null ||
        set.reps == null ||
        set.reps! <= 0 ||
        set.weightKg == null ||
        set.weightKg! <= 0) {
      throw StateError('Epley estimation requires a completed weighted set.');
    }
    final sessionExercise = await (select(
      sessionExercises,
    )..where((row) => row.id.equals(set.sessionExerciseId))).getSingleOrNull();
    if (sessionExercise == null) {
      throw StateError('The session exercise for this set does not exist.');
    }
    final exercise =
        await (select(exercises)
              ..where((row) => row.id.equals(sessionExercise.exerciseId)))
            .getSingleOrNull();
    if (exercise == null || exercise.defaultMeasureType != 'weight_reps') {
      throw StateError('Epley estimation requires a resistance exercise.');
    }
    final session =
        await (select(workoutSessions)
              ..where((row) => row.id.equals(sessionExercise.sessionId)))
            .getSingleOrNull();
    if (session == null) {
      throw StateError('The workout session for this set does not exist.');
    }
    return _ResistanceSetSource(set: set, exercise: exercise, session: session);
  }
}

enum PersonalRecordType {
  maxWeight('max_weight'),
  estimatedOneRepMax('estimated_1rm'),
  maxReps('max_reps'),
  maxVolume('max_volume'),
  bestDuration('best_duration'),
  bestDistance('best_distance');

  const PersonalRecordType(this.databaseValue);

  final String databaseValue;

  bool get isEstimate => this == PersonalRecordType.estimatedOneRepMax;
}

double _calculateEpleyOneRepMax({required double weightKg, required int reps}) {
  if (!weightKg.isFinite || weightKg <= 0 || reps <= 0) {
    throw ArgumentError('Epley estimation requires positive weight and reps.');
  }
  return weightKg * (1 + reps / 30);
}

class _ResistanceSetSource {
  const _ResistanceSetSource({
    required this.set,
    required this.exercise,
    required this.session,
  });

  final SessionSet set;
  final Exercise exercise;
  final WorkoutSession session;
}

void _validateRecordType(String value) {
  if (!PersonalRecordType.values.any((type) => type.databaseValue == value)) {
    throw ArgumentError.value(value, 'recordType', 'Unsupported PR type.');
  }
}

T? _nullableValue<T>(Value<T?> value) => value.present ? value.value : null;

void _validateOptionalId(Value<String> id) {
  if (id.present) requireCanonicalUuidV4(id.value, 'id');
}
