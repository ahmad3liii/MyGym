import 'package:uuid/uuid.dart';

final _canonicalUuidV4Pattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

String newUuidV4() => const Uuid().v4().toLowerCase();

bool isCanonicalUuidV4(String value) => _canonicalUuidV4Pattern.hasMatch(value);

void requireCanonicalUuidV4(String value, String name) {
  if (!isCanonicalUuidV4(value)) {
    throw ArgumentError.value(value, name, 'Must be a lowercase UUID v4.');
  }
}
