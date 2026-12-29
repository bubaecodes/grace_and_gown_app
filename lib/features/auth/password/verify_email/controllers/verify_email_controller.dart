import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:grace_and_gown_app/core/network/api_exception.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_repository.dart';
import 'package:grace_and_gown_app/utils/routes/routes.dart';
import 'package:grace_and_gown_app/utils/toasts/custom_snackbar.dart';
import 'package:toastification/toastification.dart';

class VerifyEmailController extends GetxController {
  static VerifyEmailController get instance => Get.find();

  final codeController = TextEditingController();
  RxString email = 'your email'.obs;
  RxInt secondsRemaining = 60.obs;
  RxBool isLoading = false.obs;
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();

    final args = Get.arguments;
    if (args != null && args is String && args.isNotEmpty) {
      email.value = args;
    }

    startResendCountdown();
  }

  void startResendCountdown({int seconds = 60}) {
    _timer?.cancel();
    secondsRemaining.value = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (secondsRemaining.value <= 0) {
        timer.cancel();
      } else {
        secondsRemaining.value--;
      }
    });
  }

  Future<void> resendEmail() async {
    if (secondsRemaining.value > 0) return;

    try {
      await AuthRepository.instance.resendCode(email: email.value);

      CustomSnackBar.showSafe(
        title: 'Code Resent',
        message: 'We sent a new code to ${email.value}.',
        type: ToastificationType.success,
      );
    } on ApiException catch (e) {
      // 429 carries the server's cooldown message; show it verbatim.
      CustomSnackBar.showSafe(
        title: 'Could Not Resend',
        message: e.message,
        type: ToastificationType.error,
      );
    }

    // Restart the countdown either way — mirroring the server's 60s
    // cooldown keeps the link disabled instead of hammering the endpoint.
    startResendCountdown();
  }

  Future<void> verifyEmail() async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (codeController.text.length != 6) {
      CustomSnackBar.showSafe(
        title: 'Missing Code',
        message: 'Enter the 6-digit code from your email.',
        type: ToastificationType.error,
      );
      return;
    }
    if (isLoading.value) return;

    isLoading.value = true;
    try {
      // The server answers with a fresh token+user, so a successful
      // verify both activates the account and signs the user in — the
      // repository persists that session.
      await AuthRepository.instance.verifyEmail(
        email: email.value,
        code: codeController.text.trim(),
      );

      CustomSnackBar.showSafe(
        title: 'Email Verified',
        message: 'Your email has been verified successfully!',
        type: ToastificationType.success,
      );

      Get.offAllNamed(Routes.dashboardScreen);
    } on ApiException catch (e) {
      CustomSnackBar.showSafe(
        title: 'Verification Failed',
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
    _timer?.cancel();
    super.onClose();
  }
}
