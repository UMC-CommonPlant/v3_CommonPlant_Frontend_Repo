import 'package:commonplant_frontend/features/login/presentation/providers/profile_setup_state.dart';
import 'package:commonplant_frontend/shared/widgets/common_dialog.dart';
import 'package:flutter/material.dart';

enum SignupAction { retry, leave, keepEditing }

Future<SignupAction?> confirmSignupCancellation(BuildContext context) {
  return _showSignupDialog(
    context,
    title: '회원가입을 중단할까요?',
    message: '지금까지 입력한 정보가 사라져요.',
    secondary: ('계속 작성하기', SignupAction.keepEditing),
    primary: ('가입 중단', SignupAction.leave),
  );
}

Future<SignupAction?> showSignupRecoveryDialog(
  BuildContext context,
  ProfileSetupRecovery recovery, {
  String? errorMessage,
}) {
  return switch (recovery) {
    ProfileSetupRecovery.retry => _showSignupDialog(
      context,
      title: '가입 결과를 확인하지 못했어요',
      message: errorMessage,
      secondary: ('로그인으로 돌아가기', SignupAction.leave),
      primary: ('다시 시도', SignupAction.retry),
    ),
    ProfileSetupRecovery.alreadyRegistered => _showSignupDialog(
      context,
      title: '이미 가입된 계정이에요',
      message: '가입한 계정으로 로그인해 주세요.',
      primary: ('로그인하러 가기', SignupAction.leave),
    ),
    ProfileSetupRecovery.expired => _showSignupDialog(
      context,
      title: '가입 인증 시간이 지났어요.',
      message: '회원가입을 처음부터 다시 시작해 주세요.',
      primary: ('다시 시작하기', SignupAction.leave),
    ),
    ProfileSetupRecovery.invalid => _showSignupDialog(
      context,
      title: '가입 인증을 다시 해 주세요',
      message: '처음에 사용한 소셜 계정을 다시 선택해 주세요.\n입력한 정보는 초기화돼요.',
      primary: ('계정 다시 선택하기', SignupAction.leave),
    ),
  };
}

Future<SignupAction?> _showSignupDialog(
  BuildContext context, {
  required String title,
  required String? message,
  required (String, SignupAction) primary,
  (String, SignupAction)? secondary,
}) {
  // 같은 인증으로 다시 제출할 수 없는 경우 계정 선택 화면으로만 이동한다.
  final dismissible = secondary != null;
  return showCommonDialog<SignupAction>(
    context: context,
    barrierDismissible: dismissible,
    child: PopScope<SignupAction>(
      canPop: dismissible,
      child: Builder(
        builder: (context) {
          void choose(SignupAction action) {
            if (ModalRoute.isCurrentOf(context) == true) {
              Navigator.of(context).pop(action);
            }
          }

          return CommonDialogCard(
            title: title,
            message: message,
            actions: [
              if (secondary case (final label, final action))
                CommonDialogActionButton(
                  label: label,
                  onPressed: () => choose(action),
                ),
              CommonDialogActionButton.confirm(
                label: primary.$1,
                onPressed: () => choose(primary.$2),
              ),
            ],
          );
        },
      ),
    ),
  );
}
