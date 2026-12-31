import 'package:commonplant_frontend/core/assets/app_image_assets.dart';
import 'package:commonplant_frontend/core/config/app_environment.dart';
import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/features/memo/domain/entities/plant_memo.dart';
import 'package:commonplant_frontend/features/memo/memo_repository_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final memoListProvider =
    NotifierProvider<MemoListNotifier, Map<String, List<MemoItem>>>(
      MemoListNotifier.new,
    );

final memoItemsProvider = Provider.family<List<MemoItem>, String>((
  ref,
  plantId,
) {
  return ref.watch(
    memoListProvider.select(
      (memosByPlant) => memosByPlant[plantId] ?? const <MemoItem>[],
    ),
  );
});

class MemoItem {
  const MemoItem({
    required this.id,
    required this.author,
    required this.content,
    required this.dateLabel,
    this.createdAt,
    this.avatarAsset,
    this.imageAsset,
    this.imageAlignment = Alignment.center,
    this.mine = true,
    this.imageUrl,
    this.avatarUrl,
    this.imageKey,
  });

  final String id;
  final String author;
  final String content;
  final String dateLabel;
  final DateTime? createdAt;

  bool get hasPhoto =>
      imageAsset != null || imageUrl != null || imageKey != null;

  String get monthLabel {
    final date = createdAt;
    return date == null ? '날짜 정보 없음' : '${date.year}년 ${date.month}월';
  }

  String get writtenDateLabel {
    final date = createdAt;
    if (date == null) return '날짜 정보 없음';
    return '작성일 ${_formatDate(date)}';
  }

  static String _formatDate(DateTime date) =>
      date.toIso8601String().substring(0, 10).replaceAll('-', '.');

  final String? avatarAsset;
  final String? imageAsset;
  final Alignment imageAlignment;
  final bool mine;
  final String? imageUrl;
  final String? avatarUrl;
  final String? imageKey;

  factory MemoItem.fromMemo(PlantMemo item) {
    return MemoItem(
      id: item.id,
      author: item.author,
      content: item.content,
      dateLabel: _formatDate(item.createdAt),
      createdAt: item.createdAt,
      mine: item.mine,
      imageKey: item.imageKey,
      imageUrl: item.imageUrl,
      avatarUrl: item.avatarUrl,
    );
  }
}

class MemoListNotifier extends Notifier<Map<String, List<MemoItem>>> {
  int _nextId = 1;

  @override
  Map<String, List<MemoItem>> build() {
    if (ref.watch(useRemoteApiProvider)) ref.watch(userDataSessionProvider);
    _nextId = 1;
    return ref.read(useRemoteApiProvider)
        ? const {}
        : {'plant-1': _defaultMemoItems};
  }

  MemoItem addMemo({
    required String plantId,
    required String content,
    bool hasPhoto = false,
  }) {
    final memo = MemoItem(
      id: 'local-memo-${_nextId++}',
      author: '커먼플랜트',
      content: content,
      dateLabel: '오늘',
      createdAt: DateTime.now(),
      avatarAsset: AppImageAssets.profileSetupSampleAvatar,
      imageAsset: hasPhoto ? AppImageAssets.placeDetailMonstera : null,
    );
    final currentMemos = state[plantId] ?? const <MemoItem>[];

    state = {
      ...state,
      plantId: [memo, ...currentMemos],
    };

    return memo;
  }

  void updateMemo({
    required String plantId,
    required String memoId,
    required String content,
    required bool hasPhoto,
  }) {
    final items = state[plantId] ?? const <MemoItem>[];
    if (!items.any((memo) => memo.id == memoId && memo.mine)) {
      throw StateError('수정할 메모가 없습니다.');
    }
    state = {
      ...state,
      plantId: [
        for (final memo in items)
          if (memo.id == memoId)
            MemoItem(
              id: memo.id,
              author: memo.author,
              dateLabel: memo.dateLabel,
              createdAt: memo.createdAt,
              content: content,
              avatarAsset: memo.avatarAsset,
              imageAsset: hasPhoto
                  ? memo.imageAsset ?? AppImageAssets.placeDetailMonstera
                  : null,
              imageAlignment: memo.imageAlignment,
            )
          else
            memo,
      ],
    };
  }

