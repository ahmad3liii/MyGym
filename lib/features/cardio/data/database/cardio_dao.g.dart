// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cardio_dao.dart';

// ignore_for_file: type=lint
mixin _$CardioDaoMixin on DatabaseAccessor<AppDatabase> {
  $AppProfilesTable get appProfiles => attachedDatabase.appProfiles;
  $CardioGuidedTemplatesTable get cardioGuidedTemplates =>
      attachedDatabase.cardioGuidedTemplates;
  $CardioGuidedPhasesTable get cardioGuidedPhases =>
      attachedDatabase.cardioGuidedPhases;
  CardioDaoManager get managers => CardioDaoManager(this);
}

class CardioDaoManager {
  final _$CardioDaoMixin _db;
  CardioDaoManager(this._db);
  $$AppProfilesTableTableManager get appProfiles =>
      $$AppProfilesTableTableManager(_db.attachedDatabase, _db.appProfiles);
  $$CardioGuidedTemplatesTableTableManager get cardioGuidedTemplates =>
      $$CardioGuidedTemplatesTableTableManager(
        _db.attachedDatabase,
        _db.cardioGuidedTemplates,
      );
  $$CardioGuidedPhasesTableTableManager get cardioGuidedPhases =>
      $$CardioGuidedPhasesTableTableManager(
        _db.attachedDatabase,
        _db.cardioGuidedPhases,
      );
}
