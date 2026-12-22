import 'package:flutter/material.dart';

import '../../../core/design_system/components/future_feature_body.dart';
import '../../../l10n/app_localizations.dart';

class WorkoutPlaceholderScreen extends StatelessWidget {
  const WorkoutPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureFeatureBody(title: AppLocalizations.of(context).workouts);
  }
}
