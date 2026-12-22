import 'package:flutter/material.dart';

import '../tokens/app_spacing.dart';

class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
