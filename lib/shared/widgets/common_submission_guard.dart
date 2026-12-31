import 'package:flutter/material.dart';

/// 제출 중 시스템 뒤로가기와 공용 상단 뒤로가기를 함께 차단한다.
/// 폼의 입력은 유지하고, 직접 라우팅하는 취소 버튼은 화면에서 비활성화한다.
class CommonSubmissionGuard extends InheritedWidget {
  CommonSubmissionGuard({
    super.key,
    required this.isSubmitting,
    required Widget child,
  }) : super(
         child: PopScope(canPop: !isSubmitting, child: child),
       );

  /// 삭제처럼 기존 항목으로 이동하거나 편집하면 안 되는 동안에만 사용한다.
  CommonSubmissionGuard.blocking({
    Key? key,
    required bool isSubmitting,
    required String progressLabel,
    required Widget child,
  }) : this(
         key: key,
         isSubmitting: isSubmitting,
         child: Stack(
           children: [
             ExcludeFocus(
               excluding: isSubmitting,
               child: AbsorbPointer(absorbing: isSubmitting, child: child),
             ),
             if (isSubmitting)
               SafeArea(
                 child: LinearProgressIndicator(semanticsLabel: progressLabel),
               ),
           ],
         ),
       );

  final bool isSubmitting;

  static bool isActiveOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CommonSubmissionGuard>()
          ?.isSubmitting ??
      false;

  @override
  bool updateShouldNotify(CommonSubmissionGuard oldWidget) =>
      isSubmitting != oldWidget.isSubmitting;
}
