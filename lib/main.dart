import 'dart:async';

import 'package:flutter/material.dart';

import 'app/bootstrap.dart';
import 'core/database/app_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = AppDatabase();
  await database.initialize();
  runApp(_DatabaseLifetime(database: database));
}

class _DatabaseLifetime extends StatefulWidget {
  const _DatabaseLifetime({required this.database});

  final AppDatabase database;

  @override
  State<_DatabaseLifetime> createState() => _DatabaseLifetimeState();
}

class _DatabaseLifetimeState extends State<_DatabaseLifetime> {
  @override
  Widget build(BuildContext context) => const LiftriqBootstrap();

  @override
  void dispose() {
    unawaited(widget.database.close());
    super.dispose();
  }
}
