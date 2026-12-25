// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_dao.dart';

// ignore_for_file: type=lint
mixin _$ProgramDaoMixin on DatabaseAccessor<AppDatabase> {
  $AppProfilesTable get appProfiles => attachedDatabase.appProfiles;
  $TrainingProgramsTable get trainingPrograms =>
      attachedDatabase.trainingPrograms;
  $ProgramGoalsTable get programGoals => attachedDatabase.programGoals;
  $ProgramWeeksTable get programWeeks => attachedDatabase.programWeeks;
  $WorkoutTemplatesTable get workoutTemplates =>
      attachedDatabase.workoutTemplates;
  $ProgramDaysTable get programDays => attachedDatabase.programDays;
  $TrainingSchedulesTable get trainingSchedules =>
      attachedDatabase.trainingSchedules;
  ProgramDaoManager get managers => ProgramDaoManager(this);
}

class ProgramDaoManager {
  final _$ProgramDaoMixin _db;
  ProgramDaoManager(this._db);
  $$AppProfilesTableTableManager get appProfiles =>
      $$AppProfilesTableTableManager(_db.attachedDatabase, _db.appProfiles);
  $$TrainingProgramsTableTableManager get trainingPrograms =>
      $$TrainingProgramsTableTableManager(
        _db.attachedDatabase,
        _db.trainingPrograms,
      );
  $$ProgramGoalsTableTableManager get programGoals =>
      $$ProgramGoalsTableTableManager(_db.attachedDatabase, _db.programGoals);
  $$ProgramWeeksTableTableManager get programWeeks =>
      $$ProgramWeeksTableTableManager(_db.attachedDatabase, _db.programWeeks);
  $$WorkoutTemplatesTableTableManager get workoutTemplates =>
      $$WorkoutTemplatesTableTableManager(
        _db.attachedDatabase,
        _db.workoutTemplates,
      );
  $$ProgramDaysTableTableManager get programDays =>
      $$ProgramDaysTableTableManager(_db.attachedDatabase, _db.programDays);
  $$TrainingSchedulesTableTableManager get trainingSchedules =>
      $$TrainingSchedulesTableTableManager(
        _db.attachedDatabase,
        _db.trainingSchedules,
      );
}
