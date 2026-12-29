import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:grace_and_gown_app/core/network/api_exception.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_repository.dart';
import 'package:grace_and_gown_app/utils/routes/routes.dart';
import 'package:grace_and_gown_app/utils/toasts/custom_snackbar.dart';
import 'package:grace_and_gown_app/utils/validators/validation.dart';
import 'package:toastification/toastification.dart';

class LoginController extends GetxController {
  static LoginController get instance => Get.find();

  RxBool isVisible = false.obs;

  /// True while the sign-in request is in flight — drives the button
  /// spinner and blocks double-taps.
  RxBool isLoading = false.obs;

  void isToggle(){
    isVisible.toggle();
  }

  String? validateEmail(String? value) => AppValidator.validateEmail(value);

  /// Login only needs the password present and long enough — the strict
  /// uppercase/number/symbol rules belong to sign-up, not sign-in.
  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required.';
    if (value.length < 6) return 'Password must be at least 6 characters long.';
    return null;
  }

  /// Validate the form, then sign in against the API.
  ///
  /// The form widget owns the text fields, so it hands the values in.
  /// Success stores the Sanctum token (via the repository) and lands on the
  /// dashboard; an unverified account detours to the verify-email screen.
  Future<void> login(
    GlobalKey<FormState> formKey, {
    required String email,
    required String password,
  }) async {
    final form = formKey.currentState;
    if (form == null || !form.validate()) return;
    if (isLoading.value) return;

    FocusManager.instance.primaryFocus?.unfocus();
    isLoading.value = true;
    try {
      await AuthRepository.instance.login(email: email, password: password);

      // Warm session: the token is stored, so the next launch skips
      // straight to the dashboard.
      Get.offAllNamed(Routes.dashboardScreen);
    } on ApiException catch (e) {
      if (e.code == 'EMAIL_NOT_VERIFIED') {
        CustomSnackBar.showSafe(
          title: 'Verify Your Email',
          message: 'Enter the code we sent to $email to finish signing in.',
          type: ToastificationType.warning,
        );
        Get.toNamed(Routes.verifyEmailScreen, arguments: email);
        return;
      }
      CustomSnackBar.showSafe(
        title: 'Login Failed',
        message: e.message,
        type: ToastificationType.error,
      );
    } finally {
      isLoading.value = false;
    }
  }
}
