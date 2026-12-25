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
