import 'package:drift/drift.dart' show Value, Variable, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:liftriq/core/database/app_database.dart';
import 'package:liftriq/core/database/uuid.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase database;
  late String profileId;

  setUp(() async {
    database = AppDatabase.forTesting();
    await database.initialize();
    await database.profileDao.insertProfile(_profile());
    profileId = (await database.profileDao.getCanonicalProfile())!.id;
  });

  tearDown(() => database.close());

  test(
    'guided templates support profile CRUD, tombstones and history',
    () async {
      final olderId = newUuidV4();
      final newerId = newUuidV4();
      await database.cardioDao.createGuidedTemplate(
        _template(
          id: olderId,
          profileId: profileId,
          name: 'Outdoor walk',
          createdAt: 10,
        ),
      );
      await database.cardioDao.createGuidedTemplate(
        _template(
          id: newerId,
          profileId: profileId,
          name: 'Treadmill intervals',
          createdAt: 20,
        ),
      );
      await expectLater(
        database.cardioDao.createGuidedTemplate(
          _template(
            profileId: newUuidV4(),
            name: 'Invalid owner',
            createdAt: 30,
          ),
        ),
        throwsA(isA<StateError>()),
      );

      expect(
        (await database.cardioDao.getGuidedTemplatesForProfile(
          profileId,
        )).map((template) => template.id),
        [newerId, olderId],
      );
      final template = (await database.cardioDao.getGuidedTemplate(olderId))!;
      expect(template.configurationVersion, 1);
      expect(
        await database.cardioDao.updateGuidedTemplate(
          template.copyWith(
            description: const Value('Updated description'),
            updatedAt: 11,
          ),
        ),
        isTrue,
      );
      expect(await database.cardioDao.softDeleteGuidedTemplate(olderId, 12), 1);
      expect(
        (await database.cardioDao.getGuidedTemplatesForProfile(
          profileId,
        )).map((row) => row.id),
        [newerId],
      );
      expect(await database.cardioDao.restoreGuidedTemplate(olderId, 13), 1);
    },
  );

  test(
    'guided phases enforce template ownership, ordering and cascade',
    () async {
      final templateId = newUuidV4();
      await database.cardioDao.createGuidedTemplate(
        _template(
          id: templateId,
          profileId: profileId,
          name: 'Intervals',
          createdAt: 10,
        ),
      );
      final firstId = newUuidV4();
      await database.cardioDao.addGuidedPhase(
        _phase(
          id: newUuidV4(),
          templateId: templateId,
          phaseNumber: 2,
          createdAt: 20,
        ),
      );
      await database.cardioDao.addGuidedPhase(
        _phase(
          id: firstId,
          templateId: templateId,
          phaseNumber: 1,
          createdAt: 10,
        ),
      );
      await expectLater(
        database.cardioDao.addGuidedPhase(
          _phase(templateId: newUuidV4(), phaseNumber: 3, createdAt: 30),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.cardioDao.addGuidedPhase(
          _phase(templateId: templateId, phaseNumber: 1, createdAt: 30),
        ),
        throwsA(anything),
      );
      expect(
        await database.cardioDao.getGuidedPhases(templateId),
        hasLength(2),
      );
      expect(
        (await database.cardioDao.getGuidedPhases(
          templateId,
        )).map((phase) => phase.phaseNumber),
        [1, 2],
      );

      expect(await database.cardioDao.softDeleteGuidedPhase(firstId, 11), 1);
      final replacementId = newUuidV4();
      await database.cardioDao.addGuidedPhase(
        _phase(
          id: replacementId,
          templateId: templateId,
          phaseNumber: 1,
          createdAt: 30,
        ),
      );
      await expectLater(
        database.cardioDao.restoreGuidedPhase(firstId, 12),
        throwsA(anything),
      );
      expect((await database.cardioDao.getGuidedPhase(firstId))!.deletedAt, 11);
      final replacement = (await database.cardioDao.getGuidedPhase(
        replacementId,
      ))!;
      expect(
        await database.cardioDao.updateGuidedPhase(
          replacement.copyWith(targetSpeedKph: const Value(7.5), updatedAt: 31),
        ),
        isTrue,
      );

      await database.customStatement(
        'DELETE FROM cardio_guided_templates WHERE id = ?',
        [templateId],
      );
      expect(
        await database
            .customSelect(
              'SELECT id FROM cardio_guided_phases WHERE template_id = ?',
              variables: [Variable.withString(templateId)],
            )
            .get(),
        isEmpty,
      );
    },
  );
}

AppProfilesCompanion _profile() => AppProfilesCompanion.insert(
  singletonKey: 1,
  displayName: 'LIFTRIQ User',
  preferredLanguage: 'en',
  preferredWeightUnit: 'kg',
  preferredDistanceUnit: 'km',
  createdAt: 1,
  updatedAt: 1,
);

CardioGuidedTemplatesCompanion _template({
  String? id,
  required String profileId,
  required String name,
  required int createdAt,
}) => CardioGuidedTemplatesCompanion.insert(
  id: Value(id ?? newUuidV4()),
  profileId: profileId,
  name: name,
  activityType: 'treadmill',
  description: const Value(null),
  configurationVersion: 1,
  createdAt: createdAt,
  updatedAt: createdAt,
  deletedAt: const Value(null),
);

CardioGuidedPhasesCompanion _phase({
  String? id,
  required String templateId,
  required int phaseNumber,
  required int createdAt,
}) => CardioGuidedPhasesCompanion.insert(
  id: Value(id ?? newUuidV4()),
  templateId: templateId,
  phaseNumber: phaseNumber,
  phaseType: 'work',
  durationMs: const Value(30000),
  distanceM: const Value(null),
  targetSpeedKph: const Value(6.5),
  targetInclinePercent: const Value(1),
  targetHeartRateBpm: const Value(null),
  createdAt: createdAt,
  updatedAt: createdAt,
  deletedAt: const Value(null),
);
