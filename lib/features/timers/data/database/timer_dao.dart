import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/uuid.dart';

part 'timer_dao.g.dart';

@DriftAccessor(tables: [AppProfiles, WorkoutSessions, TimerPresets, TimerRuns])
class TimerDao extends DatabaseAccessor<AppDatabase> with _$TimerDaoMixin {
  TimerDao(super.db);

  Future<int> createTimerPreset(TimerPresetsCompanion preset) =>
      transaction(() async {
        _validateOptionalId(preset.id);
        await _requireProfile(preset.profileId.value);
        return into(timerPresets).insert(preset);
      });

  Future<TimerPreset?> getTimerPreset(String id) => (select(
    timerPresets,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<TimerPreset>> getTimerPresetsForProfile(String profileId) =>
      (select(timerPresets)
            ..where(
              (row) => row.profileId.equals(profileId) & row.deletedAt.isNull(),
            )
            ..orderBy([
              (row) => OrderingTerm.asc(row.name),
              (row) => OrderingTerm.asc(row.createdAt),
            ]))
          .get();

  Future<bool> updateTimerPreset(TimerPreset preset) => transaction(() async {
    requireCanonicalUuidV4(preset.id, 'id');
    final previous = await (select(
      timerPresets,
    )..where((row) => row.id.equals(preset.id))).getSingleOrNull();
    if (previous == null) return false;
    _requireTimestampNotBefore(preset.updatedAt, previous.updatedAt);
    await _requireProfile(preset.profileId);
    return update(timerPresets).replace(preset);
  });

  Future<int> softDeleteTimerPreset(String id, int deletedAt) =>
      transaction(() async {
        final preset = await _requireActivePreset(id);
        _requireTimestampNotBefore(deletedAt, preset.updatedAt);
        return (update(timerPresets)..where((row) => row.id.equals(id))).write(
          TimerPresetsCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreTimerPreset(String id, int updatedAt) =>
      transaction(() async {
        requireCanonicalUuidV4(id, 'id');
        final preset = await (select(
          timerPresets,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (preset == null || preset.deletedAt == null) return 0;
        _requireTimestampNotBefore(updatedAt, preset.updatedAt);
        await _requireProfile(preset.profileId);
        return (update(timerPresets)..where((row) => row.id.equals(id))).write(
          TimerPresetsCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> createTimerRun(TimerRunsCompanion run) => transaction(() async {
    _validateOptionalId(run.id);
    await _validateRunLinks(
      profileId: run.profileId.value,
      presetId: _nullableValue(run.presetId),
      workoutSessionId: _nullableValue(run.workoutSessionId),
    );
    return into(timerRuns).insert(run);
  });

  Future<TimerRun?> getTimerRun(String id) =>
      (select(timerRuns)..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<TimerRun>> getTimerRunsForProfile(String profileId) =>
      (select(timerRuns)
            ..where(
              (row) => row.profileId.equals(profileId) & row.deletedAt.isNull(),
            )
            ..orderBy([
              (row) => OrderingTerm.desc(row.startedAt),
              (row) => OrderingTerm.desc(row.createdAt),
            ]))
          .get();

  Future<bool> updateTimerRun(TimerRun run) => transaction(() async {
    requireCanonicalUuidV4(run.id, 'id');
    final previous = await (select(
      timerRuns,
    )..where((row) => row.id.equals(run.id))).getSingleOrNull();
    if (previous == null) return false;
    _requireTimestampNotBefore(run.updatedAt, previous.updatedAt);
    await _validateRunLinks(
      profileId: run.profileId,
      presetId: run.presetId,
      workoutSessionId: run.workoutSessionId,
    );
    return update(timerRuns).replace(run);
  });

  Future<int> softDeleteTimerRun(String id, int deletedAt) =>
      transaction(() async {
        final run = await _requireActiveRun(id);
        _requireTimestampNotBefore(deletedAt, run.updatedAt);
        return (update(timerRuns)..where((row) => row.id.equals(id))).write(
          TimerRunsCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreTimerRun(String id, int updatedAt) =>
      transaction(() async {
        requireCanonicalUuidV4(id, 'id');
        final run = await (select(
          timerRuns,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (run == null || run.deletedAt == null) return 0;
        _requireTimestampNotBefore(updatedAt, run.updatedAt);
        await _validateRunLinks(
          profileId: run.profileId,
          presetId: run.presetId,
          workoutSessionId: run.workoutSessionId,
        );
        return (update(timerRuns)..where((row) => row.id.equals(id))).write(
          TimerRunsCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<void> _validateRunLinks({
    required String profileId,
    required String? presetId,
    required String? workoutSessionId,
  }) async {
    await _requireProfile(profileId);
    if (presetId != null) {
      final preset = await (select(
        timerPresets,
      )..where((row) => row.id.equals(presetId))).getSingleOrNull();
      if (preset == null || preset.deletedAt != null) {
        throw StateError('Timer preset $presetId is unavailable.');
      }
      if (preset.profileId != profileId) {
        throw StateError('Timer run profile must match its preset owner.');
      }
    }
    if (workoutSessionId != null) {
      final session = await (select(
        workoutSessions,
      )..where((row) => row.id.equals(workoutSessionId))).getSingleOrNull();
      if (session == null || session.deletedAt != null) {
        throw StateError('Workout session $workoutSessionId is unavailable.');
      }
      if (session.profileId != profileId) {
        throw StateError(
          'Timer run profile must match its workout session owner.',
        );
      }
    }
  }

  Future<void> _requireProfile(String id) async {
    final profile = await (select(
      appProfiles,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (profile == null) throw StateError('Profile $id does not exist.');
  }

  Future<TimerPreset> _requireActivePreset(String id) async {
    requireCanonicalUuidV4(id, 'id');
    final preset =
        await (select(timerPresets)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (preset == null) {
      throw StateError('Timer preset $id does not exist or is deleted.');
    }
    return preset;
  }

  Future<TimerRun> _requireActiveRun(String id) async {
    requireCanonicalUuidV4(id, 'id');
    final run =
        await (select(timerRuns)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (run == null) {
      throw StateError('Timer run $id does not exist or is deleted.');
    }
    return run;
  }
}

T? _nullableValue<T>(Value<T?> value) => value.present ? value.value : null;

void _validateOptionalId(Value<String> id) {
  if (id.present) requireCanonicalUuidV4(id.value, 'id');
}

void _requireTimestampNotBefore(int timestamp, int previous) {
  if (timestamp < previous) {
    throw ArgumentError.value(
      timestamp,
      'timestamp',
      'Must not precede $previous.',
    );
  }
}
