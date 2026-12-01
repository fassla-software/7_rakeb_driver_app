import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/features/auth/controllers/auth_controller.dart';

/// Auto-saves the driver registration as a draft whenever the app goes to
/// the background or is closed, so the driver can resume from the same step.
///
/// Only the top-most registration screen saves (tracked through
/// [AuthController.activeRegistrationStep]) so the stored step is always the
/// one the driver was actually on.
mixin RegistrationDraftAutoSaveMixin<T extends StatefulWidget> on State<T> {
  /// 1 = sign up, 2 = additional info, 3 = identity, 4 = vehicle, 5 = documents
  int get registrationStep;

  AppLifecycleListener? _draftLifecycleListener;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<AuthController>()) {
      Get.find<AuthController>().activeRegistrationStep = registrationStep;
    }
    _draftLifecycleListener = AppLifecycleListener(
      onPause: _autoSaveDraft,
      onDetach: _autoSaveDraft,
    );
  }

  void _autoSaveDraft() {
    if (!Get.isRegistered<AuthController>()) return;
    Get.find<AuthController>().autoSaveRegistrationDraft(registrationStep);
  }

  @override
  void dispose() {
    _draftLifecycleListener?.dispose();
    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      if (auth.activeRegistrationStep == registrationStep) {
        auth.activeRegistrationStep = registrationStep - 1;
      }
    }
    super.dispose();
  }
}
