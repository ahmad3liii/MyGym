import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

class LocaleCubit extends Cubit<Locale> {
  LocaleCubit() : super(const Locale('en'));

  void setArabic() => emit(const Locale('ar'));

  void setEnglish() => emit(const Locale('en'));
}
