import 'dart:typed_data';

import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/features/place/domain/entities/place_summary.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_detail_remote_provider.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_list_provider.dart'
    show placeListProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String placeFormDefaultEditName = '스윗 홈_ 거실';

class PlaceFormEditInfo {
  const PlaceFormEditInfo({
    required this.id,
    required this.name,
    this.address,
    this.imageUrl,
    this.localImageBytes,
  });

  factory PlaceFormEditInfo.fromSummary(PlaceSummary summary) {
    return PlaceFormEditInfo(
      id: summary.id,
      name: summary.name,
      address: summary.address,
      imageUrl: summary.imageUrl,
      localImageBytes: summary.localImageBytes,
    );
  }

  final String id;
  final String name;
  final String? address;
  final String? imageUrl;
  final Uint8List? localImageBytes;
}

final placeFormEditInfoProvider = Provider.autoDispose
    .family<AsyncValue<PlaceFormEditInfo?>, String>((ref, placeId) {
      if (!ref.watch(useRemoteApiProvider)) {
        final place = ref.watch(
          placeListProvider.select(
            (places) =>
                places.where((place) => place.id == placeId).firstOrNull,
          ),
        );
        return AsyncData(
          place == null
              ? PlaceFormEditInfo(id: placeId, name: placeFormDefaultEditName)
              : PlaceFormEditInfo.fromSummary(place),
        );
      }

      return ref
          .watch(placeSummaryProvider(placeId))
          .whenData(
            (summary) => summary.name.trim().isEmpty
                ? null
                : PlaceFormEditInfo.fromSummary(summary),
          )
          .unwrapPrevious();
    });
