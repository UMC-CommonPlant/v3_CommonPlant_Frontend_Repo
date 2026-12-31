import 'package:commonplant_frontend/core/theme/app_colors.dart';
import 'package:commonplant_frontend/shared/widgets/common_button.dart';
import 'package:commonplant_frontend/shared/widgets/common_form_bottom_bar.dart';
import 'package:flutter/material.dart';

const double placeFriendActionGap = 8;

class PlaceFriendBottomActions extends StatelessWidget {
  const PlaceFriendBottomActions({
    super.key,
    required this.onCancel,
    required this.onComplete,
    this.isSubmitting = false,
  });

  final VoidCallback onCancel;
  final VoidCallback onComplete;
  final bool isSubmitting;

  @override
  Widget build(BuildContext context) {
    return CommonFormBottomBar(
      child: Row(
        children: [
          Expanded(
            child: CommonButton.dark(
              label: '취소',
              size: CommonButtonSize.medium,
              backgroundColor: AppColors.textBody,
              foregroundColor: AppColors.white,
              onPressed: isSubmitting ? null : onCancel,
            ),
          ),
          const SizedBox(width: placeFriendActionGap),
          Expanded(
            child: CommonButton(
              label: '완료',
              size: CommonButtonSize.medium,
              backgroundColor: AppColors.brandAccent,
              foregroundColor: AppColors.white,
              isLoading: isSubmitting,
              onPressed: isSubmitting ? null : onComplete,
            ),
          ),
        ],
      ),
    );
  }
}
