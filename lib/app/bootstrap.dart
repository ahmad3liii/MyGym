import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app.dart';
import 'localization/locale_cubit.dart';

class LiftriqBootstrap extends StatelessWidget {
  const LiftriqBootstrap({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LocaleCubit(),
      child: const LiftriqApp(),
    );
  }
}
