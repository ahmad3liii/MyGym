import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/uuid.dart';

part 'workout_dao.g.dart';

@DriftAccessor(
  tables: [
    AppProfiles,
    TrainingPrograms,
    WorkoutTemplates,
    ProgramWeeks,
    ProgramDays,
    TrainingSchedules,
    Exercises,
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
  ],
)
class WorkoutDao extends DatabaseAccessor<AppDatabase> with _$WorkoutDaoMixin {
  WorkoutDao(super.db);

  Future<String> startSession({
    String? id,
    required String profileId,
    String? templateId,
    String? scheduleId,
    String? programDayId,
    String? name,
    String? notes,
    required int startedAt,
  }) => transaction(() async {
    final sessionId = id ?? newUuidV4();
    requireCanonicalUuidV4(sessionId, 'id');
    final profile = await _requireProfile(profileId);
    final links = await _resolveSessionLinks(
      profileId: profile.id,
      scheduleId: scheduleId,
      programDayId: programDayId,
      explicitTemplateId: templateId,
    );
    await into(workoutSessions).insert(
      WorkoutSessionsCompanion.insert(
        id: Value(sessionId),
        profileId: profileId,
        templateId: Value(links.templateId),
        scheduleId: Value(scheduleId),
        programDayId: Value(links.programDayId),
        name: Value(name),
        status: 'active',
        startedAt: startedAt,
        pausedDurationMs: const Value(0),
        notes: Value(notes),
        createdAt: startedAt,
        updatedAt: startedAt,
      ),
    );
    if (links.templateId != null) {
      await _copyTemplateSnapshot(links.templateId!, sessionId, startedAt);
    }
    await _validateAllGroupCardinalities(sessionId);
    return sessionId;
  });

