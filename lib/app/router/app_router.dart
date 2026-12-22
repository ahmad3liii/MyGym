import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/components/future_feature_body.dart';
import '../../core/design_system/components/future_state.dart';
import '../../core/design_system/components/brand_wordmark.dart';
import '../../core/design_system/tokens/brand_tokens.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/settings_about/presentation/about_screen.dart';
import '../../l10n/app_localizations.dart';

abstract final class LiftriqRouter {
  static GoRouter create({String initialLocation = '/'}) {
    return GoRouter(
      initialLocation: initialLocation,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return _NavigationShell(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (context, state) => const HomeScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/workouts',
                  builder: (context, state) => FutureFeatureBody(
                    title: AppLocalizations.of(context).workouts,
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/programs',
                  builder: (context, state) => FutureFeatureBody(
                    title: AppLocalizations.of(context).programs,
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/progress',
                  builder: (context, state) => FutureFeatureBody(
                    title: AppLocalizations.of(context).progress,
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  builder: (context, state) => const ProfileScreen(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/exercise-library',
          builder: (context, state) =>
              FutureState(title: AppLocalizations.of(context).exerciseLibrary),
        ),
        GoRoute(
          path: '/timers',
          builder: (context, state) => FutureState(
            title: AppLocalizations.of(context).timersAndCalculators,
          ),
        ),
        GoRoute(
          path: '/treadmill',
          builder: (context, state) =>
              FutureState(title: AppLocalizations.of(context).treadmill),
        ),
        GoRoute(
          path: '/nutrition',
          builder: (context, state) => FutureState(
            title: AppLocalizations.of(context).nutritionHydration,
          ),
        ),
        GoRoute(
          path: '/body-tracking',
          builder: (context, state) =>
              FutureState(title: AppLocalizations.of(context).bodyTracking),
        ),
        GoRoute(
          path: '/progress-photos',
          builder: (context, state) =>
              FutureState(title: AppLocalizations.of(context).progressPhotos),
        ),
        GoRoute(
          path: '/backup',
          builder: (context, state) =>
              FutureState(title: AppLocalizations.of(context).backupRestore),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) =>
              FutureState(title: AppLocalizations.of(context).settings),
        ),
        GoRoute(
          path: '/about',
          builder: (context, state) => const AboutScreen(),
        ),
      ],
      errorBuilder: (context, state) => _UnknownRoutePage(state: state),
    );
  }
}

class _NavigationShell extends StatelessWidget {
  const _NavigationShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final index = navigationShell.currentIndex;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              BrandTokens.logoIconPath,
              width: 32,
              height: 32,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const BrandWordmark(fontSize: 20),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: navigationShell.goBranch,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.fitness_center_outlined),
            selectedIcon: const Icon(Icons.fitness_center),
            label: l10n.workouts,
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month),
            label: l10n.programs,
          ),
          NavigationDestination(
            icon: const Icon(Icons.show_chart_outlined),
            selectedIcon: const Icon(Icons.show_chart),
            label: l10n.progress,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: l10n.profile,
          ),
        ],
      ),
      body: navigationShell,
    );
  }
}

class _UnknownRoutePage extends StatelessWidget {
  const _UnknownRoutePage({required this.state});

  final GoRouterState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.unknownPage)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.unknownPageMessage, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/'),
                child: Text(l10n.backToHome),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
