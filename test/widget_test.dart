import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liftriq/app/app.dart';
import 'package:liftriq/app/localization/locale_cubit.dart';
import 'package:liftriq/app/router/app_router.dart';
import 'package:liftriq/core/design_system/theme/app_theme.dart';
import 'package:liftriq/core/design_system/tokens/app_colors.dart';
import 'package:liftriq/core/design_system/components/brand_wordmark.dart';
import 'package:liftriq/features/settings_about/presentation/about_screen.dart';
import 'package:liftriq/l10n/app_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  testWidgets('main route renders navigation shell', (tester) async {
    await tester.pumpWidget(_TestApp());
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('unknown route displays recovery action', (tester) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => LocaleCubit(),
        child: MaterialApp.router(
          theme: LiftriqTheme.dark,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: LiftriqRouter.create(initialLocation: '/missing'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
    expect(find.text('Back to Home'), findsOneWidget);
  });

  testWidgets('Arabic locale enables RTL', (tester) async {
    final localeCubit = LocaleCubit()..setArabic();
    await tester.pumpWidget(
      BlocProvider.value(
        value: localeCubit,
        child: MaterialApp.router(
          theme: LiftriqTheme.dark,
          locale: localeCubit.state,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: LiftriqRouter.create(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.byType(NavigationBar))),
      TextDirection.rtl,
    );
  });

  test('dark theme uses approved palette', () {
    final theme = LiftriqTheme.dark;
    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, AppColors.primary);
    expect(AppColors.primary, const Color(0xFF38D6C4));
    expect(AppColors.positive, const Color(0xFFC2EF70));
    expect(AppColors.highlight, const Color(0xFFFFB86B));
  });

  testWidgets('About uses package version and developer URL', (tester) async {
    Uri? tappedUri;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: AboutScreen(
          packageInfo: PackageInfo(
            appName: 'LIFTRIQ',
            packageName: 'liftriq',
            version: '1.2.3',
            buildNumber: '7',
          ),
          onDeveloperTap: (uri) async {
            tappedUri = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LIFTRIQ'), findsOneWidget);
    expect(find.byType(BrandWordmark), findsOneWidget);
    expect(find.text('Train Smart. Progress More.'), findsOneWidget);
    expect(find.text('Version: 1.2.3'), findsOneWidget);
    await tester.tap(find.text('Developed by Ahmad Zian Ali'));
    await tester.pump();
    expect(tappedUri.toString(), 'https://lnk.bio/ahmad3liii');
  });
}

class _TestApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LocaleCubit(),
      child: const LiftriqApp(),
    );
  }
}
