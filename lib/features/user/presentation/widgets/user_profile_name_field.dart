import 'package:commonplant_frontend/shared/forms/profile_nickname.dart';
import 'package:commonplant_frontend/shared/widgets/common_text_field.dart';
import 'package:flutter/material.dart';

class UserProfileNameField extends StatefulWidget {
  const UserProfileNameField({
    super.key,
    required this.name,
    required this.onChanged,
    this.serverErrorMessage,
  });

  final String name;
  final ValueChanged<String> onChanged;
  final String? serverErrorMessage;

  @override
  State<UserProfileNameField> createState() => _UserProfileNameFieldState();
}

class _UserProfileNameFieldState extends State<UserProfileNameField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.name);
  }

  @override
  void didUpdateWidget(covariant UserProfileNameField oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.name != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.name,
        selection: TextSelection.collapsed(offset: widget.name.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CommonTextField(
      controller: _controller,
      hintText: '이름을 입력해 주세요',
      maxLength: profileNicknameMaxLength,
      onChanged: widget.onChanged,
      validator: (value, isFocused) {
        final serverErrorMessage = widget.serverErrorMessage;
        if (serverErrorMessage != null) {
          return CommonTextFieldValidation(
            state: CommonTextFieldState.error,
            helperText: serverErrorMessage,
          );
        }
        final error = value.trim().isEmpty
            ? null
            : validateProfileNickname(value);
        return CommonTextFieldValidation(
          state: error == null
              ? CommonTextFieldState.normal
              : CommonTextFieldState.error,
          helperText: error,
        );
      },
    );
  }
}
