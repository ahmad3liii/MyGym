import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/design_system/theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import 'localization/locale_cubit.dart';
import 'router/app_router.dart';

class LiftriqApp extends StatelessWidget {
  const LiftriqApp({super.key});

  @override
  Widget build(BuildContext context) {
    final localeCubit = context.watch<LocaleCubit>();
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: LiftriqTheme.dark,
      locale: localeCubit.state,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: LiftriqRouter.create(),
    );
  }
}
