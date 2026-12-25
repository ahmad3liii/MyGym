import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/uuid.dart';

part 'program_dao.g.dart';

@DriftAccessor(
  tables: [
    AppProfiles,
    TrainingPrograms,
    ProgramGoals,
    ProgramWeeks,
    WorkoutTemplates,
    ProgramDays,
    TrainingSchedules,
    TemplateGroups,
    TemplateExercises,
    TemplateSets,
    DropStages,
  ],
)
class ProgramDao extends DatabaseAccessor<AppDatabase> with _$ProgramDaoMixin {
  ProgramDao(super.db);

  Future<int> insertProgram(TrainingProgramsCompanion program) =>
      transaction(() async {
        _validateOptionalId(program.id);
        await _requireProfile(program.profileId.value);
        return into(trainingPrograms).insert(program);
      });

  Future<TrainingProgram?> getProgram(String id) => (select(
    trainingPrograms,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<TrainingProgram>> getProgramsForProfile(String profileId) =>
      (select(trainingPrograms)
            ..where(
              (row) => row.profileId.equals(profileId) & row.deletedAt.isNull(),
            )
            ..orderBy([(row) => OrderingTerm.asc(row.name)]))
          .get();

  Future<bool> updateProgram(TrainingProgram program) => transaction(() async {
    requireCanonicalUuidV4(program.id, 'id');
    await _requireProfile(program.profileId);
    return update(trainingPrograms).replace(program);
  });

  Future<int> softDeleteProgram(
    String id,
    int deletedAt,
  ) => transaction(() async {
    final weeks = await (select(
      programWeeks,
    )..where((row) => row.programId.equals(id) & row.deletedAt.isNull())).get();
    final weekIds = weeks.map((row) => row.id).toList();

    if (weekIds.isNotEmpty) {
      await (update(programDays)
            ..where((row) => row.weekId.isIn(weekIds) & row.deletedAt.isNull()))
          .write(
            ProgramDaysCompanion(
              updatedAt: Value(deletedAt),
              deletedAt: Value(deletedAt),
            ),
          );
    }
    await (update(
      programGoals,
    )..where((row) => row.programId.equals(id) & row.deletedAt.isNull())).write(
      ProgramGoalsCompanion(
        updatedAt: Value(deletedAt),
        deletedAt: Value(deletedAt),
      ),
    );
    await (update(
      programWeeks,
    )..where((row) => row.programId.equals(id) & row.deletedAt.isNull())).write(
      ProgramWeeksCompanion(
        updatedAt: Value(deletedAt),
        deletedAt: Value(deletedAt),
      ),
    );
    await (update(
      workoutTemplates,
    )..where((row) => row.programId.equals(id) & row.deletedAt.isNull())).write(
      WorkoutTemplatesCompanion(
        updatedAt: Value(deletedAt),
        deletedAt: Value(deletedAt),
      ),
    );
    await (update(
      trainingSchedules,
    )..where((row) => row.programId.equals(id) & row.deletedAt.isNull())).write(
      TrainingSchedulesCompanion(
        updatedAt: Value(deletedAt),
        deletedAt: Value(deletedAt),
      ),
    );
    return (update(trainingPrograms)..where((row) => row.id.equals(id))).write(
      TrainingProgramsCompanion(
        updatedAt: Value(deletedAt),
        deletedAt: Value(deletedAt),
      ),
    );
  });

  Future<int> restoreProgram(String id, int updatedAt) => transaction(() async {
    final program = await (select(
      trainingPrograms,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (program == null) return 0;
    await _requireProfile(program.profileId);
    return (update(trainingPrograms)..where((row) => row.id.equals(id))).write(
      TrainingProgramsCompanion(
        updatedAt: Value(updatedAt),
        deletedAt: const Value(null),
      ),
    );
  });

  Future<int> insertProgramGoal(ProgramGoalsCompanion goal) =>
      transaction(() async {
        _validateOptionalId(goal.id);
        await _requireActiveProgram(goal.programId.value);
        return into(programGoals).insert(goal);
      });

  Future<ProgramGoal?> getProgramGoal(String id) => (select(
    programGoals,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<ProgramGoal>> getGoalsForProgram(String programId) async {
    final query =
        select(programGoals).join([
          innerJoin(
            trainingPrograms,
            trainingPrograms.id.equalsExp(programGoals.programId),
          ),
        ])..where(
          programGoals.programId.equals(programId) &
              programGoals.deletedAt.isNull() &
              trainingPrograms.deletedAt.isNull(),
        );
    final rows = await query.get();
    return rows.map((row) => row.readTable(programGoals)).toList();
  }

  Future<bool> updateProgramGoal(ProgramGoal goal) => transaction(() async {
    requireCanonicalUuidV4(goal.id, 'id');
    await _requireActiveProgram(goal.programId);
    return update(programGoals).replace(goal);
  });

  Future<int> softDeleteProgramGoal(String id, int deletedAt) =>
      (update(programGoals)..where((row) => row.id.equals(id))).write(
        ProgramGoalsCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );

  Future<int> restoreProgramGoal(String id, int updatedAt) =>
      transaction(() async {
        final goal = await (select(
          programGoals,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (goal == null) return 0;
        await _requireActiveProgram(goal.programId);
        return (update(programGoals)..where((row) => row.id.equals(id))).write(
          ProgramGoalsCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> insertProgramWeek(ProgramWeeksCompanion week) =>
      transaction(() async {
        _validateOptionalId(week.id);
        await _requireActiveProgram(week.programId.value);
        return into(programWeeks).insert(week);
      });

  Future<ProgramWeek?> getProgramWeek(String id) => (select(
    programWeeks,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<ProgramWeek>> getWeeksForProgram(String programId) async {
    final query =
        select(programWeeks).join([
          innerJoin(
            trainingPrograms,
            trainingPrograms.id.equalsExp(programWeeks.programId),
          ),
        ])..where(
          programWeeks.programId.equals(programId) &
              programWeeks.deletedAt.isNull() &
              trainingPrograms.deletedAt.isNull(),
        );
    final rows = await query.get();
    return rows.map((row) => row.readTable(programWeeks)).toList();
  }

  Future<bool> updateProgramWeek(ProgramWeek week) => transaction(() async {
    requireCanonicalUuidV4(week.id, 'id');
    await _requireActiveProgram(week.programId);
    final previous = await (select(
      programWeeks,
    )..where((row) => row.id.equals(week.id))).getSingleOrNull();
    if (previous != null && previous.programId != week.programId) {
      final hasDays =
          await (select(programDays)
                ..where((row) => row.weekId.equals(week.id)))
              .get()
              .then((rows) => rows.isNotEmpty);
      final hasSchedules =
          await (select(trainingSchedules)
                ..where((row) => row.weekId.equals(week.id)))
              .get()
              .then((rows) => rows.isNotEmpty);
      if (hasDays || hasSchedules) {
        throw StateError('A referenced program week cannot change programs.');
      }
    }
    return update(programWeeks).replace(week);
  });

  Future<int> softDeleteProgramWeek(String id, int deletedAt) =>
      transaction(() async {
        await (update(programDays)
              ..where((row) => row.weekId.equals(id) & row.deletedAt.isNull()))
            .write(
              ProgramDaysCompanion(
                updatedAt: Value(deletedAt),
                deletedAt: Value(deletedAt),
              ),
            );
        await (update(trainingSchedules)
              ..where((row) => row.weekId.equals(id) & row.deletedAt.isNull()))
            .write(
              TrainingSchedulesCompanion(
                updatedAt: Value(deletedAt),
                deletedAt: Value(deletedAt),
              ),
            );
        return (update(programWeeks)..where((row) => row.id.equals(id))).write(
          ProgramWeeksCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreProgramWeek(String id, int updatedAt) =>
      transaction(() async {
        final week = await (select(
          programWeeks,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (week == null) return 0;
        await _requireActiveProgram(week.programId);
        return (update(programWeeks)..where((row) => row.id.equals(id))).write(
          ProgramWeeksCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> insertWorkoutTemplate(WorkoutTemplatesCompanion template) =>
      transaction(() async {
        _validateOptionalId(template.id);
        final programId = _optionalValue(template.programId);
        await _validateTemplateOwner(
          profileId: template.profileId.value,
          programId: programId,
        );
        return into(workoutTemplates).insert(template);
      });

  Future<WorkoutTemplate?> getWorkoutTemplate(String id) => (select(
    workoutTemplates,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<bool> updateWorkoutTemplate(WorkoutTemplate template) => transaction(
    () async {
      requireCanonicalUuidV4(template.id, 'id');
      await _validateTemplateOwner(
        profileId: template.profileId,
        programId: template.programId,
      );
      final assignedDays =
          await (select(programDays)..where(
                (row) =>
                    row.templateId.equals(template.id) & row.deletedAt.isNull(),
              ))
              .get();
      for (final day in assignedDays) {
        final week = await _requireActiveWeek(day.weekId);
        final program = await _requireActiveProgram(week.programId);
        _validateTemplateForProgram(template, program);
      }
      return update(workoutTemplates).replace(template);
    },
  );

  Future<int> softDeleteWorkoutTemplate(
    String id,
    int deletedAt,
  ) => transaction(() async {
    await (update(programDays)
          ..where((row) => row.templateId.equals(id) & row.deletedAt.isNull()))
        .write(
          ProgramDaysCompanion(
            templateId: const Value(null),
            updatedAt: Value(deletedAt),
          ),
        );
    return (update(workoutTemplates)..where((row) => row.id.equals(id))).write(
      WorkoutTemplatesCompanion(
        updatedAt: Value(deletedAt),
        deletedAt: Value(deletedAt),
      ),
    );
  });

  Future<int> restoreWorkoutTemplate(String id, int updatedAt) =>
      transaction(() async {
        final template = await (select(
          workoutTemplates,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (template == null) return 0;
        await _validateTemplateOwner(
          profileId: template.profileId,
          programId: template.programId,
        );
        return (update(
          workoutTemplates,
        )..where((row) => row.id.equals(id))).write(
          WorkoutTemplatesCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> insertProgramDay(ProgramDaysCompanion day) =>
      transaction(() async {
        _validateOptionalId(day.id);
        final week = await _requireActiveWeek(day.weekId.value);
        final program = await _requireActiveProgram(week.programId);
        await _validateTemplateIdForProgram(
          _optionalValue(day.templateId),
          program,
        );
        return into(programDays).insert(day);
      });

  Future<ProgramDay?> getProgramDay(String id) => (select(
    programDays,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<ProgramDay>> getDaysForWeek(String weekId) async {
    final query =
        select(programDays).join([
          innerJoin(
            programWeeks,
            programWeeks.id.equalsExp(programDays.weekId),
          ),
          innerJoin(
            trainingPrograms,
            trainingPrograms.id.equalsExp(programWeeks.programId),
          ),
        ])..where(
          programDays.weekId.equals(weekId) &
              programDays.deletedAt.isNull() &
              programWeeks.deletedAt.isNull() &
              trainingPrograms.deletedAt.isNull(),
        );
    final rows = await query.get();
    return rows.map((row) => row.readTable(programDays)).toList();
  }

  Future<bool> updateProgramDay(ProgramDay day) => transaction(() async {
    requireCanonicalUuidV4(day.id, 'id');
    final week = await _requireActiveWeek(day.weekId);
    final program = await _requireActiveProgram(week.programId);
    await _validateTemplateIdForProgram(day.templateId, program);
    final previous = await (select(
      programDays,
    )..where((row) => row.id.equals(day.id))).getSingleOrNull();
    if (previous != null && previous.weekId != day.weekId) {
      final referencedSchedules = await (select(
        trainingSchedules,
      )..where((row) => row.programDayId.equals(day.id))).get();
      if (referencedSchedules.isNotEmpty) {
        throw StateError(
          'A program day referenced by a schedule cannot change weeks.',
        );
      }
    }
    return update(programDays).replace(day);
  });

  Future<int> softDeleteProgramDay(String id, int deletedAt) =>
      transaction(() async {
        await (update(trainingSchedules)..where(
              (row) => row.programDayId.equals(id) & row.deletedAt.isNull(),
            ))
            .write(
              TrainingSchedulesCompanion(
                updatedAt: Value(deletedAt),
                deletedAt: Value(deletedAt),
              ),
            );
        return (update(programDays)..where((row) => row.id.equals(id))).write(
          ProgramDaysCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreProgramDay(String id, int updatedAt) =>
      transaction(() async {
        final day = await (select(
          programDays,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (day == null) return 0;
        final week = await _requireActiveWeek(day.weekId);
        final program = await _requireActiveProgram(week.programId);
        await _validateTemplateIdForProgram(day.templateId, program);
        return (update(programDays)..where((row) => row.id.equals(id))).write(
          ProgramDaysCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> insertTrainingSchedule(TrainingSchedulesCompanion schedule) =>
      transaction(() async {
        _validateOptionalId(schedule.id);
        await _validateSchedule(
          profileId: schedule.profileId.value,
          programId: schedule.programId.value,
          scheduledDate: schedule.scheduledDate.value,
          weekId: _optionalValue(schedule.weekId),
          programDayId: _optionalValue(schedule.programDayId),
        );
        return into(trainingSchedules).insert(schedule);
      });

  Future<TrainingSchedule?> getTrainingSchedule(String id) => (select(
    trainingSchedules,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<TrainingSchedule>> getSchedulesForDate(
    String profileId,
    String scheduledDate,
  ) async {
    final query =
        select(trainingSchedules).join([
          innerJoin(
            trainingPrograms,
            trainingPrograms.id.equalsExp(trainingSchedules.programId),
          ),
        ])..where(
          trainingSchedules.profileId.equals(profileId) &
              trainingSchedules.scheduledDate.equals(scheduledDate) &
              trainingSchedules.deletedAt.isNull() &
              trainingPrograms.deletedAt.isNull(),
        );
    final rows = await query.get();
    return rows.map((row) => row.readTable(trainingSchedules)).toList();
  }

  Future<bool> updateTrainingSchedule(TrainingSchedule schedule) =>
      transaction(() async {
        requireCanonicalUuidV4(schedule.id, 'id');
        await _validateSchedule(
          profileId: schedule.profileId,
          programId: schedule.programId,
          scheduledDate: schedule.scheduledDate,
          weekId: schedule.weekId,
          programDayId: schedule.programDayId,
        );
        return update(trainingSchedules).replace(schedule);
      });

  Future<int> softDeleteTrainingSchedule(String id, int deletedAt) =>
      (update(trainingSchedules)..where((row) => row.id.equals(id))).write(
        TrainingSchedulesCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );

  Future<int> restoreTrainingSchedule(String id, int updatedAt) =>
      transaction(() async {
        final schedule = await (select(
          trainingSchedules,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (schedule == null) return 0;
        await _validateSchedule(
          profileId: schedule.profileId,
          programId: schedule.programId,
          scheduledDate: schedule.scheduledDate,
          weekId: schedule.weekId,
          programDayId: schedule.programDayId,
        );
        return (update(
          trainingSchedules,
        )..where((row) => row.id.equals(id))).write(
          TrainingSchedulesCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> createTemplateGroup(
    TemplateGroupsCompanion group, {
    required List<String> memberExerciseIds,
  }) => transaction(() async {
    _validateOptionalId(group.id);
    final templateId = group.templateId.value;
    final groupId = group.id.present ? group.id.value : newUuidV4();
    final groupWithId = group.copyWith(id: Value(groupId));
    await _requireActiveTemplate(templateId);
    _validateGroupType(group.groupType.value);
    _requireExpectedGroupCount(group.groupType.value, memberExerciseIds.length);
    _requireDistinctIds(memberExerciseIds, 'memberExerciseIds');

    final insertedId = await into(templateGroups).insert(groupWithId);
    for (final exerciseId in memberExerciseIds) {
      final exercise = await _requireActiveTemplateExercise(exerciseId);
      if (exercise.templateId != templateId || exercise.groupId != null) {
        throw StateError(
          'New group members must be ungrouped exercises in its template.',
        );
      }
      await (update(
        templateExercises,
      )..where((row) => row.id.equals(exerciseId))).write(
        TemplateExercisesCompanion(
          groupId: Value(groupId),
          updatedAt: group.updatedAt,
        ),
      );
    }
    await _validateGroupCardinality(groupId);
    return insertedId;
  });

  Future<TemplateGroup?> getTemplateGroup(String id) => (select(
    templateGroups,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<TemplateGroup>> getTemplateGroups(String templateId) async {
    await _requireActiveTemplate(templateId);
    return (select(templateGroups)
          ..where(
            (row) => row.templateId.equals(templateId) & row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
        .get();
  }

  Future<bool> updateTemplateGroup({
    required String id,
    required String groupType,
    required int sortOrder,
    required int updatedAt,
  }) => transaction(() async {
    requireCanonicalUuidV4(id, 'id');
    _validateGroupType(groupType);
    final group = await _requireActiveGroup(id);
    await _requireActiveTemplate(group.templateId);
    final changed =
        await (update(templateGroups)..where((row) => row.id.equals(id))).write(
          TemplateGroupsCompanion(
            groupType: Value(groupType),
            sortOrder: Value(sortOrder),
            updatedAt: Value(updatedAt),
          ),
        );
    await _validateGroupCardinality(id);
    return changed == 1;
  });

  Future<void> replaceTemplateGroupMembers({
    required String groupId,
    required List<String> memberExerciseIds,
    required int updatedAt,
  }) => transaction(() async {
    _requireDistinctIds(memberExerciseIds, 'memberExerciseIds');
    final group = await _requireActiveGroup(groupId);
    await _requireActiveTemplate(group.templateId);
    final affectedGroupIds = <String>{groupId};
    final targetExercises = <TemplateExercise>[];
    for (final exerciseId in memberExerciseIds) {
      final exercise = await _requireActiveTemplateExercise(exerciseId);
      if (exercise.templateId != group.templateId) {
        throw StateError('Group members must belong to the same template.');
      }
      if (exercise.groupId != null) {
        final sourceGroup = await _requireActiveGroup(exercise.groupId!);
        if (sourceGroup.templateId != group.templateId) {
          throw StateError('Group members must belong to the same template.');
        }
        affectedGroupIds.add(sourceGroup.id);
      }
      targetExercises.add(exercise);
    }

    _requireExpectedGroupCount(group.groupType, targetExercises.length);
    final currentMembers =
        await (select(templateExercises)..where(
              (row) => row.groupId.equals(groupId) & row.deletedAt.isNull(),
            ))
            .get();
    final targetIds = memberExerciseIds.toSet();
    for (final current in currentMembers) {
      if (!targetIds.contains(current.id)) {
        await (update(
          templateExercises,
        )..where((row) => row.id.equals(current.id))).write(
          TemplateExercisesCompanion(
            groupId: const Value(null),
            updatedAt: Value(updatedAt),
          ),
        );
      }
    }
    for (final exercise in targetExercises) {
      if (exercise.groupId != groupId) {
        await (update(
          templateExercises,
        )..where((row) => row.id.equals(exercise.id))).write(
          TemplateExercisesCompanion(
            groupId: Value(groupId),
            updatedAt: Value(updatedAt),
          ),
        );
      }
    }
    await _validateGroupCardinalities(affectedGroupIds);
  });

  Future<int> softDeleteTemplateGroup(String id, int deletedAt) => transaction(
    () async {
      final group = await _requireActiveGroup(id);
      await _requireActiveTemplate(group.templateId);
      await (update(
        templateExercises,
      )..where((row) => row.groupId.equals(id) & row.deletedAt.isNull())).write(
        TemplateExercisesCompanion(
          groupId: const Value(null),
          updatedAt: Value(deletedAt),
        ),
      );
      return (update(templateGroups)..where((row) => row.id.equals(id))).write(
        TemplateGroupsCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );
    },
  );

  Future<int> restoreTemplateGroup(
    String id, {
    required List<String> memberExerciseIds,
    required int updatedAt,
  }) => transaction(() async {
    requireCanonicalUuidV4(id, 'id');
    _requireDistinctIds(memberExerciseIds, 'memberExerciseIds');
    final group = await (select(
      templateGroups,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (group == null) return 0;
    await _requireActiveTemplate(group.templateId);
    _requireExpectedGroupCount(group.groupType, memberExerciseIds.length);
    await (update(templateGroups)..where((row) => row.id.equals(id))).write(
      TemplateGroupsCompanion(
        updatedAt: Value(updatedAt),
        deletedAt: const Value(null),
      ),
    );
    for (final exerciseId in memberExerciseIds) {
      final exercise = await _requireActiveTemplateExercise(exerciseId);
      if (exercise.templateId != group.templateId || exercise.groupId != null) {
        throw StateError(
          'Restored group members must be ungrouped exercises in its template.',
        );
      }
      await (update(
        templateExercises,
      )..where((row) => row.id.equals(exerciseId))).write(
        TemplateExercisesCompanion(
          groupId: Value(id),
          updatedAt: Value(updatedAt),
        ),
      );
    }
    await _validateGroupCardinality(id);
    return 1;
  });

  Future<int> addTemplateExercise(TemplateExercisesCompanion exercise) =>
      transaction(() async {
        _validateOptionalId(exercise.id);
        await _validateTemplateExerciseValues(
          templateId: exercise.templateId.value,
          exerciseId: exercise.exerciseId.value,
          groupId: _optionalValue(exercise.groupId),
        );
        final insertedId = await into(templateExercises).insert(exercise);
        final groupId = _optionalValue(exercise.groupId);
        if (groupId != null) await _validateGroupCardinality(groupId);
        return insertedId;
      });

  Future<TemplateExercise?> getTemplateExercise(String id) => (select(
    templateExercises,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<bool> updateTemplateExercise(TemplateExercise exercise) =>
      transaction(() async {
        requireCanonicalUuidV4(exercise.id, 'id');
        final previous = await _requireActiveTemplateExercise(exercise.id);
        await _validateTemplateExerciseValues(
          templateId: exercise.templateId,
          exerciseId: exercise.exerciseId,
          groupId: exercise.groupId,
        );
        final changed = await update(templateExercises).replace(exercise);
        await _validateGroupCardinalities({
          if (previous.groupId != null) previous.groupId!,
          if (exercise.groupId != null) exercise.groupId!,
        });
        return changed;
      });

  Future<List<TemplateExercise>> getTemplateExercises(String templateId) async {
    await _requireActiveTemplate(templateId);
    final query =
        select(templateExercises).join([
            innerJoin(
              exercises,
              exercises.id.equalsExp(templateExercises.exerciseId),
            ),
            leftOuterJoin(
              templateGroups,
              templateGroups.id.equalsExp(templateExercises.groupId),
            ),
          ])
          ..where(
            templateExercises.templateId.equals(templateId) &
                templateExercises.deletedAt.isNull() &
                exercises.deletedAt.isNull() &
                (templateExercises.groupId.isNull() |
                    (templateGroups.deletedAt.isNull() &
                        templateGroups.templateId.equals(templateId))),
          )
          ..orderBy([OrderingTerm.asc(templateExercises.sortOrder)]);
    final rows = await query.get();
    return rows.map((row) => row.readTable(templateExercises)).toList();
  }

  Future<int> softDeleteTemplateExercise(String id, int deletedAt) =>
      transaction(() async {
        final exercise = await _requireActiveTemplateExercise(id);
        final changed =
            await (update(
              templateExercises,
            )..where((row) => row.id.equals(id))).write(
              TemplateExercisesCompanion(
                updatedAt: Value(deletedAt),
                deletedAt: Value(deletedAt),
              ),
            );
        if (exercise.groupId != null) {
          await _validateGroupCardinality(exercise.groupId!);
        }
        return changed;
      });

  Future<int> restoreTemplateExercise(String id, int updatedAt) =>
      transaction(() async {
        final exercise = await (select(
          templateExercises,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (exercise == null) return 0;
        await _validateTemplateExerciseValues(
          templateId: exercise.templateId,
          exerciseId: exercise.exerciseId,
          groupId: exercise.groupId,
        );
        final changed =
            await (update(
              templateExercises,
            )..where((row) => row.id.equals(id))).write(
              TemplateExercisesCompanion(
                updatedAt: Value(updatedAt),
                deletedAt: const Value(null),
              ),
            );
        if (exercise.groupId != null) {
          await _validateGroupCardinality(exercise.groupId!);
        }
        return changed;
      });

  Future<int> addTemplateSet(TemplateSetsCompanion set) =>
      transaction(() async {
        _validateOptionalId(set.id);
        await _requireActiveTemplateExercise(set.templateExerciseId.value);
        final insertedId = await into(templateSets).insert(set);
        return insertedId;
      });

  Future<TemplateSet?> getTemplateSet(String id) => (select(
    templateSets,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<TemplateSet>> getTemplateSets(String templateExerciseId) async {
    await _requireActiveTemplateExercise(templateExerciseId);
    return (select(templateSets)
          ..where(
            (row) =>
                row.templateExerciseId.equals(templateExerciseId) &
                row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.setNumber)]))
        .get();
  }

  Future<bool> updateTemplateSet(TemplateSet set) => transaction(() async {
    requireCanonicalUuidV4(set.id, 'id');
    await _requireActiveTemplateExercise(set.templateExerciseId);
    if (set.setType != 'drop') await _requireNoActiveDropStages(set.id);
    return update(templateSets).replace(set);
  });

  Future<int> softDeleteTemplateSet(String id, int deletedAt) =>
      transaction(() async {
        final set = await _requireActiveTemplateSet(id);
        await _requireActiveTemplateExercise(set.templateExerciseId);
        return (update(templateSets)..where((row) => row.id.equals(id))).write(
          TemplateSetsCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreTemplateSet(String id, int updatedAt) =>
      transaction(() async {
        final set = await (select(
          templateSets,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (set == null) return 0;
        await _requireActiveTemplateExercise(set.templateExerciseId);
        if (set.setType != 'drop') await _requireNoActiveDropStages(id);
        return (update(templateSets)..where((row) => row.id.equals(id))).write(
          TemplateSetsCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> addDropStage(DropStagesCompanion stage) => transaction(() async {
    _validateOptionalId(stage.id);
    await _requireActiveDropTemplateSet(stage.templateSetId.value);
    return into(dropStages).insert(stage);
  });

  Future<DropStage?> getDropStage(String id) =>
      (select(dropStages)..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<DropStage>> getDropStages(String templateSetId) async {
    await _requireActiveDropTemplateSet(templateSetId);
    return (select(dropStages)
          ..where(
            (row) =>
                row.templateSetId.equals(templateSetId) &
                row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.stageNumber)]))
        .get();
  }

  Future<bool> updateDropStage(DropStage stage) => transaction(() async {
    requireCanonicalUuidV4(stage.id, 'id');
    await _requireActiveDropTemplateSet(stage.templateSetId);
    return update(dropStages).replace(stage);
  });

  Future<int> softDeleteDropStage(String id, int deletedAt) =>
      transaction(() async {
        final stage =
            await (select(dropStages)
                  ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
                .getSingleOrNull();
        if (stage == null) return 0;
        await _requireActiveDropTemplateSet(stage.templateSetId);
        return (update(dropStages)..where((row) => row.id.equals(id))).write(
          DropStagesCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreDropStage(String id, int updatedAt) =>
      transaction(() async {
        final stage = await (select(
          dropStages,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (stage == null) return 0;
        await _requireActiveDropTemplateSet(stage.templateSetId);
        return (update(dropStages)..where((row) => row.id.equals(id))).write(
          DropStagesCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<TemplateComposition> getActiveTemplateComposition(
    String templateId,
  ) => transaction(() async {
    await _requireActiveTemplate(templateId);
    final groups =
        await (select(templateGroups)
              ..where(
                (row) =>
                    row.templateId.equals(templateId) & row.deletedAt.isNull(),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final exercises = await getTemplateExercises(templateId);
    final exerciseIds = exercises.map((exercise) => exercise.id).toSet();
    final sets = exerciseIds.isEmpty
        ? <TemplateSet>[]
        : await (select(templateSets)..where(
                (row) =>
                    row.templateExerciseId.isIn(exerciseIds) &
                    row.deletedAt.isNull(),
              ))
              .get();
    final setOrder = {
      for (var index = 0; index < exercises.length; index++)
        exercises[index].id: index,
    };
    sets.sort((a, b) {
      final exerciseComparison = setOrder[a.templateExerciseId]!.compareTo(
        setOrder[b.templateExerciseId]!,
      );
      return exerciseComparison != 0
          ? exerciseComparison
          : a.setNumber.compareTo(b.setNumber);
    });
    final dropSetIds = sets
        .where((set) => set.setType == 'drop')
        .map((set) => set.id)
        .toSet();
    final stages = dropSetIds.isEmpty
        ? <DropStage>[]
        : await (select(dropStages)..where(
                (row) =>
                    row.templateSetId.isIn(dropSetIds) & row.deletedAt.isNull(),
              ))
              .get();
    final setOrderById = {
      for (var index = 0; index < sets.length; index++) sets[index].id: index,
    };
    stages.sort((a, b) {
      final setComparison = setOrderById[a.templateSetId]!.compareTo(
        setOrderById[b.templateSetId]!,
      );
      return setComparison != 0
          ? setComparison
          : a.stageNumber.compareTo(b.stageNumber);
    });
    return TemplateComposition(
      groups: groups,
      exercises: exercises,
      sets: sets,
      dropStages: stages,
    );
  });

  Future<void> _validateTemplateExerciseValues({
    required String templateId,
    required String exerciseId,
    required String? groupId,
  }) async {
    await _requireActiveTemplate(templateId);
    final exercise =
        await (select(exercises)..where(
              (row) => row.id.equals(exerciseId) & row.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (exercise == null) {
      throw StateError(
        'Exercise $exerciseId does not exist or is soft-deleted.',
      );
    }
    if (groupId != null) {
      final group = await _requireActiveGroup(groupId);
      if (group.templateId != templateId) {
        throw StateError(
          'Template exercise group must belong to its template.',
        );
      }
    }
  }

  Future<TemplateExercise> _requireActiveTemplateExercise(String id) async {
    final exercise =
        await (select(templateExercises)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (exercise == null) {
      throw StateError(
        'Template exercise $id does not exist or is soft-deleted.',
      );
    }
    await _validateTemplateExerciseValues(
      templateId: exercise.templateId,
      exerciseId: exercise.exerciseId,
      groupId: exercise.groupId,
    );
    return exercise;
  }

  Future<TemplateSet> _requireActiveTemplateSet(String id) async {
    final set =
        await (select(templateSets)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (set == null) {
      throw StateError('Template set $id does not exist or is soft-deleted.');
    }
    await _requireActiveTemplateExercise(set.templateExerciseId);
    return set;
  }

  Future<TemplateSet> _requireActiveDropTemplateSet(String id) async {
    final set = await _requireActiveTemplateSet(id);
    if (set.setType != 'drop') {
      throw StateError('Drop stages require a parent set_type of drop.');
    }
    return set;
  }

  Future<TemplateGroup> _requireActiveGroup(String id) async {
    final group =
        await (select(templateGroups)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (group == null) {
      throw StateError('Template group $id does not exist or is soft-deleted.');
    }
    return group;
  }

  Future<void> _validateGroupCardinalities(Iterable<String> ids) async {
    for (final id in ids.toSet()) {
      await _validateGroupCardinality(id);
    }
  }

  Future<void> _validateGroupCardinality(String id) async {
    final group = await _requireActiveGroup(id);
    await _requireActiveTemplate(group.templateId);
    final members = await (select(
      templateExercises,
    )..where((row) => row.groupId.equals(id) & row.deletedAt.isNull())).get();
    _requireExpectedGroupCount(group.groupType, members.length);
  }

  Future<void> _requireNoActiveDropStages(String setId) async {
    final stages =
        await (select(dropStages)..where(
              (row) => row.templateSetId.equals(setId) & row.deletedAt.isNull(),
            ))
            .get();
    if (stages.isNotEmpty) {
      throw StateError(
        'A set with active drop stages must keep set_type = drop.',
      );
    }
  }

  Future<void> _requireProfile(String id) async {
    final profile = await (select(
      appProfiles,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (profile == null) {
      throw StateError('Profile $id does not exist.');
    }
  }

  Future<TrainingProgram> _requireActiveProgram(String id) async {
    final program =
        await (select(trainingPrograms)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (program == null) {
      throw StateError('Program $id does not exist or is soft-deleted.');
    }
    await _requireProfile(program.profileId);
    return program;
  }

  Future<ProgramWeek> _requireActiveWeek(String id) async {
    final week =
        await (select(programWeeks)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (week == null) {
      throw StateError('Program week $id does not exist or is soft-deleted.');
    }
    await _requireActiveProgram(week.programId);
    return week;
  }

  Future<void> _validateTemplateOwner({
    required String profileId,
    required String? programId,
  }) async {
    await _requireProfile(profileId);
    if (programId == null) return;
    final program = await _requireActiveProgram(programId);
    if (program.profileId != profileId) {
      throw StateError(
        'A program-bound template must share its owner profile.',
      );
    }
  }

  Future<WorkoutTemplate> _requireActiveTemplate(String id) async {
    final template =
        await (select(workoutTemplates)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (template == null) {
      throw StateError('Template $id does not exist or is soft-deleted.');
    }
    await _validateTemplateOwner(
      profileId: template.profileId,
      programId: template.programId,
    );
    return template;
  }

  Future<void> _validateTemplateIdForProgram(
    String? templateId,
    TrainingProgram program,
  ) async {
    if (templateId == null) return;
    final template = await _requireActiveTemplate(templateId);
    _validateTemplateForProgram(template, program);
  }

  void _validateTemplateForProgram(
    WorkoutTemplate template,
    TrainingProgram program,
  ) {
    if (template.profileId != program.profileId ||
        (template.programId != null && template.programId != program.id)) {
      throw StateError(
        'A program day template must be generic or belong to the same '
        'program and profile.',
      );
    }
  }

  Future<void> _validateSchedule({
    required String profileId,
    required String programId,
    required String scheduledDate,
    required String? weekId,
    required String? programDayId,
  }) async {
    _validateScheduledDate(scheduledDate);
    final program = await _requireActiveProgram(programId);
    if (profileId != program.profileId) {
      throw StateError('Schedule profile must match its program owner.');
    }

    ProgramWeek? week;
    if (weekId != null) {
      week = await _requireActiveWeek(weekId);
      if (week.programId != programId) {
        throw StateError('Schedule week must belong to its selected program.');
      }
    }

    if (programDayId != null) {
      if (week == null) {
        throw StateError('A scheduled program day requires its exact week.');
      }
      final day =
          await (select(programDays)..where(
                (row) => row.id.equals(programDayId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (day == null) {
        throw StateError(
          'Program day $programDayId does not exist or is soft-deleted.',
        );
      }
      if (day.weekId != week.id) {
        throw StateError('Schedule day must belong to its selected week.');
      }
      await _validateTemplateIdForProgram(day.templateId, program);
    }
  }
}

void _validateScheduledDate(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) {
    throw FormatException('Scheduled date must use YYYY-MM-DD.', value);
  }

  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final parsed = DateTime.utc(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    throw FormatException('Scheduled date is not a real calendar date.', value);
  }
}

String? _optionalValue(Value<String?> value) =>
    value.present ? value.value : null;

void _validateOptionalId(Value<String> id) {
  if (id.present) {
    requireCanonicalUuidV4(id.value, 'id');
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

class TemplateComposition {
  const TemplateComposition({
    required this.groups,
    required this.exercises,
    required this.sets,
    required this.dropStages,
  });

  final List<TemplateGroup> groups;
  final List<TemplateExercise> exercises;
  final List<TemplateSet> sets;
  final List<DropStage> dropStages;
}