  Future<WorkoutSession?> getSession(String id) => (select(
    workoutSessions,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<WorkoutSession>> getSessionsForProfile(String profileId) =>
      (select(workoutSessions)
            ..where(
              (row) => row.profileId.equals(profileId) & row.deletedAt.isNull(),
            )
            ..orderBy([(row) => OrderingTerm.desc(row.startedAt)]))
          .get();

  Future<int> updateSessionDetails(
    String id, {
    required int updatedAt,
    Value<String?> name = const Value.absent(),
    Value<String?> notes = const Value.absent(),
  }) => transaction(() async {
    final session = await _requireWritableSession(id);
    _requireTimestampNotBefore(updatedAt, session.updatedAt);
    return (update(workoutSessions)..where((row) => row.id.equals(id))).write(
      WorkoutSessionsCompanion(
        name: name,
        notes: notes,
        updatedAt: Value(updatedAt),
      ),
    );
  });

  Future<int> pauseSession(String id, {required int pausedAt}) => transaction(
    () async {
      final session = await _requireActiveSession(id);
      if (session.status != 'active') {
        throw StateError('Only an active session can be paused.');
      }
      _requireTimestampNotBefore(pausedAt, session.updatedAt);
      await _closeOpenRestPeriodsForSession(id, pausedAt);
      return (update(workoutSessions)..where((row) => row.id.equals(id))).write(
        WorkoutSessionsCompanion(
          status: const Value('paused'),
          updatedAt: Value(pausedAt),
        ),
      );
    },
  );

  Future<int> resumeSession(String id, {required int resumedAt}) => transaction(
    () async {
      final session = await _requireActiveSession(id);
      if (session.status != 'paused') {
        throw StateError('Only a paused session can be resumed.');
      }
      _requireTimestampNotBefore(resumedAt, session.updatedAt);
      return (update(workoutSessions)..where((row) => row.id.equals(id))).write(
        WorkoutSessionsCompanion(
          status: const Value('active'),
          pausedDurationMs: Value(
            session.pausedDurationMs + resumedAt - session.updatedAt,
          ),
          updatedAt: Value(resumedAt),
        ),
      );
    },
  );

  Future<int> completeSession(String id, {required int finishedAt}) =>
      _finishSession(id, 'completed', finishedAt);

  Future<int> abandonSession(String id, {required int finishedAt}) =>
      _finishSession(id, 'abandoned', finishedAt);

  Future<int> _finishSession(String id, String status, int finishedAt) =>
      transaction(() async {
        final session = await _requireActiveSession(id);
        if (session.status != 'active' && session.status != 'paused') {
          throw StateError('Only an active or paused session can be ended.');
        }
        _requireTimestampNotBefore(finishedAt, session.updatedAt);
        final pausedDuration = session.status == 'paused'
            ? session.pausedDurationMs + finishedAt - session.updatedAt
            : session.pausedDurationMs;
        await _closeOpenRestPeriodsForSession(id, finishedAt);
        await _validateAllGroupCardinalities(id);
        return (update(
          workoutSessions,
        )..where((row) => row.id.equals(id))).write(
          WorkoutSessionsCompanion(
            status: Value(status),
            finishedAt: Value(finishedAt),
            pausedDurationMs: Value(pausedDuration),
            updatedAt: Value(finishedAt),
          ),
        );
      });

  Future<int> softDeleteSession(
    String id,
    int deletedAt,
  ) => transaction(() async {
    final session = await _requireActiveSession(id);
    if (session.status == 'paused') {
      throw StateError('A paused session must be resumed or abandoned first.');
    }
    _requireTimestampNotBefore(deletedAt, session.updatedAt);
    await _closeOpenRestPeriodsForSession(id, deletedAt);
    return (update(workoutSessions)..where((row) => row.id.equals(id))).write(
      WorkoutSessionsCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(deletedAt),
      ),
    );
  });

  Future<int> restoreSession(String id, int updatedAt) => transaction(() async {
    requireCanonicalUuidV4(id, 'id');
    final session = await (select(
      workoutSessions,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (session == null || session.deletedAt == null) return 0;
    _requireTimestampNotBefore(updatedAt, session.updatedAt);
    await _requireProfile(session.profileId);
    final changed =
        await (update(
          workoutSessions,
        )..where((row) => row.id.equals(id))).write(
          WorkoutSessionsCompanion(
            deletedAt: const Value(null),
            updatedAt: Value(updatedAt),
          ),
        );
    await _validateAllGroupCardinalities(id);
    return changed;
  });

  Future<int> addSessionExercise(SessionExercisesCompanion exercise) =>
      transaction(() async {
        _validateOptionalId(exercise.id);
        final sessionId = exercise.sessionId.value;
        await _requireWritableSession(sessionId);
        final groupId = _nullableValue(exercise.groupId);
        await _validateSessionExerciseValues(
          sessionId: sessionId,
          exerciseId: exercise.exerciseId.value,
          groupId: groupId,
        );
        final inserted = await into(sessionExercises).insert(exercise);
        if (groupId != null) await _validateGroupCardinality(groupId);
        await _touchSession(sessionId, exercise.updatedAt.value);
        return inserted;
      });

  Future<SessionExercise?> getSessionExercise(String id) => (select(
    sessionExercises,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<SessionExercise>> getSessionExercises(String sessionId) async {
    await _requireActiveSession(sessionId);
    return (select(sessionExercises)
          ..where(
            (row) => row.sessionId.equals(sessionId) & row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
        .get();
  }

  Future<bool> updateSessionExercise(SessionExercise exercise) =>
      transaction(() async {
        requireCanonicalUuidV4(exercise.id, 'id');
        final previous = await _requireActiveSessionExercise(exercise.id);
        if (previous.sessionId != exercise.sessionId) {
          throw StateError('A session exercise cannot change its session.');
        }
        await _requireWritableSession(exercise.sessionId);
        await _validateSessionExerciseValues(
          sessionId: exercise.sessionId,
          exerciseId: exercise.exerciseId,
          groupId: exercise.groupId,
        );
        _requireTimestampNotBefore(exercise.updatedAt, previous.updatedAt);
        final changed = await update(sessionExercises).replace(exercise);
        await _validateGroupCardinalities({
          if (previous.groupId != null) previous.groupId!,
          if (exercise.groupId != null) exercise.groupId!,
        });
        await _touchSession(exercise.sessionId, exercise.updatedAt);
        return changed;
      });

  Future<int> softDeleteSessionExercise(String id, int deletedAt) =>
      transaction(() async {
        final exercise = await _requireActiveSessionExercise(id);
        await _requireWritableSession(exercise.sessionId);
        _requireTimestampNotBefore(deletedAt, exercise.updatedAt);
        await _closeOpenRestPeriodsForExercise(id, deletedAt);
        if (exercise.groupId != null) {
          await _dissolveGroup(exercise.groupId!, deletedAt);
        }
        final changed =
            await (update(
              sessionExercises,
            )..where((row) => row.id.equals(id))).write(
              SessionExercisesCompanion(
                groupId: const Value(null),
                deletedAt: Value(deletedAt),
                updatedAt: Value(deletedAt),
              ),
            );
        await _touchSession(exercise.sessionId, deletedAt);
        return changed;
      });

  Future<int> restoreSessionExercise(String id, int updatedAt) =>
      transaction(() async {
        requireCanonicalUuidV4(id, 'id');
        final exercise = await (select(
          sessionExercises,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (exercise == null || exercise.deletedAt == null) return 0;
        await _requireWritableSession(exercise.sessionId);
        await _validateSessionExerciseValues(
          sessionId: exercise.sessionId,
          exerciseId: exercise.exerciseId,
          groupId: exercise.groupId,
        );
        _requireTimestampNotBefore(updatedAt, exercise.updatedAt);
        final changed =
            await (update(
              sessionExercises,
            )..where((row) => row.id.equals(id))).write(
              SessionExercisesCompanion(
                deletedAt: const Value(null),
                updatedAt: Value(updatedAt),
              ),
            );
        if (exercise.groupId != null) {
          await _validateGroupCardinality(exercise.groupId!);
        }
        await _touchSession(exercise.sessionId, updatedAt);
        return changed;
      });

  Future<int> createSessionExerciseGroup(
    SessionExerciseGroupsCompanion group, {
    required List<String> memberExerciseIds,
  }) => transaction(() async {
    _validateOptionalId(group.id);
    _requireDistinctIds(memberExerciseIds, 'memberExerciseIds');
    final sessionId = group.sessionId.value;
    await _requireWritableSession(sessionId);
    _validateGroupType(group.groupType.value);
    _requireExpectedGroupCount(group.groupType.value, memberExerciseIds.length);
    final groupId = group.id.present ? group.id.value : newUuidV4();
    final members = <SessionExercise>[];
    for (final id in memberExerciseIds) {
      final exercise = await _requireActiveSessionExercise(id);
      if (exercise.sessionId != sessionId || exercise.groupId != null) {
        throw StateError(
          'Group members must be ungrouped exercises in this session.',
        );
      }
      members.add(exercise);
    }
    await into(
      sessionExerciseGroups,
    ).insert(group.copyWith(id: Value(groupId)));
    for (final exercise in members) {
      await (update(
        sessionExercises,
      )..where((row) => row.id.equals(exercise.id))).write(
        SessionExercisesCompanion(
          groupId: Value(groupId),
          updatedAt: group.updatedAt,
        ),
      );
    }
    await _validateGroupCardinality(groupId);
    await _touchSession(sessionId, group.updatedAt.value);
    return 1;
  });

  Future<SessionExerciseGroup?> getSessionExerciseGroup(String id) => (select(
    sessionExerciseGroups,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<SessionExerciseGroup>> getSessionExerciseGroups(
    String sessionId,
  ) async {
    await _requireActiveSession(sessionId);
    return (select(sessionExerciseGroups)
          ..where(
            (row) => row.sessionId.equals(sessionId) & row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
        .get();
  }

  Future<bool> updateSessionExerciseGroup({
    required String id,
    required String groupType,
    required int sortOrder,
    required int updatedAt,
  }) => transaction(() async {
    requireCanonicalUuidV4(id, 'id');
    _validateGroupType(groupType);
    final group = await _requireActiveGroup(id);
    await _requireWritableSession(group.sessionId);
    _requireTimestampNotBefore(updatedAt, group.updatedAt);
    final changed =
        await (update(
          sessionExerciseGroups,
        )..where((row) => row.id.equals(id))).write(
          SessionExerciseGroupsCompanion(
            groupType: Value(groupType),
            sortOrder: Value(sortOrder),
            updatedAt: Value(updatedAt),
          ),
        );
    await _validateGroupCardinality(id);
    await _touchSession(group.sessionId, updatedAt);
    return changed == 1;
  });

  Future<void> replaceSessionExerciseGroupMembers({
    required String groupId,
    required List<String> memberExerciseIds,
    required int updatedAt,
  }) => transaction(() async {
    _requireDistinctIds(memberExerciseIds, 'memberExerciseIds');
    final group = await _requireActiveGroup(groupId);
    await _requireWritableSession(group.sessionId);
    _requireTimestampNotBefore(updatedAt, group.updatedAt);
    _requireExpectedGroupCount(group.groupType, memberExerciseIds.length);
    final affected = <String>{groupId};
    final members = <SessionExercise>[];
    for (final id in memberExerciseIds) {
      final exercise = await _requireActiveSessionExercise(id);
      if (exercise.sessionId != group.sessionId) {
        throw StateError('Group members must belong to the same session.');
      }
      if (exercise.groupId != null && exercise.groupId != groupId) {
        final previousGroup = await _requireActiveGroup(exercise.groupId!);
        affected.add(previousGroup.id);
      }
      members.add(exercise);
    }
    final current =
        await (select(sessionExercises)..where(
              (row) => row.groupId.equals(groupId) & row.deletedAt.isNull(),
            ))
            .get();
    final targetIds = memberExerciseIds.toSet();
    for (final exercise in current) {
      if (!targetIds.contains(exercise.id)) {
        await (update(
          sessionExercises,
        )..where((row) => row.id.equals(exercise.id))).write(
          SessionExercisesCompanion(
            groupId: const Value(null),
            updatedAt: Value(updatedAt),
          ),
        );
      }
    }
    for (final exercise in members) {
      if (exercise.groupId != groupId) {
        await (update(
          sessionExercises,
        )..where((row) => row.id.equals(exercise.id))).write(
          SessionExercisesCompanion(
            groupId: Value(groupId),
            updatedAt: Value(updatedAt),
          ),
        );
      }
    }
    await _validateGroupCardinalities(affected);
    await _touchSession(group.sessionId, updatedAt);
  });

  Future<int> softDeleteSessionExerciseGroup(String id, int deletedAt) =>
      transaction(() async {
        final group = await _requireActiveGroup(id);
        await _requireWritableSession(group.sessionId);
        _requireTimestampNotBefore(deletedAt, group.updatedAt);
        await _dissolveGroup(id, deletedAt);
        await _touchSession(group.sessionId, deletedAt);
        return 1;
      });

  Future<int> restoreSessionExerciseGroup(
    String id, {
    required List<String> memberExerciseIds,
    required int updatedAt,
  }) => transaction(() async {
    requireCanonicalUuidV4(id, 'id');
    _requireDistinctIds(memberExerciseIds, 'memberExerciseIds');
    final group = await (select(
      sessionExerciseGroups,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (group == null || group.deletedAt == null) return 0;
    await _requireWritableSession(group.sessionId);
    _requireTimestampNotBefore(updatedAt, group.updatedAt);
    _requireExpectedGroupCount(group.groupType, memberExerciseIds.length);
    final members = <SessionExercise>[];
    for (final exerciseId in memberExerciseIds) {
      final exercise = await _requireActiveSessionExercise(exerciseId);
      if (exercise.sessionId != group.sessionId || exercise.groupId != null) {
        throw StateError(
          'Restored group members must be ungrouped exercises in this session.',
        );
      }
      members.add(exercise);
    }
    await (update(
      sessionExerciseGroups,
    )..where((row) => row.id.equals(id))).write(
      SessionExerciseGroupsCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(updatedAt),
      ),
    );
    for (final exercise in members) {
      await (update(
        sessionExercises,
      )..where((row) => row.id.equals(exercise.id))).write(
        SessionExercisesCompanion(
          groupId: Value(id),
          updatedAt: Value(updatedAt),
        ),
      );
    }
    await _validateGroupCardinality(id);
    await _touchSession(group.sessionId, updatedAt);
    return 1;
  });

  Future<int> addSessionSet(SessionSetsCompanion set) => transaction(() async {
    _validateOptionalId(set.id);
    _validateSetCompletion(
      set.completed.value,
      _nullableValue(set.completedAt),
    );
    final exercise = await _requireActiveSessionExercise(
      set.sessionExerciseId.value,
    );
    await _requireWritableSession(exercise.sessionId);
    final inserted = await into(sessionSets).insert(set);
    await _touchSession(exercise.sessionId, set.updatedAt.value);
    return inserted;
  });

  Future<SessionSet?> getSessionSet(String id) => (select(
    sessionSets,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<SessionSet>> getSessionSets(String sessionExerciseId) async {
    await _requireActiveSessionExercise(sessionExerciseId);
    return (select(sessionSets)
          ..where(
            (row) =>
                row.sessionExerciseId.equals(sessionExerciseId) &
                row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.setNumber)]))
        .get();
  }

  Future<bool> updateSessionSet(SessionSet set) => transaction(() async {
    requireCanonicalUuidV4(set.id, 'id');
    _validateSetCompletion(set.completed, set.completedAt);
    final previous = await _requireActiveSessionSet(set.id);
    if (previous.sessionExerciseId != set.sessionExerciseId) {
      throw StateError('A session set cannot change its exercise owner.');
    }
    final exercise = await _requireActiveSessionExercise(set.sessionExerciseId);
    await _requireWritableSession(exercise.sessionId);
    _requireTimestampNotBefore(set.updatedAt, previous.updatedAt);
    if (set.setType != 'drop') await _requireNoActiveDropStages(set.id);
    final changed = await update(sessionSets).replace(set);
    await _touchSession(exercise.sessionId, set.updatedAt);
    return changed;
  });

  Future<int> softDeleteSessionSet(
    String id,
    int deletedAt,
  ) => transaction(() async {
    final set = await _requireActiveSessionSet(id);
    final exercise = await _requireActiveSessionExercise(set.sessionExerciseId);
    await _requireWritableSession(exercise.sessionId);
    _requireTimestampNotBefore(deletedAt, set.updatedAt);
    final changed =
        await (update(sessionSets)..where((row) => row.id.equals(id))).write(
          SessionSetsCompanion(
            deletedAt: Value(deletedAt),
            updatedAt: Value(deletedAt),
          ),
        );
    await _touchSession(exercise.sessionId, deletedAt);
    return changed;
  });

  Future<int> restoreSessionSet(
    String id,
    int updatedAt,
  ) => transaction(() async {
    requireCanonicalUuidV4(id, 'id');
    final set = await (select(
      sessionSets,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (set == null || set.deletedAt == null) return 0;
    final exercise = await _requireActiveSessionExercise(set.sessionExerciseId);
    await _requireWritableSession(exercise.sessionId);
    _requireTimestampNotBefore(updatedAt, set.updatedAt);
    if (set.setType != 'drop') await _requireNoActiveDropStages(id);
    final changed =
        await (update(sessionSets)..where((row) => row.id.equals(id))).write(
          SessionSetsCompanion(
            deletedAt: const Value(null),
            updatedAt: Value(updatedAt),
          ),
        );
    await _touchSession(exercise.sessionId, updatedAt);
    return changed;
  });

  Future<int> addSessionDropStage(
    SessionDropStagesCompanion stage,
  ) => transaction(() async {
    _validateOptionalId(stage.id);
    _validateSetCompletion(
      stage.completed.value,
      _nullableValue(stage.completedAt),
    );
    final set = await _requireActiveDropSessionSet(stage.sessionSetId.value);
    final exercise = await _requireActiveSessionExercise(set.sessionExerciseId);
    await _requireWritableSession(exercise.sessionId);
    final inserted = await into(sessionDropStages).insert(stage);
    await _touchSession(exercise.sessionId, stage.updatedAt.value);
    return inserted;
  });

  Future<SessionDropStage?> getSessionDropStage(String id) => (select(
    sessionDropStages,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<SessionDropStage>> getSessionDropStages(
    String sessionSetId,
  ) async {
    await _requireActiveDropSessionSet(sessionSetId);
    return (select(sessionDropStages)
          ..where(
            (row) =>
                row.sessionSetId.equals(sessionSetId) & row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.stageNumber)]))
        .get();
  }

  Future<bool> updateSessionDropStage(SessionDropStage stage) =>
      transaction(() async {
        requireCanonicalUuidV4(stage.id, 'id');
        _validateSetCompletion(stage.completed, stage.completedAt);
        final previous = await _requireActiveDropStage(stage.id);
        if (previous.sessionSetId != stage.sessionSetId) {
          throw StateError('A drop stage cannot change its set owner.');
        }
        final set = await _requireActiveDropSessionSet(stage.sessionSetId);
        final exercise = await _requireActiveSessionExercise(
          set.sessionExerciseId,
        );
        await _requireWritableSession(exercise.sessionId);
        _requireTimestampNotBefore(stage.updatedAt, previous.updatedAt);
        final changed = await update(sessionDropStages).replace(stage);
        await _touchSession(exercise.sessionId, stage.updatedAt);
        return changed;
      });

  Future<int> softDeleteSessionDropStage(String id, int deletedAt) =>
      transaction(() async {
        final stage = await _requireActiveDropStage(id);
        final set = await _requireActiveDropSessionSet(stage.sessionSetId);
        final exercise = await _requireActiveSessionExercise(
          set.sessionExerciseId,
        );
        await _requireWritableSession(exercise.sessionId);
        _requireTimestampNotBefore(deletedAt, stage.updatedAt);
        final changed =
            await (update(
              sessionDropStages,
            )..where((row) => row.id.equals(id))).write(
              SessionDropStagesCompanion(
                deletedAt: Value(deletedAt),
                updatedAt: Value(deletedAt),
              ),
            );
        await _touchSession(exercise.sessionId, deletedAt);
        return changed;
      });

  Future<int> restoreSessionDropStage(String id, int updatedAt) =>
      transaction(() async {
        requireCanonicalUuidV4(id, 'id');
        final stage = await (select(
          sessionDropStages,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (stage == null || stage.deletedAt == null) return 0;
        final set = await _requireActiveDropSessionSet(stage.sessionSetId);
        final exercise = await _requireActiveSessionExercise(
          set.sessionExerciseId,
        );
        await _requireWritableSession(exercise.sessionId);
        _requireTimestampNotBefore(updatedAt, stage.updatedAt);
        final changed =
            await (update(
              sessionDropStages,
            )..where((row) => row.id.equals(id))).write(
              SessionDropStagesCompanion(
                deletedAt: const Value(null),
                updatedAt: Value(updatedAt),
              ),
            );
        await _touchSession(exercise.sessionId, updatedAt);
        return changed;
      });

  Future<int> startRestPeriod(RestPeriodsCompanion period) =>
      transaction(() async {
        _validateOptionalId(period.id);
        final exercise = await _requireActiveSessionExercise(
          period.sessionExerciseId.value,
        );
        await _requireWritableSession(exercise.sessionId);
        if (_nullableValue(period.endedAt) != null) {
          throw StateError('A new rest period must not already be ended.');
        }
        if (period.elapsedMs.value != 0) {
          throw StateError('An open rest period must have zero elapsed time.');
        }
        await _validateRestPeriodSequence(
          exercise.id,
          startedAt: period.startedAt.value,
          endedAt: null,
        );
        final inserted = await into(restPeriods).insert(period);
        await _touchSession(exercise.sessionId, period.updatedAt.value);
        return inserted;
      });

  Future<int> endRestPeriod(String id, {required int endedAt}) => transaction(
    () async {
      final period = await _requireActiveRestPeriod(id);
      final exercise = await _requireActiveSessionExercise(
        period.sessionExerciseId,
      );
      await _requireWritableSession(exercise.sessionId);
      if (period.endedAt != null) {
        throw StateError('This rest period is already ended.');
      }
      _requireTimestampNotBefore(endedAt, period.startedAt);
      _requireTimestampNotBefore(endedAt, period.updatedAt);
      await _validateRestPeriodSequence(
        exercise.id,
        excludingId: period.id,
        startedAt: period.startedAt,
        endedAt: endedAt,
      );
      final changed =
          await (update(restPeriods)..where((row) => row.id.equals(id))).write(
            RestPeriodsCompanion(
              endedAt: Value(endedAt),
              elapsedMs: Value(endedAt - period.startedAt),
              updatedAt: Value(endedAt),
            ),
          );
      await _touchSession(exercise.sessionId, endedAt);
      return changed;
    },
  );

  Future<RestPeriod?> getRestPeriod(String id) => (select(
    restPeriods,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<RestPeriod>> getRestPeriods(String sessionExerciseId) async {
    await _requireActiveSessionExercise(sessionExerciseId);
    return (select(restPeriods)
          ..where(
            (row) =>
                row.sessionExerciseId.equals(sessionExerciseId) &
                row.deletedAt.isNull(),
          )
          ..orderBy([
            (row) => OrderingTerm.asc(row.startedAt),
            (row) => OrderingTerm.asc(row.createdAt),
          ]))
        .get();
  }

  Future<int> softDeleteRestPeriod(String id, int deletedAt) => transaction(
    () async {
      final period = await _requireActiveRestPeriod(id);
      final exercise = await _requireActiveSessionExercise(
        period.sessionExerciseId,
      );
      await _requireWritableSession(exercise.sessionId);
      _requireTimestampNotBefore(deletedAt, period.updatedAt);
      final changed =
          await (update(restPeriods)..where((row) => row.id.equals(id))).write(
            RestPeriodsCompanion(
              deletedAt: Value(deletedAt),
              updatedAt: Value(deletedAt),
            ),
          );
      await _touchSession(exercise.sessionId, deletedAt);
      return changed;
    },
  );

  Future<int> restoreRestPeriod(String id, int updatedAt) => transaction(
    () async {
      requireCanonicalUuidV4(id, 'id');
      final period = await (select(
        restPeriods,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (period == null || period.deletedAt == null) return 0;
      final exercise = await _requireActiveSessionExercise(
        period.sessionExerciseId,
      );
      await _requireWritableSession(exercise.sessionId);
      _requireTimestampNotBefore(updatedAt, period.updatedAt);
      await _validateRestPeriodSequence(
        exercise.id,
        excludingId: id,
        startedAt: period.startedAt,
        endedAt: period.endedAt,
      );
      final changed =
          await (update(restPeriods)..where((row) => row.id.equals(id))).write(
            RestPeriodsCompanion(
              deletedAt: const Value(null),
              updatedAt: Value(updatedAt),
            ),
          );
      await _touchSession(exercise.sessionId, updatedAt);
      return changed;
    },
  );

  Future<_ResolvedSessionLinks> _resolveSessionLinks({
    required String profileId,
    required String? scheduleId,
    required String? programDayId,
    required String? explicitTemplateId,
  }) async {
    TrainingSchedule? schedule;
    if (scheduleId != null) {
      schedule =
          await (select(trainingSchedules)..where(
                (row) => row.id.equals(scheduleId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (schedule == null) {
        throw StateError('Schedule $scheduleId does not exist or is deleted.');
      }
      if (schedule.profileId != profileId) {
        throw StateError('Session profile must match its schedule owner.');
      }
      final program = await _requireActiveProgram(schedule.programId);
      if (program.profileId != profileId) {
        throw StateError(
          'Schedule program must belong to the session profile.',
        );
      }
      if (schedule.weekId != null) {
        final week = await _requireActiveWeek(schedule.weekId!);
        if (week.programId != schedule.programId) {
          throw StateError('Schedule week must belong to its program.');
        }
      }
    }

    final resolvedDayId = programDayId ?? schedule?.programDayId;
    if (schedule?.programDayId != null &&
        programDayId != null &&
        schedule!.programDayId != programDayId) {
      throw StateError(
        'The selected program day conflicts with the schedule day.',
      );
    }

    ProgramDay? day;
    TrainingProgram? dayProgram;
    if (resolvedDayId != null) {
      day =
          await (select(programDays)..where(
                (row) => row.id.equals(resolvedDayId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (day == null) {
        throw StateError(
          'Program day $resolvedDayId does not exist or is deleted.',
        );
      }
      final week = await _requireActiveWeek(day.weekId);
      dayProgram = await _requireActiveProgram(week.programId);
      if (dayProgram.profileId != profileId) {
        throw StateError('Program day must belong to the session profile.');
      }
      if (schedule != null &&
          (schedule.weekId == null ||
              day.weekId != schedule.weekId ||
              week.programId != schedule.programId)) {
        throw StateError(
          'Session program day must match the schedule week and program.',
        );
      }
    }

    final linkedProgramId = dayProgram?.id ?? schedule?.programId;
    final effectiveTemplateId = explicitTemplateId ?? day?.templateId;
    if (effectiveTemplateId != null) {
      final template = await _requireActiveTemplate(effectiveTemplateId);
      if (template.profileId != profileId) {
        throw StateError('Session and template must have the same owner.');
      }
      if (template.programId != null &&
          linkedProgramId != null &&
          template.programId != linkedProgramId) {
        throw StateError(
          'Program-bound template must belong to the session program.',
        );
      }
    }
    return _ResolvedSessionLinks(
      programDayId: resolvedDayId,
      templateId: effectiveTemplateId,
    );
  }

  Future<void> _copyTemplateSnapshot(
    String templateId,
    String sessionId,
    int timestamp,
  ) async {
    final sourceGroups =
        await (select(templateGroups)
              ..where(
                (row) =>
                    row.templateId.equals(templateId) & row.deletedAt.isNull(),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final groupIds = <String, String>{};
    for (final source in sourceGroups) {
      final id = newUuidV4();
      groupIds[source.id] = id;
      await into(sessionExerciseGroups).insert(
        SessionExerciseGroupsCompanion.insert(
          id: Value(id),
          sessionId: sessionId,
          groupType: source.groupType,
          sortOrder: source.sortOrder,
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    }

    final sourceExercises =
        await (select(templateExercises)
              ..where(
                (row) =>
                    row.templateId.equals(templateId) & row.deletedAt.isNull(),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final exerciseIds = <String, String>{};
    for (final source in sourceExercises) {
      final exerciseExists =
          await (select(exercises)..where(
                (row) =>
                    row.id.equals(source.exerciseId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (exerciseExists == null) {
        throw StateError(
          'Template exercise ${source.id} references an inactive exercise.',
        );
      }
      final groupId = source.groupId == null ? null : groupIds[source.groupId];
      if (source.groupId != null && groupId == null) {
        throw StateError(
          'Template exercise ${source.id} references an inactive group.',
        );
      }
      final id = newUuidV4();
      exerciseIds[source.id] = id;
      await into(sessionExercises).insert(
        SessionExercisesCompanion.insert(
          id: Value(id),
          sessionId: sessionId,
          groupId: Value(groupId),
          exerciseId: source.exerciseId,
          sortOrder: source.sortOrder,
          restMs: Value(source.targetRestMs),
          notes: Value(source.notes),
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    }

    final sourceSets = exerciseIds.isEmpty
        ? <TemplateSet>[]
        : await (select(templateSets)..where(
                (row) =>
                    row.templateExerciseId.isIn(exerciseIds.keys) &
                    row.deletedAt.isNull(),
              ))
              .get();
    sourceSets.sort((a, b) {
      final ownerComparison = exerciseIds.keys
          .toList()
          .indexOf(a.templateExerciseId)
          .compareTo(exerciseIds.keys.toList().indexOf(b.templateExerciseId));
      return ownerComparison != 0
          ? ownerComparison
          : a.setNumber.compareTo(b.setNumber);
    });
    final sourceSetIds = <String, String>{};
    for (final source in sourceSets) {
      final id = newUuidV4();
      sourceSetIds[source.id] = id;
      await into(sessionSets).insert(
        SessionSetsCompanion.insert(
          id: Value(id),
          sessionExerciseId: exerciseIds[source.templateExerciseId]!,
          setNumber: source.setNumber,
          setType: source.setType,
          completed: false,
          reps: Value(source.targetReps),
          weightKg: Value(source.targetWeightKg),
          durationMs: Value(source.targetDurationMs),
          distanceM: Value(source.targetDistanceM),
          rpe: Value(source.targetRpe),
          rir: Value(source.targetRir),
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    }

    final sourceDropStages = sourceSetIds.isEmpty
        ? <DropStage>[]
        : await (select(dropStages)..where(
                (row) =>
                    row.templateSetId.isIn(sourceSetIds.keys) &
                    row.deletedAt.isNull(),
              ))
              .get();
    for (final source in sourceDropStages) {
      final sourceSet = sourceSets.firstWhere(
        (set) => set.id == source.templateSetId,
      );
      if (sourceSet.setType != 'drop') {
        throw StateError('Only drop sets may contain active drop stages.');
      }
      await into(sessionDropStages).insert(
        SessionDropStagesCompanion.insert(
          id: Value(newUuidV4()),
          sessionSetId: sourceSetIds[source.templateSetId]!,
          stageNumber: source.stageNumber,
          completed: false,
          reps: Value(source.targetReps),
          weightKg: Value(source.targetWeightKg),
          durationMs: Value(source.targetDurationMs),
          distanceM: Value(source.targetDistanceM),
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    }
  }

  Future<AppProfile> _requireProfile(String id) async {
    final profile = await (select(
      appProfiles,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (profile == null) throw StateError('Profile $id does not exist.');
    return profile;
  }

  Future<TrainingProgram> _requireActiveProgram(String id) async {
    final program =
        await (select(trainingPrograms)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (program == null) {
      throw StateError('Program $id does not exist or is deleted.');
    }
    return program;
  }

  Future<ProgramWeek> _requireActiveWeek(String id) async {
    final week =
        await (select(programWeeks)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (week == null) throw StateError('Program week $id does not exist.');
    return week;
  }

  Future<WorkoutTemplate> _requireActiveTemplate(String id) async {
    final template =
        await (select(workoutTemplates)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (template == null) {
      throw StateError('Template $id does not exist or is deleted.');
    }
    await _requireProfile(template.profileId);
    if (template.programId != null) {
      final program = await _requireActiveProgram(template.programId!);
      if (program.profileId != template.profileId) {
        throw StateError('Template and program must have the same owner.');
      }
    }
    return template;
  }

  Future<WorkoutSession> _requireActiveSession(String id) async {
    final session =
        await (select(workoutSessions)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (session == null) {
      throw StateError('Workout session $id does not exist or is deleted.');
    }
    return session;
  }

  Future<WorkoutSession> _requireWritableSession(String id) async {
    final session = await _requireActiveSession(id);
    if (session.status != 'active') {
      throw StateError('Workout changes require an active session.');
    }
    return session;
  }

  Future<SessionExercise> _requireActiveSessionExercise(String id) async {
    final exercise =
        await (select(sessionExercises)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (exercise == null) {
      throw StateError('Session exercise $id does not exist or is deleted.');
    }
    await _requireActiveSession(exercise.sessionId);
    await _validateSessionExerciseValues(
      sessionId: exercise.sessionId,
      exerciseId: exercise.exerciseId,
      groupId: exercise.groupId,
    );
    return exercise;
  }

  Future<SessionSet> _requireActiveSessionSet(String id) async {
    final set =
        await (select(sessionSets)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (set == null) throw StateError('Session set $id does not exist.');
    await _requireActiveSessionExercise(set.sessionExerciseId);
    return set;
  }

  Future<SessionSet> _requireActiveDropSessionSet(String id) async {
    final set = await _requireActiveSessionSet(id);
    if (set.setType != 'drop') {
      throw StateError('Drop stages require a parent set_type of drop.');
    }
    return set;
  }

  Future<SessionDropStage> _requireActiveDropStage(String id) async {
    final stage =
        await (select(sessionDropStages)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (stage == null) {
      throw StateError('Session drop stage $id does not exist.');
    }
    await _requireActiveDropSessionSet(stage.sessionSetId);
    return stage;
  }

  Future<RestPeriod> _requireActiveRestPeriod(String id) async {
    final period =
        await (select(restPeriods)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (period == null) throw StateError('Rest period $id does not exist.');
    await _requireActiveSessionExercise(period.sessionExerciseId);
    return period;
  }

  Future<SessionExerciseGroup> _requireActiveGroup(String id) async {
    final group =
        await (select(sessionExerciseGroups)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (group == null) {
      throw StateError('Session exercise group $id is deleted.');
    }
    await _requireActiveSession(group.sessionId);
    return group;
  }

  Future<void> _validateSessionExerciseValues({
    required String sessionId,
    required String exerciseId,
    required String? groupId,
  }) async {
    final session = await _requireActiveSession(sessionId);
    final exercise =
        await (select(exercises)..where(
              (row) => row.id.equals(exerciseId) & row.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (exercise == null) {
      throw StateError('Exercise $exerciseId does not exist or is deleted.');
    }
    if (groupId != null) {
      final group = await _requireActiveGroup(groupId);
      if (group.sessionId != session.id) {
        throw StateError('Session exercise group must belong to its session.');
      }
    }
  }

  Future<void> _validateGroupCardinalities(Iterable<String> ids) async {
    for (final id in ids.toSet()) {
      await _validateGroupCardinality(id);
    }
  }

  Future<void> _validateAllGroupCardinalities(String sessionId) async {
    final groups =
        await (select(sessionExerciseGroups)..where(
              (row) => row.sessionId.equals(sessionId) & row.deletedAt.isNull(),
            ))
            .get();
    await _validateGroupCardinalities(groups.map((group) => group.id));
  }

  Future<void> _validateGroupCardinality(String id) async {
    final group = await _requireActiveGroup(id);
    final members = await (select(
      sessionExercises,
    )..where((row) => row.groupId.equals(id) & row.deletedAt.isNull())).get();
    _requireExpectedGroupCount(group.groupType, members.length);
    for (final member in members) {
      if (member.sessionId != group.sessionId) {
        throw StateError('Session group member belongs to another session.');
      }
    }
  }

  Future<void> _dissolveGroup(String id, int updatedAt) async {
    final group = await _requireActiveGroup(id);
    await (update(
      sessionExercises,
    )..where((row) => row.groupId.equals(id) & row.deletedAt.isNull())).write(
      SessionExercisesCompanion(
        groupId: const Value(null),
        updatedAt: Value(updatedAt),
      ),
    );
    await (update(
      sessionExerciseGroups,
    )..where((row) => row.id.equals(id))).write(
      SessionExerciseGroupsCompanion(
        deletedAt: Value(updatedAt),
        updatedAt: Value(updatedAt),
      ),
    );
    await _touchSession(group.sessionId, updatedAt);
  }

  Future<void> _touchSession(String sessionId, int updatedAt) async {
    final session = await _requireActiveSession(sessionId);
    _requireTimestampNotBefore(updatedAt, session.updatedAt);
    await (update(workoutSessions)..where((row) => row.id.equals(sessionId)))
        .write(WorkoutSessionsCompanion(updatedAt: Value(updatedAt)));
  }

  Future<void> _requireNoActiveDropStages(String setId) async {
    final stages =
        await (select(sessionDropStages)..where(
              (row) => row.sessionSetId.equals(setId) & row.deletedAt.isNull(),
            ))
            .get();
    if (stages.isNotEmpty) {
      throw StateError(
        'A set with active drop stages must keep set_type=drop.',
      );
    }
  }

  Future<void> _closeOpenRestPeriodsForSession(
    String sessionId,
    int endedAt,
  ) async {
    final exercises = await (select(
      sessionExercises,
    )..where((row) => row.sessionId.equals(sessionId))).get();
    if (exercises.isEmpty) return;
    final periods =
        await (select(restPeriods)..where(
              (row) =>
                  row.sessionExerciseId.isIn(
                    exercises.map((exercise) => exercise.id),
                  ) &
                  row.endedAt.isNull() &
                  row.deletedAt.isNull(),
            ))
            .get();
    await _closeOpenRestPeriods(periods, endedAt);
  }

  Future<void> _closeOpenRestPeriodsForExercise(
    String sessionExerciseId,
    int endedAt,
  ) async {
    final periods =
        await (select(restPeriods)..where(
              (row) =>
                  row.sessionExerciseId.equals(sessionExerciseId) &
                  row.endedAt.isNull() &
                  row.deletedAt.isNull(),
            ))
            .get();
    await _closeOpenRestPeriods(periods, endedAt);
  }

  Future<void> _closeOpenRestPeriods(
    List<RestPeriod> periods,
    int endedAt,
  ) async {
    for (final period in periods) {
      _requireTimestampNotBefore(endedAt, period.startedAt);
      _requireTimestampNotBefore(endedAt, period.updatedAt);
    }
    for (final period in periods) {
      await (update(
        restPeriods,
      )..where((row) => row.id.equals(period.id))).write(
        RestPeriodsCompanion(
          endedAt: Value(endedAt),
          elapsedMs: Value(endedAt - period.startedAt),
          updatedAt: Value(endedAt),
        ),
      );
    }
  }

  Future<void> _validateRestPeriodSequence(
    String sessionExerciseId, {
    String? excludingId,
    required int startedAt,
    required int? endedAt,
  }) async {
    final periods =
        await (select(restPeriods)..where(
              (row) =>
                  row.sessionExerciseId.equals(sessionExerciseId) &
                  row.deletedAt.isNull() &
                  (excludingId == null
                      ? const Constant(true)
                      : row.id.equals(excludingId).not()),
            ))
            .get();
    final sequence =
        <(int, int?, String)>[
          for (final period in periods)
            (period.startedAt, period.endedAt, period.id),
          (startedAt, endedAt, excludingId ?? ''),
        ]..sort((a, b) {
          final byTime = a.$1.compareTo(b.$1);
          return byTime != 0 ? byTime : a.$3.compareTo(b.$3);
        });
    for (var index = 0; index < sequence.length; index++) {
      final current = sequence[index];
      if (current.$2 == null && index != sequence.length - 1) {
        throw StateError('An open rest period must be the most recent period.');
      }
      if (index > 0) {
        final previous = sequence[index - 1];
        if (previous.$2 == null || current.$1 < previous.$2!) {
          throw StateError('Rest periods must not overlap.');
        }
      }
    }
  }
}

class _ResolvedSessionLinks {
  const _ResolvedSessionLinks({
    required this.programDayId,
    required this.templateId,
  });

  final String? programDayId;
  final String? templateId;
}

T? _nullableValue<T>(Value<T?> value) => value.present ? value.value : null;

void _validateOptionalId(Value<String> id) {
  if (id.present) requireCanonicalUuidV4(id.value, 'id');
}

void _requireTimestampNotBefore(int value, int minimum) {
  if (value < minimum) {
    throw ArgumentError.value(value, 'timestamp', 'Must not precede $minimum.');
  }
}

void _validateSetCompletion(bool completed, int? completedAt) {
  if (completed != (completedAt != null)) {
    throw ArgumentError(
      'completed_at must be set exactly when the set or stage is completed.',
    );
  }
}

void _validateGroupType(String value) {
  if (!const {'single', 'superset', 'triset', 'giant_set'}.contains(value)) {
    throw ArgumentError.value(value, 'groupType', 'Unsupported group type.');
  }
}

void _requireExpectedGroupCount(String groupType, int count) {
  final valid = switch (groupType) {
    'single' => count == 1,
    'superset' => count == 2,
    'triset' => count == 3,
    'giant_set' => count >= 4,
    _ => false,
  };
  if (!valid) {
    throw StateError(
      'Group type $groupType has invalid active membership count $count.',
    );
  }
}

void _requireDistinctIds(List<String> ids, String name) {
  if (ids.toSet().length != ids.length) {
    throw ArgumentError.value(ids, name, 'IDs must be unique.');
  }
}
