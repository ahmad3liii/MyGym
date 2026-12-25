// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_dao.dart';

// ignore_for_file: type=lint
mixin _$WorkoutDaoMixin on DatabaseAccessor<AppDatabase> {
  $AppProfilesTable get appProfiles => attachedDatabase.appProfiles;
  $TrainingProgramsTable get trainingPrograms =>
      attachedDatabase.trainingPrograms;
  $WorkoutTemplatesTable get workoutTemplates =>
      attachedDatabase.workoutTemplates;
  $ProgramWeeksTable get programWeeks => attachedDatabase.programWeeks;
  $ProgramDaysTable get programDays => attachedDatabase.programDays;
  $TrainingSchedulesTable get trainingSchedules =>
      attachedDatabase.trainingSchedules;
  $ExercisesTable get exercises => attachedDatabase.exercises;
  $TemplateGroupsTable get templateGroups => attachedDatabase.templateGroups;
  $TemplateExercisesTable get templateExercises =>
      attachedDatabase.templateExercises;
  $TemplateSetsTable get templateSets => attachedDatabase.templateSets;
  $DropStagesTable get dropStages => attachedDatabase.dropStages;
  $WorkoutSessionsTable get workoutSessions => attachedDatabase.workoutSessions;
  $SessionExerciseGroupsTable get sessionExerciseGroups =>
      attachedDatabase.sessionExerciseGroups;
  $SessionExercisesTable get sessionExercises =>
      attachedDatabase.sessionExercises;
  $SessionSetsTable get sessionSets => attachedDatabase.sessionSets;
  $SessionDropStagesTable get sessionDropStages =>
      attachedDatabase.sessionDropStages;
  $RestPeriodsTable get restPeriods => attachedDatabase.restPeriods;
  WorkoutDaoManager get managers => WorkoutDaoManager(this);
}

class WorkoutDaoManager {
  final _$WorkoutDaoMixin _db;
  WorkoutDaoManager(this._db);
  $$AppProfilesTableTableManager get appProfiles =>
      $$AppProfilesTableTableManager(_db.attachedDatabase, _db.appProfiles);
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
  $$ExercisesTableTableManager get exercises =>
      $$ExercisesTableTableManager(_db.attachedDatabase, _db.exercises);
  $$TemplateGroupsTableTableManager get templateGroups =>
      $$TemplateGroupsTableTableManager(
        _db.attachedDatabase,
        _db.templateGroups,
      );
  $$TemplateExercisesTableTableManager get templateExercises =>
      $$TemplateExercisesTableTableManager(
        _db.attachedDatabase,
        _db.templateExercises,
      );
  $$TemplateSetsTableTableManager get templateSets =>
      $$TemplateSetsTableTableManager(_db.attachedDatabase, _db.templateSets);
  $$DropStagesTableTableManager get dropStages =>
      $$DropStagesTableTableManager(_db.attachedDatabase, _db.dropStages);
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
  $$SessionDropStagesTableTableManager get sessionDropStages =>
      $$SessionDropStagesTableTableManager(
        _db.attachedDatabase,
        _db.sessionDropStages,
      );
  $$RestPeriodsTableTableManager get restPeriods =>
      $$RestPeriodsTableTableManager(_db.attachedDatabase, _db.restPeriods);
}
