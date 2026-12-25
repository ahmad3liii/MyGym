import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/uuid.dart';

part 'profile_dao.g.dart';

@DriftAccessor(tables: [AppProfiles, PersonalTrainingGoals])
class ProfileDao extends DatabaseAccessor<AppDatabase> with _$ProfileDaoMixin {
  ProfileDao(super.db);

  Future<AppProfile?> getCanonicalProfile() => (select(
    appProfiles,
  )..where((profile) => profile.singletonKey.equals(1))).getSingleOrNull();

  Future<int> insertProfile(AppProfilesCompanion profile) {
    _validateOptionalId(profile.id);
    return into(appProfiles).insert(profile);
  }

  Future<bool> updateProfile(AppProfile profile) {
    requireCanonicalUuidV4(profile.id, 'id');
    return update(appProfiles).replace(profile);
  }

  Future<PersonalTrainingGoal?> getGoal(String id) => (select(
    personalTrainingGoals,
  )..where((goal) => goal.id.equals(id))).getSingleOrNull();

  Future<List<PersonalTrainingGoal>> getGoalsForProfile(String profileId) =>
      (select(personalTrainingGoals)
            ..where(
              (goal) =>
                  goal.profileId.equals(profileId) & goal.deletedAt.isNull(),
            )
            ..orderBy([(goal) => OrderingTerm.asc(goal.priority)]))
          .get();

  Future<int> insertGoal(PersonalTrainingGoalsCompanion goal) {
    _validateOptionalId(goal.id);
    return into(personalTrainingGoals).insert(goal);
  }

  Future<bool> updateGoal(PersonalTrainingGoal goal) {
    requireCanonicalUuidV4(goal.id, 'id');
    return update(personalTrainingGoals).replace(goal);
  }

  Future<int> softDeleteGoal(String id, int deletedAt) =>
      (update(
        personalTrainingGoals,
      )..where((goal) => goal.id.equals(id))).write(
        PersonalTrainingGoalsCompanion(
          updatedAt: Value(deletedAt),
          deletedAt: Value(deletedAt),
        ),
      );

  Future<int> restoreGoal(String id, int updatedAt) =>
      (update(
        personalTrainingGoals,
      )..where((goal) => goal.id.equals(id))).write(
        PersonalTrainingGoalsCompanion(
          updatedAt: Value(updatedAt),
          deletedAt: const Value(null),
        ),
      );
}

void _validateOptionalId(Value<String> id) {
  if (id.present) {
    requireCanonicalUuidV4(id.value, 'id');
  }
}
