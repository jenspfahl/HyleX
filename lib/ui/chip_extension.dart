
import 'dart:ui';

import '../model/chip.dart';
import 'theme.dart';

extension ChipColor on GameChip {
  Color get color => ChipColors.byIndex(id);
}