  void deleteMemo({required String plantId, required String memoId}) {
    final currentMemos = state[plantId] ?? const <MemoItem>[];

    state = {
      ...state,
      plantId: [
        for (final memo in currentMemos)
          if (memo.id != memoId) memo,
      ],
    };
  }
}

final List<MemoItem> _defaultMemoItems = List.unmodifiable([
  MemoItem(
    id: 'sample-memo-1',
    author: '커먼플랜트',
    content:
        '장마여서 물주는 날짜를 조금 늦춤 하지만 해는 맑구나 몬테랑 함께한 지 벌써 56일이 되었구나 요즘 잎이 갈라지니 채광이 더 드는 곳으로 자리를 옮겨야 할 것 같다.',
    dateLabel: '2022.11.20',
    createdAt: DateTime(2022, 11, 20),
    avatarAsset: AppImageAssets.profileSetupSampleAvatar,
    imageAsset: AppImageAssets.memoListMonstera,
  ),
  MemoItem(
    id: 'sample-memo-2',
    author: '커먼맘',
    content: '오늘은 잎이 조금 시들하구나 커먼아 해결책은?',
    dateLabel: '2022.11.20',
    createdAt: DateTime(2022, 11, 20),
    avatarAsset: AppImageAssets.placeDetailAvatarCommonMom,
  ),
  MemoItem(
    id: 'sample-memo-3',
    author: '커먼맘',
    content:
        '오늘은 잎의 상태가 매우 좋다 커먼아 앱에서 알려준 물주기의 주기가 아주 딱 맞는 것 같구나. 요즘 내가 물 주기 누르는 거 자꾸 깜빡깜빡하니 커먼이 네가 조금 더 신경써주길 바란다.',
    dateLabel: '2022.11.20',
    createdAt: DateTime(2022, 11, 20),
    avatarAsset: AppImageAssets.placeDetailAvatarCommonMom,
    imageAsset: AppImageAssets.memoListMonstera,
    imageAlignment: Alignment.topCenter,
  ),
  MemoItem(
    id: 'sample-memo-4',
    author: '커먼 파파',
    content: '오늘도 맑음',
    dateLabel: '2022.11.20',
    createdAt: DateTime(2022, 11, 20),
  ),
]);

typedef MemoTarget = ({String plantId, String? memoId});

final memoFeedProvider = FutureProvider.autoDispose
    .family<List<MemoItem>, String>((ref, plantId) async {
      if (!ref.watch(useRemoteApiProvider)) {
        return ref.watch(memoItemsProvider(plantId));
      }
      requireUserDataSession(ref);
      final memos = await ref.watch(memoRepositoryProvider).fetchMemos(plantId);
      return List.unmodifiable(memos.map(MemoItem.fromMemo));
    }, retry: (_, _) => null);

final memoEditProvider = FutureProvider.autoDispose
    .family<MemoItem, MemoTarget>((ref, target) async {
      final id = target.memoId!;
      if (!ref.watch(useRemoteApiProvider)) {
        return ref
            .read(memoItemsProvider(target.plantId))
            .firstWhere((memo) => memo.id == id && memo.mine);
      }
      requireUserDataSession(ref);
      final item = await ref
          .watch(memoRepositoryProvider)
          .fetchMemo(target.plantId, id);
      if (!item.mine || item.id != id) {
        throw StateError('본인이 작성한 메모만 수정할 수 있어요.');
      }
      return MemoItem.fromMemo(item);
    }, retry: (_, _) => null);

final recentMemosProvider = FutureProvider.autoDispose
    .family<List<MemoItem>, String>((ref, plantId) async {
      if (!ref.watch(useRemoteApiProvider)) {
        return List.unmodifiable(ref.watch(memoItemsProvider(plantId)).take(3));
      }
      requireUserDataSession(ref);
      final memos = await ref
          .watch(memoRepositoryProvider)
          .fetchRecentMemos(plantId);
      return List.unmodifiable(memos.map(MemoItem.fromMemo));
    }, retry: (_, _) => null);

void invalidateMemos(Ref ref, String plantId) {
  ref.invalidate(memoFeedProvider(plantId));
  ref.invalidate(recentMemosProvider(plantId));
}
