import 'dart:math' as math;

import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/core/theme/app_sizes.dart';
import 'package:commonplant_frontend/core/theme/app_spacing.dart';
import 'package:commonplant_frontend/features/login/presentation/widgets/profile_agreement_row.dart';
import 'package:commonplant_frontend/features/login/presentation/widgets/profile_avatar.dart';
import 'package:commonplant_frontend/features/login/presentation/widgets/profile_complete_button.dart';
import 'package:commonplant_frontend/features/login/presentation/widgets/profile_nickname_field.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_bottom_bar.dart';
import 'package:flutter/material.dart';

const double _figmaFrameWidth = 375;
const double _figmaFrameHeight = 812;
const double _sheetRearTop = 40;
const double _sheetTop = 50;
const double _sheetRadius = 10;
const double _backButtonTop = 63;
const double _profileContentTop = 147;
const double _privacyAgreementTop = 626;
const double _bottomActionsHeight =
    (2 * profileAgreementRowHeight) + AppSpacing.x16 + AppSizes.buttonHeight;

class ProfileSetupLayout extends StatelessWidget {
  const ProfileSetupLayout({
    required this.nickname,
    this.nicknameErrorMessage,
    required this.hasImage,
    this.profileImageUrl,
    this.imageField,
    required this.isAgeConfirmed,
    required this.isTermsAccepted,
    required this.isCompleteEnabled,
    required this.isSubmitting,
    required this.onBack,
    required this.onImagePressed,
    required this.onNicknameChanged,
    required this.onAgeCheckPressed,
    required this.onTermsPressed,
    required this.onTermsViewPressed,
    required this.onComplete,
    super.key,
  });

  final String nickname;
  final String? nicknameErrorMessage;
  final Widget? imageField;
  final bool hasImage;
  final String? profileImageUrl;
  final bool isAgeConfirmed;
  final bool isTermsAccepted;
  final bool isCompleteEnabled;
  final bool isSubmitting;
  final VoidCallback onBack;
  final VoidCallback onImagePressed;
  final ValueChanged<String> onNicknameChanged;
  final VoidCallback? onAgeCheckPressed;
  final VoidCallback? onTermsPressed;
  final VoidCallback? onTermsViewPressed;
  final Future<void> Function() onComplete;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final keyboard = MediaQuery.viewInsetsOf(context).bottom;
        final bottomInset = math.max(
          keyboard,
          MediaQuery.paddingOf(context).bottom,
        );
        final verticalScale =
            ((constraints.maxHeight - keyboard) / _figmaFrameHeight).clamp(
              0.0,
              1.0,
            );
        // 기준 화면의 약관 위치를 유지하고, 높이가 부족하면 하단 여백부터 줄인다.
        final actionsTop =
            _privacyAgreementTop * verticalScale - profileAgreementRowHeight;
        final bottomGap = math.max(
          0.0,
          constraints.maxHeight -
              bottomInset -
              actionsTop -
              _bottomActionsHeight,
        );
        final contentWidth = math.min(
          _figmaFrameWidth - (AppSpacing.x20 * 2),
          math.max(0.0, constraints.maxWidth - (AppSpacing.x20 * 2)),
        );
        final horizontalInset = math.max(
          AppSpacing.x20,
          (constraints.maxWidth - contentWidth) / 2,
        );

        return Scaffold(
          backgroundColor: AppColors.textHeadline,
          body: Stack(
            children: [
              Positioned(
                top: _sheetRearTop * verticalScale,
                left: AppSpacing.x16,
                right: AppSpacing.x16,
                height: AppSpacing.x10,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(_sheetRadius),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: _sheetTop * verticalScale,
                left: 0,
                right: 0,
                bottom: 0,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(_sheetRadius),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: _backButtonTop * verticalScale,
                left: 0,
                child: SizedBox(
                  width: AppSizes.navigationBarSideWidth,
                  height: AppSizes.navigationBarHeight,
                  child: PopScope(
                    canPop: !isSubmitting,
                    child: IconButton(
                      tooltip: '뒤로가기',
                      onPressed: isSubmitting ? null : onBack,
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: AppSizes.navigationBackIconSize,
                        color: AppColors.textStrong,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: _profileContentTop * verticalScale,
                left: horizontalInset,
                width: contentWidth,
                bottom: AppSpacing.x16,
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      imageField ??
                          ProfileAvatar(
                            hasImage: hasImage,
                            imageUrl: profileImageUrl,
                            onTap: onImagePressed,
                          ),
                      const SizedBox(height: AppSpacing.x16),
                      ProfileNicknameField(
                        nickname: nickname,
                        serverErrorMessage: nicknameErrorMessage,
                        onChanged: onNicknameChanged,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: ColoredBox(
            color: AppColors.white,
            child: CommonFormBottomBar(
              padding: EdgeInsets.only(bottom: bottomGap),
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProfileAgreementRow(
                      key: const ValueKey('profileAgeRow'),
                      label: '만 14세 이상입니다.',
                      isAccepted: isAgeConfirmed,
                      onCheckPressed: onAgeCheckPressed,
                    ),
                    ProfileAgreementRow(
                      key: const ValueKey('profileTermsRow'),
                      checkKey: const ValueKey('profileTermsCheckButton'),
                      label: '개인정보 이용 약관 동의',
                      accessibilityLabel: isTermsAccepted
                          ? '개인정보 이용약관 동의됨'
                          : '개인정보 이용약관 동의 필요',
                      isAccepted: isTermsAccepted,
                      onCheckPressed: onTermsPressed,
                      onViewPressed: isSubmitting ? null : onTermsViewPressed,
                    ),
                    const SizedBox(height: AppSpacing.x16),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalInset,
                      ),
                      child: ProfileCompleteButton(
                        enabled: isCompleteEnabled,
                        isSubmitting: isSubmitting,
                        onPressed: () {
                          ScaffoldMessenger.of(context).removeCurrentSnackBar();
                          return onComplete();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
