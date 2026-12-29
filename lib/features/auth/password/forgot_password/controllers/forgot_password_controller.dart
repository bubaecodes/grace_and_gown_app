import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:grace_and_gown_app/core/network/api_exception.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_repository.dart';
import 'package:grace_and_gown_app/utils/routes/routes.dart';
import 'package:grace_and_gown_app/utils/toasts/custom_snackbar.dart';
import 'package:toastification/toastification.dart';

class ForgotPasswordController extends GetxController {
  static ForgotPasswordController get instance => Get.find();

  final emailController = TextEditingController();
  RxBool isLoading = false.obs;

  Future<void> sendResetLink() async {
    /// Close keyboard before navigating
    FocusManager.instance.primaryFocus?.unfocus();

    final email = emailController.text.trim();
    if (email.isEmpty || !GetUtils.isEmail(email)) {
      CustomSnackBar.showSafe(
        title: 'Invalid Email',
        message: 'Please enter a valid email address.',
        type: ToastificationType.error,
      );
      return;
    }

    isLoading.value = true;
    try {
      await AuthRepository.instance.forgotPassword(email: email);

      CustomSnackBar.showSafe(
        title: 'Reset Code Sent',
        message: 'Check your inbox for the password reset code.',
        type: ToastificationType.success,
      );

      Get.toNamed(Routes.resetLinkScreen, arguments: email);
    } on ApiException catch (e) {
      CustomSnackBar.showSafe(
        title: 'Could Not Send Code',
        message: e.message,
        type: ToastificationType.error,
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    super.onClose();
  }
}