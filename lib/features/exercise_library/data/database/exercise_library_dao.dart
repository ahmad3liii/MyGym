import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/uuid.dart';

part 'exercise_library_dao.g.dart';

@DriftAccessor(
  tables: [
    MuscleGroups,
    Equipment,
    Exercises,
    ExerciseLocalizations,
    ExerciseMuscleGroups,
    ExerciseEquipment,
  ],
)
class ExerciseLibraryDao extends DatabaseAccessor<AppDatabase>
    with _$ExerciseLibraryDaoMixin {
  ExerciseLibraryDao(super.db);

  Future<int> insertMuscleGroup(MuscleGroupsCompanion muscleGroup) {
    _validateOptionalId(muscleGroup.id);
    return into(muscleGroups).insert(muscleGroup);
  }

  Future<MuscleGroup?> getMuscleGroup(String id) => (select(
    muscleGroups,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<MuscleGroup>> getActiveMuscleGroups() =>
      (select(muscleGroups)..where((row) => row.deletedAt.isNull())).get();

  Future<bool> updateMuscleGroup(MuscleGroup muscleGroup) {
    requireCanonicalUuidV4(muscleGroup.id, 'id');
    return update(muscleGroups).replace(muscleGroup);
  }

  Future<int> softDeleteMuscleGroup(String id, int deletedAt) =>
      (update(muscleGroups)..where((row) => row.id.equals(id))).write(
        MuscleGroupsCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );

  Future<int> restoreMuscleGroup(String id, int updatedAt) =>
      (update(muscleGroups)..where((row) => row.id.equals(id))).write(
        MuscleGroupsCompanion(
          updatedAt: Value(updatedAt),
          deletedAt: const Value(null),
        ),
      );

  Future<int> insertEquipment(EquipmentCompanion equipment) {
    _validateOptionalId(equipment.id);
    return into(this.equipment).insert(equipment);
  }

  Future<EquipmentData?> getEquipment(String id) =>
      (select(equipment)..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<EquipmentData>> getActiveEquipment() =>
      (select(equipment)..where((row) => row.deletedAt.isNull())).get();

  Future<bool> updateEquipment(EquipmentData equipment) {
    requireCanonicalUuidV4(equipment.id, 'id');
    return update(this.equipment).replace(equipment);
  }

  Future<int> softDeleteEquipment(String id, int deletedAt) =>
      (update(equipment)..where((row) => row.id.equals(id))).write(
        EquipmentCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );

  Future<int> restoreEquipment(String id, int updatedAt) =>
      (update(equipment)..where((row) => row.id.equals(id))).write(
        EquipmentCompanion(
          updatedAt: Value(updatedAt),
          deletedAt: const Value(null),
        ),
      );

  Future<int> insertExercise(ExercisesCompanion exercise) {
    _validateOptionalId(exercise.id);
    return into(exercises).insert(exercise);
  }

  Future<Exercise?> getExercise(String id) =>
      (select(exercises)..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<Exercise>> searchExercises(String normalizedQuery) =>
      (select(exercises)
            ..where(
              (row) =>
                  row.deletedAt.isNull() &
                  row.nameNormalized.contains(normalizedQuery),
            )
            ..orderBy([(row) => OrderingTerm.asc(row.nameNormalized)]))
          .get();

  Future<bool> updateExercise(Exercise exercise) {
    requireCanonicalUuidV4(exercise.id, 'id');
    return update(exercises).replace(exercise);
  }

  Future<int> softDeleteExercise(String id, int deletedAt) =>
      (update(exercises)..where((row) => row.id.equals(id))).write(
        ExercisesCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );

  Future<int> restoreExercise(String id, int updatedAt) =>
      (update(exercises)..where((row) => row.id.equals(id))).write(
        ExercisesCompanion(
          updatedAt: Value(updatedAt),
          deletedAt: const Value(null),
        ),
      );

  Future<int> insertLocalization(ExerciseLocalizationsCompanion localization) =>
      transaction(() async {
        _validateOptionalId(localization.id);
        await _requireActiveExercise(localization.exerciseId.value);
        return into(exerciseLocalizations).insert(localization);
      });

  Future<List<ExerciseLocalization>> getLocalizations(String exerciseId) async {
    final query =
        select(exerciseLocalizations).join([
          innerJoin(
            exercises,
            exercises.id.equalsExp(exerciseLocalizations.exerciseId),
          ),
        ])..where(
          exerciseLocalizations.exerciseId.equals(exerciseId) &
              exerciseLocalizations.deletedAt.isNull() &
              exercises.deletedAt.isNull(),
        );
    final rows = await query.get();
    return rows.map((row) => row.readTable(exerciseLocalizations)).toList();
  }

  Future<int> softDeleteLocalization(String id, int deletedAt) =>
      (update(exerciseLocalizations)..where((row) => row.id.equals(id))).write(
        ExerciseLocalizationsCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );

  Future<int> restoreLocalization(String id, int updatedAt) =>
      (update(exerciseLocalizations)..where((row) => row.id.equals(id))).write(
        ExerciseLocalizationsCompanion(
          updatedAt: Value(updatedAt),
          deletedAt: const Value(null),
        ),
      );

  Future<void> replaceMuscleGroups({
    required String exerciseId,
    required List<ExerciseMuscleGroupsCompanion> links,
    required int updatedAt,
  }) => transaction(() async {
    await _requireActiveExercise(exerciseId);
    for (final link in links) {
      if (link.exerciseId.value != exerciseId) {
        throw ArgumentError.value(
          link.exerciseId.value,
          'links',
          'Every muscle-group link must belong to $exerciseId.',
        );
      }
    }
    await _requireActiveMuscleGroups(
      links.map((link) => link.muscleGroupId.value),
    );

    await (delete(
      exerciseMuscleGroups,
    )..where((row) => row.exerciseId.equals(exerciseId))).go();
    await batch((batch) {
      batch.insertAll(exerciseMuscleGroups, links);
    });
    await (update(exercises)..where((row) => row.id.equals(exerciseId))).write(
      ExercisesCompanion(updatedAt: Value(updatedAt)),
    );
  });

  Future<void> replaceEquipment({
    required String exerciseId,
    required List<ExerciseEquipmentCompanion> links,
    required int updatedAt,
  }) => transaction(() async {
    await _requireActiveExercise(exerciseId);
    for (final link in links) {
      if (link.exerciseId.value != exerciseId) {
        throw ArgumentError.value(
          link.exerciseId.value,
          'links',
          'Every equipment link must belong to $exerciseId.',
        );
      }
    }
    await _requireActiveEquipment(links.map((link) => link.equipmentId.value));

    await (delete(
      exerciseEquipment,
    )..where((row) => row.exerciseId.equals(exerciseId))).go();
    await batch((batch) {
      batch.insertAll(exerciseEquipment, links);
    });
    await (update(exercises)..where((row) => row.id.equals(exerciseId))).write(
      ExercisesCompanion(updatedAt: Value(updatedAt)),
    );
  });

  Future<List<ExerciseMuscleGroup>> getMuscleGroupsForExercise(
    String exerciseId,
  ) async {
    final query =
        select(exerciseMuscleGroups).join([
          innerJoin(
            exercises,
            exercises.id.equalsExp(exerciseMuscleGroups.exerciseId),
          ),
          innerJoin(
            muscleGroups,
            muscleGroups.id.equalsExp(exerciseMuscleGroups.muscleGroupId),
          ),
        ])..where(
          exerciseMuscleGroups.exerciseId.equals(exerciseId) &
              exercises.deletedAt.isNull() &
              muscleGroups.deletedAt.isNull(),
        );
    final rows = await query.get();
    return rows.map((row) => row.readTable(exerciseMuscleGroups)).toList();
  }

  Future<List<ExerciseEquipmentData>> getEquipmentForExercise(
    String exerciseId,
  ) async {
    final query =
        select(exerciseEquipment).join([
          innerJoin(
            exercises,
            exercises.id.equalsExp(exerciseEquipment.exerciseId),
          ),
          innerJoin(
            equipment,
            equipment.id.equalsExp(exerciseEquipment.equipmentId),
          ),
        ])..where(
          exerciseEquipment.exerciseId.equals(exerciseId) &
              exercises.deletedAt.isNull() &
              equipment.deletedAt.isNull(),
        );
    final rows = await query.get();
    return rows.map((row) => row.readTable(exerciseEquipment)).toList();
  }

  Future<void> _requireActiveExercise(String id) async {
    final exercise =
        await (select(exercises)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (exercise == null) {
      throw StateError('Exercise $id does not exist or is soft-deleted.');
    }
  }

  Future<void> _requireActiveMuscleGroups(Iterable<String> ids) async {
    final requestedIds = ids.toSet();
    if (requestedIds.isEmpty) return;

    final activeIds =
        await (selectOnly(muscleGroups)
              ..addColumns([muscleGroups.id])
              ..where(
                muscleGroups.id.isIn(requestedIds) &
                    muscleGroups.deletedAt.isNull(),
              ))
            .map((row) => row.read(muscleGroups.id))
            .get();
    final inactiveIds = requestedIds.difference(activeIds.toSet());
    if (inactiveIds.isNotEmpty) {
      throw StateError(
        'Muscle groups do not exist or are soft-deleted: '
        '${inactiveIds.join(', ')}.',
      );
    }
  }

  Future<void> _requireActiveEquipment(Iterable<String> ids) async {
    final requestedIds = ids.toSet();
    if (requestedIds.isEmpty) return;

    final activeIds =
        await (selectOnly(equipment)
              ..addColumns([equipment.id])
              ..where(
                equipment.id.isIn(requestedIds) & equipment.deletedAt.isNull(),
              ))
            .map((row) => row.read(equipment.id))
            .get();
    final inactiveIds = requestedIds.difference(activeIds.toSet());
    if (inactiveIds.isNotEmpty) {
      throw StateError(
        'Equipment does not exist or is soft-deleted: '
        '${inactiveIds.join(', ')}.',
      );
    }
  }
}

void _validateOptionalId(Value<String> id) {
  if (id.present) {
    requireCanonicalUuidV4(id.value, 'id');
  }
}
