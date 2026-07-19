import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_search_models.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../medication/presentation/add_medication_dialog.dart';
import '../../activity/presentation/add_workout_dialog.dart';
import '../../nutrition/presentation/add_meal_dialog.dart';
import '../../nutrition/presentation/barcode_scanner_screen.dart';
import '../../nutrition/presentation/manual_food_dialog.dart';
import '../../nutrition/presentation/photo_capture_screen.dart';

class CaptureScreen extends ConsumerWidget {
  const CaptureScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            l10n.captureTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          _CaptureTile(
            icon: Icons.edit_note,
            title: l10n.captureMealTitle,
            subtitle: l10n.captureMealSubtitle,
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => AddMealDialog(
                foods: snapshot.foods,
                foodSearchResults: snapshot.foodSearchResults,
                favoriteFoodIds: snapshot.favoriteFoodIds,
                recentFoods: snapshot.recentFoods,
                recentFoodSearchResults: snapshot.recentFoodSearchResults,
                frequentFoodSearchResults:
                    snapshot.frequentFoodSearchResults,
                recentMealSuggestions: snapshot.recentMealSuggestions,
                localFoodSearchResults: ref
                    .read(carePilotControllerProvider.notifier)
                    .searchFoodResults,
              ),
            ),
          ),
          _CaptureTile(
            icon: Icons.qr_code_scanner,
            title: l10n.captureBarcodeTitle,
            subtitle: snapshot.openFoodFactsEnabled
                ? l10n.captureBarcodeOnlineSubtitle
                : l10n.captureBarcodeOfflineSubtitle,
            onTap: () => _scan(context, snapshot, ref),
          ),
          _CaptureTile(
            icon: Icons.document_scanner_outlined,
            title: l10n.captureGlutenAllergenScanTitle,
            subtitle: l10n.captureGlutenAllergenScanSubtitle,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const PhotoCaptureScreen.shoppingGuardLabel(),
              ),
            ),
          ),
          _CaptureTile(
            icon: Icons.receipt_long_outlined,
            title: l10n.captureManualFoodTitle,
            subtitle: l10n.captureManualFoodSubtitle,
            onTap: () => _manualFood(context, snapshot, ref),
          ),
          _CaptureTile(
            icon: Icons.medication_outlined,
            title: l10n.captureMedicationTitle,
            subtitle: l10n.captureMedicationSubtitle,
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => AddMedicationDialog(
                localSubstanceSearch: ref
                    .read(carePilotControllerProvider.notifier)
                    .searchSubstances,
              ),
            ),
          ),
          _CaptureTile(
            icon: Icons.fitness_center,
            title: l10n.captureWorkoutTitle,
            subtitle: l10n.captureWorkoutSubtitle,
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => const AddWorkoutDialog(),
            ),
          ),
          if (snapshot.meals.isNotEmpty)
            _CaptureTile(
              icon: Icons.content_copy,
              title: l10n.captureCopyLastMealTitle,
              subtitle: l10n.captureCopyLastMealSubtitle(
                snapshot.meals.first.items.length,
              ),
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => AddMealDialog(
                  foods: snapshot.foods,
                  foodSearchResults: snapshot.foodSearchResults,
                  favoriteFoodIds: snapshot.favoriteFoodIds,
                  recentFoods: snapshot.recentFoods,
                  recentFoodSearchResults: snapshot.recentFoodSearchResults,
                  frequentFoodSearchResults:
                      snapshot.frequentFoodSearchResults,
                  recentMealSuggestions: snapshot.recentMealSuggestions,
                  initialItems: snapshot.meals.first.items,
                  localFoodSearchResults: ref
                      .read(carePilotControllerProvider.notifier)
                      .searchFoodResults,
                ),
              ),
            ),
          _CaptureTile(
            icon: Icons.camera_alt_outlined,
            title: l10n.capturePhotoTitle,
            subtitle: l10n.capturePhotoSubtitle,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => PhotoCaptureScreen(
                  foods: snapshot.foods,
                  foodSearchResults: snapshot.foodSearchResults,
                  favoriteFoodIds: snapshot.favoriteFoodIds,
                  recentFoods: snapshot.recentFoods,
                  recentFoodSearchResults: snapshot.recentFoodSearchResults,
                  frequentFoodSearchResults:
                      snapshot.frequentFoodSearchResults,
                  recentMealSuggestions: snapshot.recentMealSuggestions,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _scan(
    BuildContext context,
    AppSnapshot snapshot,
    WidgetRef ref,
  ) async {
    final food = await Navigator.push<Food>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (food != null && context.mounted) {
      final foodSearchResult = await _findFoodSearchResult(ref, food);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AddMealDialog(
          foods: [...snapshot.foods, food],
          foodSearchResults: snapshot.foodSearchResults,
          favoriteFoodIds: snapshot.favoriteFoodIds,
          recentFoods: snapshot.recentFoods,
          recentFoodSearchResults: snapshot.recentFoodSearchResults,
          frequentFoodSearchResults: snapshot.frequentFoodSearchResults,
          recentMealSuggestions: snapshot.recentMealSuggestions,
          initialFood: food,
          initialFoodSearchResult: foodSearchResult,
          localFoodSearchResults: ref
              .read(carePilotControllerProvider.notifier)
              .searchFoodResults,
        ),
      );
    }
  }

  Future<void> _manualFood(
    BuildContext context,
    AppSnapshot snapshot,
    WidgetRef ref,
  ) async {
    final food = await showDialog<Food>(
      context: context,
      builder: (_) => const ManualFoodDialog(),
    );
    if (food != null && context.mounted) {
      final foodSearchResult = await _findFoodSearchResult(ref, food);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AddMealDialog(
          foods: [...snapshot.foods, food],
          foodSearchResults: snapshot.foodSearchResults,
          favoriteFoodIds: snapshot.favoriteFoodIds,
          recentFoods: snapshot.recentFoods,
          recentFoodSearchResults: snapshot.recentFoodSearchResults,
          frequentFoodSearchResults: snapshot.frequentFoodSearchResults,
          recentMealSuggestions: snapshot.recentMealSuggestions,
          initialFood: food,
          initialFoodSearchResult: foodSearchResult,
          localFoodSearchResults: ref
              .read(carePilotControllerProvider.notifier)
              .searchFoodResults,
        ),
      );
    }
  }

  Future<FoodSearchResult?> _findFoodSearchResult(
    WidgetRef ref,
    Food food,
  ) async {
    try {
      return await ref
          .read(carePilotControllerProvider.notifier)
          .findFoodSearchResultById(food.id);
    } on Object {
      // This is only a convenience suggestion. The existing capture flow must
      // remain usable if a local preference lookup cannot be completed.
      return null;
    }
  }
}

class _CaptureTile extends StatelessWidget {
  const _CaptureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: CircleAvatar(child: Icon(icon)),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    ),
  );
}
