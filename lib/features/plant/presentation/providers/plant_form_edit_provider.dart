import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart';
import 'package:commonplant_frontend/features/plant/plant_repository_provider.dart';
import 'package:commonplant_frontend/features/plant/presentation/providers/plant_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:commonplant_frontend/features/plant/domain/entities/plant_detail.dart'
    show PlantEditInfo;

const String plantFormDefaultEditName = '몬테';

final plantFormEditInfoProvider = Provider.autoDispose
    .family<AsyncValue<PlantEditInfo?>, String>((ref, plantId) {
      if (!ref.watch(useRemoteApiProvider)) {
        final plant = ref.watch(
          plantListProvider.select(
            (plants) =>
                plants.where((plant) => plant.id == plantId).firstOrNull,
          ),
        );
        return AsyncData(
          PlantEditInfo(
            name: plant?.name ?? plantFormDefaultEditName,
            wateringCycleDays: plant?.wateringCycleDays,
          ),
        );
      }

      return ref
          .watch(remotePlantEditInfoProvider(plantId))
          .whenData((info) => info.name.trim().isEmpty ? null : info)
          .unwrapPrevious();
    });

final remotePlantEditInfoProvider =
    FutureProvider.family<PlantEditInfo, String>((ref, plantId) {
      requireUserDataSession(ref);
      return ref
          .watch(plantRepositoryProvider)
          .fetchPlantEditInfo(plantId: plantId);
    }, retry: (retryCount, error) => null);
