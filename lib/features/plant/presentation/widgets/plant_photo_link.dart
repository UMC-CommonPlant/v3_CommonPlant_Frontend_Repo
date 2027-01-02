import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_radius.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 식물 ID가 중복되더라도 실제로 탭한 카드에서만 사진을 연결한다.
class PlantPhotoSource extends ConsumerStatefulWidget {
  const PlantPhotoSource({
    super.key,
    required this.plantId,
    required this.placeId,
    required this.image,
    required this.builder,
  });

  final String plantId;
  final String? placeId;
  final ImageProvider<Object>? image;
  final Widget Function(BuildContext, WidgetRef, PlantPhotoLink?) builder;

  @override
  ConsumerState<PlantPhotoSource> createState() => _PlantPhotoSourceState();
}

class _PlantPhotoSourceState extends ConsumerState<PlantPhotoSource> {
  final _source = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    // 로컬 샘플은 상세와 서로 다른 자산·크롭을 사용한다.
    if (image is! NetworkImage || MediaQuery.disableAnimationsOf(context)) {
      return widget.builder(context, ref, null);
    }
    final link = PlantPhotoLink._(
      source: _source,
      image: image,
      plantId: widget.plantId,
      placeId: widget.placeId,
      session: ref.watch(userDataSessionProvider),
    );
    return widget.builder(context, ref, link);
  }
}

/// 사진과 세션은 현재 내비게이션에서만 사용하고 주소와 복원 데이터에는 남기지 않는다.
class PlantPhotoLink {
  PlantPhotoLink._({
    required GlobalKey source,
    required this.image,
    required this.plantId,
    required this.placeId,
    required this.session,
  }) : _source = source;

  final GlobalKey _source;
  final NetworkImage image;
  final String plantId;
  final String? placeId;
  final UserDataSession session;

  Object get _tag => (_source, plantId, placeId, image, session);

  PlantPhotoLink? get ready {
    final hero = _source.currentWidget;
    return hero is Hero && hero.tag == _tag ? this : null;
  }

  Object? toJson() => null;

  Widget thumbnail(Widget child) => _hero(_source, child);

  // 재조회 중인 미리보기에서 상세 사진으로 교체될 때도 비행 중인 Hero를 유지한다.
  Widget destination(BuildContext context, Widget child) =>
      _hero(_DetailPhotoKey(ModalRoute.of(context)!), child);

  Hero _hero(Key key, Widget child) => Hero(
    key: key,
    tag: _tag,
    transitionOnUserGestures: true,
    flightShuttleBuilder: (_, _, _, _, _) => Consumer(
      builder: (context, ref, _) {
        if (!identical(ref.watch(userDataSessionProvider), session) ||
            MediaQuery.disableAnimationsOf(context)) {
          return const SizedBox.shrink();
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          child: Image(
            image: image,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
      },
    ),
    child: child,
  );
}

class _DetailPhotoKey extends GlobalObjectKey {
  const _DetailPhotoKey(super.value);
}
