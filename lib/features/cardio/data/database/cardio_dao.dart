import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/uuid.dart';

part 'cardio_dao.g.dart';

@DriftAccessor(tables: [AppProfiles, CardioGuidedTemplates, CardioGuidedPhases])
class CardioDao extends DatabaseAccessor<AppDatabase> with _$CardioDaoMixin {
  CardioDao(super.db);

  Future<int> createGuidedTemplate(CardioGuidedTemplatesCompanion template) =>
      transaction(() async {
        _validateOptionalId(template.id);
        await _requireProfile(template.profileId.value);
        return into(cardioGuidedTemplates).insert(template);
      });

  Future<CardioGuidedTemplate?> getGuidedTemplate(String id) => (select(
    cardioGuidedTemplates,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<CardioGuidedTemplate>> getGuidedTemplatesForProfile(
    String profileId,
  ) =>
      (select(cardioGuidedTemplates)
            ..where(
              (row) => row.profileId.equals(profileId) & row.deletedAt.isNull(),
            )
            ..orderBy([
              (row) => OrderingTerm.desc(row.createdAt),
              (row) => OrderingTerm.asc(row.name),
            ]))
          .get();

  Future<bool> updateGuidedTemplate(CardioGuidedTemplate template) =>
      transaction(() async {
        requireCanonicalUuidV4(template.id, 'id');
        final previous = await (select(
          cardioGuidedTemplates,
        )..where((row) => row.id.equals(template.id))).getSingleOrNull();
        if (previous == null) return false;
        _requireTimestampNotBefore(template.updatedAt, previous.updatedAt);
        await _requireProfile(template.profileId);
        return update(cardioGuidedTemplates).replace(template);
      });

  Future<int> softDeleteGuidedTemplate(String id, int deletedAt) =>
      transaction(() async {
        final template = await _requireActiveTemplate(id);
        _requireTimestampNotBefore(deletedAt, template.updatedAt);
        return (update(
          cardioGuidedTemplates,
        )..where((row) => row.id.equals(id))).write(
          CardioGuidedTemplatesCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreGuidedTemplate(String id, int updatedAt) =>
      transaction(() async {
        requireCanonicalUuidV4(id, 'id');
        final template = await (select(
          cardioGuidedTemplates,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (template == null || template.deletedAt == null) return 0;
        _requireTimestampNotBefore(updatedAt, template.updatedAt);
        await _requireProfile(template.profileId);
        return (update(
          cardioGuidedTemplates,
        )..where((row) => row.id.equals(id))).write(
          CardioGuidedTemplatesCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<int> addGuidedPhase(CardioGuidedPhasesCompanion phase) =>
      transaction(() async {
        _validateOptionalId(phase.id);
        await _requireActiveTemplate(phase.templateId.value);
        return into(cardioGuidedPhases).insert(phase);
      });

  Future<CardioGuidedPhase?> getGuidedPhase(String id) => (select(
    cardioGuidedPhases,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<List<CardioGuidedPhase>> getGuidedPhases(String templateId) async {
    await _requireActiveTemplate(templateId);
    return (select(cardioGuidedPhases)
          ..where(
            (row) => row.templateId.equals(templateId) & row.deletedAt.isNull(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.phaseNumber)]))
        .get();
  }

  Future<bool> updateGuidedPhase(CardioGuidedPhase phase) =>
      transaction(() async {
        requireCanonicalUuidV4(phase.id, 'id');
        final previous = await (select(
          cardioGuidedPhases,
        )..where((row) => row.id.equals(phase.id))).getSingleOrNull();
        if (previous == null) return false;
        _requireTimestampNotBefore(phase.updatedAt, previous.updatedAt);
        await _requireActiveTemplate(phase.templateId);
        return update(cardioGuidedPhases).replace(phase);
      });

  Future<int> softDeleteGuidedPhase(String id, int deletedAt) =>
      transaction(() async {
        final phase = await _requireActivePhase(id);
        _requireTimestampNotBefore(deletedAt, phase.updatedAt);
        return (update(
          cardioGuidedPhases,
        )..where((row) => row.id.equals(id))).write(
          CardioGuidedPhasesCompanion(
            updatedAt: Value(deletedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      });

  Future<int> restoreGuidedPhase(String id, int updatedAt) =>
      transaction(() async {
        requireCanonicalUuidV4(id, 'id');
        final phase = await (select(
          cardioGuidedPhases,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (phase == null || phase.deletedAt == null) return 0;
        _requireTimestampNotBefore(updatedAt, phase.updatedAt);
        await _requireActiveTemplate(phase.templateId);
        return (update(
          cardioGuidedPhases,
        )..where((row) => row.id.equals(id))).write(
          CardioGuidedPhasesCompanion(
            updatedAt: Value(updatedAt),
            deletedAt: const Value(null),
          ),
        );
      });

  Future<void> _requireProfile(String id) async {
    final profile = await (select(
      appProfiles,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (profile == null) throw StateError('Profile $id does not exist.');
  }

  Future<CardioGuidedTemplate> _requireActiveTemplate(String id) async {
    requireCanonicalUuidV4(id, 'templateId');
    final template =
        await (select(cardioGuidedTemplates)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (template == null) {
      throw StateError('Guided template $id does not exist or is deleted.');
    }
    return template;
  }

  Future<CardioGuidedPhase> _requireActivePhase(String id) async {
    requireCanonicalUuidV4(id, 'id');
    final phase =
        await (select(cardioGuidedPhases)
              ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
            .getSingleOrNull();
    if (phase == null) {
      throw StateError('Guided phase $id does not exist or is deleted.');
    }
    await _requireActiveTemplate(phase.templateId);
    return phase;
  }
}

void _validateOptionalId(Value<String> id) {
  if (id.present) requireCanonicalUuidV4(id.value, 'id');
}

void _requireTimestampNotBefore(int timestamp, int previous) {
  if (timestamp < previous) {
    throw ArgumentError.value(
      timestamp,
      'timestamp',
      'Must not precede $previous.',
    );
  }
}
