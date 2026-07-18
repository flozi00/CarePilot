import 'package:flutter/widgets.dart';

import '../../../core/domain/models.dart';

String localizedFoodName(BuildContext context, Food food) => food
    .displayNameForLanguageCode(Localizations.localeOf(context).languageCode);
