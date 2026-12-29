import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:grace_and_gown_app/core/network/api_exception.dart';
import 'package:grace_and_gown_app/features/auth/data/auth_repository.dart';
import 'package:grace_and_gown_app/utils/routes/routes.dart';
import 'package:grace_and_gown_app/utils/toasts/custom_snackbar.dart';
import 'package:grace_and_gown_app/utils/validators/validation.dart';
import 'package:toastification/toastification.dart';

class SignupController extends GetxController {
  static SignupController get instance => Get.find();

  /// Key for the Form widget in SignupForm
  final formKey = GlobalKey<FormState>();

  /// Field inputs
  final fullNameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  /// UI state
  RxBool isPwdVisible = false.obs;
  RxBool isConfirmPwdVisible = false.obs;
  RxBool isLoading = false.obs;

  void togglePassword() => isPwdVisible.toggle();
  void toggleConfirmPassword() => isConfirmPwdVisible.toggle();

  /// Validators (reusing your existing AppValidator)
  String? validateFullName(String? value) =>
      AppValidator.validateEmptyText('Full Name', value);

  String? validateEmail(String? value) =>
      AppValidator.validateEmail(value);

  String? validatePhone(String? value) =>
      AppValidator.validatePhoneNumber(value);

  String? validatePassword(String? value) =>
      AppValidator.validatePassword(value);

  String? validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Confirm your password.';
    }
    if (value != passwordController.text) {
      return 'Passwords do not match.';
    }
    return null;
  }

  Future<void> signup() async {
    /// Close keyboard first
    FocusManager.instance.primaryFocus?.unfocus();

    /// Run every field's validator; stop if any failed
    if (!formKey.currentState!.validate()) return;

    isLoading.value = true;
    try {
      await AuthRepository.instance.signup(
        fullName: fullNameController.text.trim(),
        email: emailController.text.trim(),
        phone: phoneController.text.trim(),
        password: passwordController.text,
      );

      CustomSnackBar.showSafe(
        title: 'Account Created',
        message:
        'We sent a verification code to ${emailController.text.trim()}.',
        type: ToastificationType.success,
      );

      /// Pass the REAL typed email to the Verify Email screen
      Get.toNamed(
        Routes.verifyEmailScreen,
        arguments: emailController.text.trim(),
      );
    } on ApiException catch (e) {
      // 422 carries the envelope message — duplicate email, weak password,
      // bad phone — straight from the server.
      CustomSnackBar.showSafe(
        title: 'Sign Up Failed',
        message: e.message,
        type: ToastificationType.error,
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    fullNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }
}