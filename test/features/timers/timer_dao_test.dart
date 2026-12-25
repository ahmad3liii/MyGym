import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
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
    'timer preset and run CRUD preserve configuration and history',
    () async {
      final presetId = newUuidV4();
      await database.timerDao.createTimerPreset(
        _preset(
          id: presetId,
          profileId: profileId,
          name: 'Intervals',
          configurationJson: '{"work":30,"rest":10}',
          createdAt: 10,
        ),
      );
      final workoutSessionId = await database.workoutDao.startSession(
        profileId: profileId,
        startedAt: 1,
      );
      final runId = newUuidV4();
      await database.timerDao.createTimerRun(
        _run(
          id: runId,
          profileId: profileId,
          presetId: presetId,
          workoutSessionId: workoutSessionId,
          startedAt: 20,
        ),
      );
      final standaloneId = newUuidV4();
      await database.timerDao.createTimerRun(
        _run(
          id: standaloneId,
          profileId: profileId,
          startedAt: 30,
          configurationJson: '{ "cycles": 2 }',
        ),
      );

      final run = (await database.timerDao.getTimerRun(runId))!;
      expect(run.elapsedMs, 0);
      expect(run.configurationJson, '{"work":30,"rest":10}');
      expect(run.configurationVersion, 2);
      expect(run.presetId, presetId);
      expect(run.workoutSessionId, workoutSessionId);
      expect(
        (await database.timerDao.getTimerRunsForProfile(
          profileId,
        )).map((row) => row.id),
        [standaloneId, runId],
      );
      expect(
        (await database.timerDao.getTimerPreset(presetId))!.configurationJson,
        '{"work":30,"rest":10}',
      );
      expect(
        (await database.timerDao.getTimerPresetsForProfile(
          profileId,
        )).single.id,
        presetId,
      );
      final preset = (await database.timerDao.getTimerPreset(presetId))!;
      expect(
        await database.timerDao.updateTimerPreset(
          preset.copyWith(name: 'Updated intervals', updatedAt: 11),
        ),
        isTrue,
      );

      await expectLater(
        database.timerDao.createTimerRun(
          _run(profileId: profileId, presetId: newUuidV4(), startedAt: 40),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.timerDao.createTimerRun(
          _run(
            profileId: profileId,
            workoutSessionId: newUuidV4(),
            startedAt: 40,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.timerDao.createTimerPreset(
          _preset(
            profileId: newUuidV4(),
            name: 'Invalid profile',
            configurationJson: '{}',
            createdAt: 40,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database
            .into(database.timerPresets)
            .insert(
              _preset(
                profileId: newUuidV4(),
                name: 'Foreign-key failure',
                configurationJson: '{}',
                createdAt: 40,
              ),
            ),
        throwsA(anything),
      );
      expect(
        await database.timerDao.getTimerRunsForProfile(profileId),
        hasLength(2),
      );

      final updatedRun = run.copyWith(
        elapsedMs: 50,
        endedAt: const Value(70),
        updatedAt: 70,
      );
      expect(await database.timerDao.updateTimerRun(updatedRun), isTrue);
      expect(await database.timerDao.softDeleteTimerPreset(presetId, 71), 1);
      expect(
        await database.timerDao.getTimerPresetsForProfile(profileId),
        isEmpty,
      );
      expect(await database.timerDao.restoreTimerPreset(presetId, 72), 1);
      expect(await database.timerDao.softDeleteTimerRun(runId, 73), 1);
      expect(
        await database.timerDao.getTimerRunsForProfile(profileId),
        hasLength(1),
      );
      expect(await database.timerDao.restoreTimerRun(runId, 74), 1);

      await database.customStatement('DELETE FROM timer_presets WHERE id = ?', [
        presetId,
      ]);
      await database.customStatement(
        'DELETE FROM workout_sessions WHERE id = ?',
        [workoutSessionId],
      );
      final preservedRun = (await database.timerDao.getTimerRun(runId))!;
      expect(preservedRun.presetId, isNull);
      expect(preservedRun.workoutSessionId, isNull);
      await expectLater(
        database.customStatement('DELETE FROM app_profile WHERE id = ?', [
          profileId,
        ]),
        throwsA(anything),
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

TimerPresetsCompanion _preset({
  String? id,
  required String profileId,
  required String name,
  required String configurationJson,
  required int createdAt,
}) => TimerPresetsCompanion.insert(
  id: Value(id ?? newUuidV4()),
  profileId: profileId,
  name: name,
  timerType: 'interval',
  configurationJson: configurationJson,
  configurationVersion: 2,
  createdAt: createdAt,
  updatedAt: createdAt,
  deletedAt: const Value(null),
);

TimerRunsCompanion _run({
  String? id,
  required String profileId,
  String? presetId,
  String? workoutSessionId,
  required int startedAt,
  String configurationJson = '{"work":30,"rest":10}',
}) => TimerRunsCompanion.insert(
  id: Value(id ?? newUuidV4()),
  profileId: profileId,
  presetId: Value(presetId),
  workoutSessionId: Value(workoutSessionId),
  timerType: 'interval',
  startedAt: startedAt,
  configurationJson: configurationJson,
  configurationVersion: 2,
  status: 'running',
  createdAt: startedAt,
  updatedAt: startedAt,
  deletedAt: const Value(null),
);
