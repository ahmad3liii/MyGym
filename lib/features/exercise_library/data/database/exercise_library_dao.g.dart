// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'exercise_library_dao.dart';

// ignore_for_file: type=lint
mixin _$ExerciseLibraryDaoMixin on DatabaseAccessor<AppDatabase> {
  $MuscleGroupsTable get muscleGroups => attachedDatabase.muscleGroups;
  $EquipmentTable get equipment => attachedDatabase.equipment;
  $ExercisesTable get exercises => attachedDatabase.exercises;
  $ExerciseLocalizationsTable get exerciseLocalizations =>
      attachedDatabase.exerciseLocalizations;
  $ExerciseMuscleGroupsTable get exerciseMuscleGroups =>
      attachedDatabase.exerciseMuscleGroups;
  $ExerciseEquipmentTable get exerciseEquipment =>
      attachedDatabase.exerciseEquipment;
  ExerciseLibraryDaoManager get managers => ExerciseLibraryDaoManager(this);
}

class ExerciseLibraryDaoManager {
  final _$ExerciseLibraryDaoMixin _db;
  ExerciseLibraryDaoManager(this._db);
  $$MuscleGroupsTableTableManager get muscleGroups =>
      $$MuscleGroupsTableTableManager(_db.attachedDatabase, _db.muscleGroups);
  $$EquipmentTableTableManager get equipment =>
      $$EquipmentTableTableManager(_db.attachedDatabase, _db.equipment);
  $$ExercisesTableTableManager get exercises =>
      $$ExercisesTableTableManager(_db.attachedDatabase, _db.exercises);
  $$ExerciseLocalizationsTableTableManager get exerciseLocalizations =>
      $$ExerciseLocalizationsTableTableManager(
        _db.attachedDatabase,
        _db.exerciseLocalizations,
      );
  $$ExerciseMuscleGroupsTableTableManager get exerciseMuscleGroups =>
      $$ExerciseMuscleGroupsTableTableManager(
        _db.attachedDatabase,
        _db.exerciseMuscleGroups,
      );
  $$ExerciseEquipmentTableTableManager get exerciseEquipment =>
      $$ExerciseEquipmentTableTableManager(
        _db.attachedDatabase,
        _db.exerciseEquipment,
      );
}
