import 'package:commonplant_frontend/core/network/user_data_session.dart';
import 'package:commonplant_frontend/core/theme/app_motion.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/features/place/presentation/providers/place_plant_list_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

typedef _Order = ({(UserDataSession, String, String) scope, List<String> ids});

/// 카드 높이는 글자 크기와 내용에 따라 달라진다. 정렬 직전의 실제 위치에서
/// 새 순서로 이동하고, 필터에 드나드는 행은 위 여백과 함께 접고 펼친다.
class PlacePlantCardList extends StatefulWidget {
  const PlacePlantCardList({
    super.key,
    required this.placeId,
    required this.session,
    required this.overview,
    required this.rows,
    required this.itemBuilder,
  });

  final String placeId;
  final UserDataSession session;
  final PlacePlantOverview overview;
  final List<PlacePlantRow> rows;
  final Widget Function(PlacePlantRow row) itemBuilder;

  @override
  State<PlacePlantCardList> createState() => _PlacePlantCardListState();
}

class _PlacePlantCardListState extends State<PlacePlantCardList>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          _slots.any((slot) => slot.leaving)) {
        setState(() => _slots.removeWhere((slot) => slot.leaving));
      }
    });

  List<_RowSlot> _slots = [];
  _Order? _order;
  Duration _duration = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _duration = AppMotion.durationOf(context, AppMotion.fast);
    if (_duration == Duration.zero && _controller.isAnimating) {
      _controller.stop();
      _slots.removeWhere((slot) => slot.leaving);
      _controller.value = 1;
    }
    _update();
  }

  @override
  void didUpdateWidget(PlacePlantCardList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  void _update() {
    final scope = (widget.session, widget.placeId, widget.overview.today);
    final ids = [for (final row in widget.rows) row.plant.id];
    if (_order?.scope == scope && listEquals(_order?.ids, ids)) return;
    // 상세 재조회가 목록을 교체할 수 있다. 이전 카드의 사진과 내용은 보관하지 않는다.
    final storage = PageStorage.maybeOf(context);
    final before =
        _order ??
        storage?.readState(context, identifier: PlacePlantCardList) as _Order?;
    _order = (scope: scope, ids: ids);
    storage?.writeState(context, _order, identifier: PlacePlantCardList);
    final available = {for (final row in widget.overview.rows) row.plant.id};
    if (_duration == Duration.zero ||
        before == null ||
        before.scope != scope ||
        listEquals(before.ids, ids)) {
      _controller.stop();
      final retained = {
        if (before?.scope == scope)
          for (final slot in _slots) slot.id: slot,
      };
      _slots = [
        for (final (index, id) in ids.indexed)
          (retained[id] ?? _RowSlot(id, index))..retarget(index, 1),
      ];
      _controller.value = 1;
      return;
    }
    if (_slots.isEmpty && before.ids.isNotEmpty) {
      _slots = [
        for (final (i, id) in before.ids.indexed)
          if (available.contains(id)) _RowSlot(id, i),
      ];
    }
    final progress = AppMotion.standardCurve.transform(_controller.value);
    final previous = {for (final slot in _slots) slot.id: slot};
    final active = <_RowSlot>[
      for (final (index, id) in ids.indexed)
        previous.remove(id) ?? _RowSlot(id, index, entering: true),
    ];
    // 같은 ID가 전환 중 다시 들어오면 기존 카드를 이어 사용한다.
    final next = <_RowSlot>[];
    var cursor = 0;
    for (final slot in _slots) {
      if (previous.containsKey(slot.id) && available.contains(slot.id)) {
        next.add(slot);
      } else if (cursor < active.length) {
        next.add(active[cursor++]);
      }
    }
    next.addAll(active.skip(cursor));
    final indices = {for (final (index, id) in ids.indexed) id: index};
    double top = 0;
    for (final slot in next) {
      slot.retarget(indices[slot.id], progress);
      top += slot.startGap;
      final box = slot.key.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        final position = box.localToGlobal(
          Offset.zero,
          ancestor: context.findRenderObject(),
        );
        slot.offset = position.dy - top;
        top += box.size.height * slot.startSize;
      }
    }
    _slots = next;
    _controller.duration = _duration;
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final rows = {for (final row in widget.overview.rows) row.plant.id: row};
    return Column(
      children: [
        for (final slot in _slots)
          if (rows[slot.id] case final row?)
            AnimatedBuilder(
              key: ObjectKey(slot),
              animation: _controller,
              child: SizedBox(key: slot.key, child: widget.itemBuilder(row)),
              builder: (context, child) {
                final progress = AppMotion.standardCurve.transform(
                  _controller.value,
                );
                final size = slot.sizeAt(progress);
                return Padding(
                  padding: EdgeInsets.only(top: slot.gapAt(progress)),
                  child: Transform.translate(
                    offset: Offset(0, slot.offset * (1 - progress)),
                    child: IgnorePointer(
                      ignoring: _controller.isAnimating,
                      child: ExcludeSemantics(
                        excluding: slot.leaving,
                        child: size == 1
                            ? child
                            : ClipRect(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  heightFactor: size,
                                  child: child,
                                ),
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _RowSlot {
  _RowSlot(this.id, this.index, {bool entering = false})
    : startSize = entering ? 0 : 1,
      startGap = entering || index == 0 ? 0 : AppSpacing.x16;

  final String id;
  final key = GlobalKey();
  int? index;
  double startSize;
  double startGap;
  double offset = 0;

  bool get leaving => index == null;
  double sizeAt(double t) => startSize * (1 - t) + (leaving ? 0 : t);
  double gapAt(double t) =>
      startGap * (1 - t) + (leaving || index == 0 ? 0 : AppSpacing.x16 * t);

  void retarget(int? nextIndex, double progress) {
    startSize = sizeAt(progress);
    startGap = gapAt(progress);
    index = nextIndex;
    offset = 0;
  }
}
