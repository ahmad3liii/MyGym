// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile_dao.dart';

// ignore_for_file: type=lint
mixin _$ProfileDaoMixin on DatabaseAccessor<AppDatabase> {
  $AppProfilesTable get appProfiles => attachedDatabase.appProfiles;
  $PersonalTrainingGoalsTable get personalTrainingGoals =>
      attachedDatabase.personalTrainingGoals;
  ProfileDaoManager get managers => ProfileDaoManager(this);
}

class ProfileDaoManager {
  final _$ProfileDaoMixin _db;
  ProfileDaoManager(this._db);
  $$AppProfilesTableTableManager get appProfiles =>
      $$AppProfilesTableTableManager(_db.attachedDatabase, _db.appProfiles);
  $$PersonalTrainingGoalsTableTableManager get personalTrainingGoals =>
      $$PersonalTrainingGoalsTableTableManager(
        _db.attachedDatabase,
        _db.personalTrainingGoals,
      );
}
