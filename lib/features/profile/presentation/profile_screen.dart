import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/locale_cubit.dart';
import '../../../core/design_system/components/app_card.dart';
import '../../../core/design_system/components/app_section_header.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../l10n/app_localizations.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeCubit = context.read<LocaleCubit>();
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          AppSectionHeader(title: l10n.language),
          AppCard(
            child: FilledButton(
              onPressed: isArabic
                  ? localeCubit.setEnglish
                  : localeCubit.setArabic,
              child: Text(
                isArabic ? l10n.switchToEnglish : l10n.switchToArabic,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppSectionHeader(title: l10n.secondaryDestinations),
          _DestinationTile(
            label: l10n.exerciseLibrary,
            icon: Icons.fitness_center_outlined,
            onTap: () => context.push('/exercise-library'),
          ),
          _DestinationTile(
            label: l10n.timersAndCalculators,
            icon: Icons.timer_outlined,
            onTap: () => context.push('/timers'),
          ),
          _DestinationTile(
            label: l10n.treadmill,
            icon: Icons.directions_run_outlined,
            onTap: () => context.push('/treadmill'),
          ),
          _DestinationTile(
            label: l10n.nutritionHydration,
            icon: Icons.restaurant_outlined,
            onTap: () => context.push('/nutrition'),
          ),
          _DestinationTile(
            label: l10n.bodyTracking,
            icon: Icons.monitor_weight_outlined,
            onTap: () => context.push('/body-tracking'),
          ),
          _DestinationTile(
            label: l10n.progressPhotos,
            icon: Icons.photo_library_outlined,
            onTap: () => context.push('/progress-photos'),
          ),
          _DestinationTile(
            label: l10n.backupRestore,
            icon: Icons.backup_outlined,
            onTap: () => context.push('/backup'),
          ),
          _DestinationTile(
            label: l10n.settings,
            icon: Icons.settings_outlined,
            onTap: () => context.push('/settings'),
          ),
          _DestinationTile(
            label: l10n.about,
            icon: Icons.info_outline,
            onTap: () => context.push('/about'),
          ),
        ],
      ),
    );
  }
}

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(label)),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
