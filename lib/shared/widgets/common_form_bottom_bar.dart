import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// 폼의 고정 버튼을 [Scaffold.bottomNavigationBar]에 배치해 안내와 분리한다.
class CommonFormBottomBar extends StatelessWidget {
  const CommonFormBottomBar({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.x20,
      AppSpacing.x8,
      AppSpacing.x20,
      AppSpacing.x16,
    ),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    // Scaffold는 본문만 키보드 위로 줄인다. 하단 바는 키보드와 안전 여백 중
    // 큰 값만 확보해 키보드가 열려 있어도 같은 버튼을 바로 누를 수 있게 한다.
    return SafeArea(
      top: false,
      minimum: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Padding(padding: padding, child: child),
    );
  }
}
