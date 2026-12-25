// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'progress_dao.dart';

// ignore_for_file: type=lint
mixin _$ProgressDaoMixin on DatabaseAccessor<AppDatabase> {
  $AppProfilesTable get appProfiles => attachedDatabase.appProfiles;
  $ExercisesTable get exercises => attachedDatabase.exercises;
  $TrainingProgramsTable get trainingPrograms =>
      attachedDatabase.trainingPrograms;
  $WorkoutTemplatesTable get workoutTemplates =>
      attachedDatabase.workoutTemplates;
  $ProgramWeeksTable get programWeeks => attachedDatabase.programWeeks;
  $ProgramDaysTable get programDays => attachedDatabase.programDays;
  $TrainingSchedulesTable get trainingSchedules =>
      attachedDatabase.trainingSchedules;
  $WorkoutSessionsTable get workoutSessions => attachedDatabase.workoutSessions;
  $SessionExerciseGroupsTable get sessionExerciseGroups =>
      attachedDatabase.sessionExerciseGroups;
  $SessionExercisesTable get sessionExercises =>
      attachedDatabase.sessionExercises;
  $SessionSetsTable get sessionSets => attachedDatabase.sessionSets;
  $PersonalRecordsTable get personalRecords => attachedDatabase.personalRecords;
  $BodyMeasurementsTable get bodyMeasurements =>
      attachedDatabase.bodyMeasurements;
  ProgressDaoManager get managers => ProgressDaoManager(this);
}

class ProgressDaoManager {
  final _$ProgressDaoMixin _db;
  ProgressDaoManager(this._db);
  $$AppProfilesTableTableManager get appProfiles =>
      $$AppProfilesTableTableManager(_db.attachedDatabase, _db.appProfiles);
  $$ExercisesTableTableManager get exercises =>
      $$ExercisesTableTableManager(_db.attachedDatabase, _db.exercises);
  $$TrainingProgramsTableTableManager get trainingPrograms =>
      $$TrainingProgramsTableTableManager(
        _db.attachedDatabase,
        _db.trainingPrograms,
      );
  $$WorkoutTemplatesTableTableManager get workoutTemplates =>
      $$WorkoutTemplatesTableTableManager(
        _db.attachedDatabase,
        _db.workoutTemplates,
      );
  $$ProgramWeeksTableTableManager get programWeeks =>
      $$ProgramWeeksTableTableManager(_db.attachedDatabase, _db.programWeeks);
  $$ProgramDaysTableTableManager get programDays =>
      $$ProgramDaysTableTableManager(_db.attachedDatabase, _db.programDays);
  $$TrainingSchedulesTableTableManager get trainingSchedules =>
      $$TrainingSchedulesTableTableManager(
        _db.attachedDatabase,
        _db.trainingSchedules,
      );
  $$WorkoutSessionsTableTableManager get workoutSessions =>
      $$WorkoutSessionsTableTableManager(
        _db.attachedDatabase,
        _db.workoutSessions,
      );
  $$SessionExerciseGroupsTableTableManager get sessionExerciseGroups =>
      $$SessionExerciseGroupsTableTableManager(
        _db.attachedDatabase,
        _db.sessionExerciseGroups,
      );
  $$SessionExercisesTableTableManager get sessionExercises =>
      $$SessionExercisesTableTableManager(
        _db.attachedDatabase,
        _db.sessionExercises,
      );
  $$SessionSetsTableTableManager get sessionSets =>
      $$SessionSetsTableTableManager(_db.attachedDatabase, _db.sessionSets);
  $$PersonalRecordsTableTableManager get personalRecords =>
      $$PersonalRecordsTableTableManager(
        _db.attachedDatabase,
        _db.personalRecords,
      );
  $$BodyMeasurementsTableTableManager get bodyMeasurements =>
      $$BodyMeasurementsTableTableManager(
        _db.attachedDatabase,
        _db.bodyMeasurements,
      );
}
