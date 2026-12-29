import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:grace_and_gown_app/core/network/api_exception.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_repository.dart';
import 'package:grace_and_gown_app/features/auth/password/confirm_password/widgets/reset_complete_sheet.dart';
import 'package:grace_and_gown_app/utils/toasts/custom_snackbar.dart';
import 'package:toastification/toastification.dart';

class ConfirmPasswordController extends GetxController {
  static ConfirmPasswordController get instance => Get.find();

  /// The account the reset code was issued for — handed to this screen as
  /// `Get.arguments` by the reset-link step; the API needs it alongside
  /// the code.
  final RxString email = ''.obs;

  final codeController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  RxBool isNewVisible = false.obs;
  RxBool isConfirmVisible = false.obs;
  RxBool isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is String && args.isNotEmpty) email.value = args;
  }

  void toggleNewPassword() => isNewVisible.toggle();
  void toggleConfirmPassword() => isConfirmVisible.toggle();

  Future<void> resetPassword() async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (codeController.text.length != 6) {
      CustomSnackBar.showSafe(
        title: 'Missing Code',
        message: 'Enter the 6-digit code from your email.',
        type: ToastificationType.error,
      );
      return;
    }

    if (newPasswordController.text.length < 6) {
      CustomSnackBar.showSafe(
        title: 'Weak Password',
        message: 'Password must be at least 6 characters long.',
        type: ToastificationType.error,
      );
      return;
    }

    if (newPasswordController.text != confirmPasswordController.text) {
      CustomSnackBar.showSafe(
        title: 'Password Mismatch',
        message: 'The passwords you entered do not match.',
        type: ToastificationType.error,
      );
      return;
    }

    if (email.value.isEmpty) {
      // Reached without going through the forgot-password flow — the API
      // requires the email the code was issued to.
      CustomSnackBar.showSafe(
        title: 'Start Over',
        message: 'Request a reset code again from the login screen.',
        type: ToastificationType.error,
      );
      return;
    }
    if (isLoading.value) return;

    isLoading.value = true;
    try {
      await AuthRepository.instance.resetPassword(
        email: email.value,
        code: codeController.text.trim(),
        newPassword: newPasswordController.text,
      );

      await ResetCompleteSheet.show();
    } on ApiException catch (e) {
      // 422 = invalid/expired code, shown verbatim from the envelope.
      CustomSnackBar.showSafe(
        title: 'Reset Failed',
        message: e.message,
        type: ToastificationType.error,
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    codeController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }
}