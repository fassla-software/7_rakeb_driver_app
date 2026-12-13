import 'dart:developer';
import 'dart:io';
import 'package:dotted_border/dotted_border.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';
import 'package:ride_sharing_user_app/features/auth/controllers/auth_controller.dart';
import 'package:ride_sharing_user_app/features/auth/domain/models/signup_body.dart';
import 'package:ride_sharing_user_app/features/auth/widgets/registration_draft_auto_save_mixin.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/vehicle_body.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/helper/id_card_ocr_helper.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class AdditionalSignUpVerificationScreen extends StatefulWidget {
  const AdditionalSignUpVerificationScreen({super.key});

  @override
  State<AdditionalSignUpVerificationScreen> createState() =>
      _AdditionalSignUpVerificationScreenState();
}

class _AdditionalSignUpVerificationScreenState
    extends State<AdditionalSignUpVerificationScreen>
    with RegistrationDraftAutoSaveMixin {
  @override
  int get registrationStep => 2;

  Widget _buildDocUploadCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required XFile? file,
    required VoidCallback onPick,
    required VoidCallback onRemove,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textMedium.copyWith(
            fontSize: Dimensions.fontSizeDefault,
            color: Theme.of(context).textTheme.bodyMedium!.color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: textRegular.copyWith(
            fontSize: Dimensions.fontSizeSmall,
            color: Theme.of(context).hintColor,
          ),
        ),
        const SizedBox(height: Dimensions.paddingSizeSmall),
        file == null
            ? InkWell(
                onTap: onPick,
                child: DottedBorder(
                  strokeWidth: 1.5,
                  dashPattern: const [6, 4],
                  color: Theme.of(context).hintColor,
                  borderType: BorderType.RRect,
                  radius: const Radius.circular(Dimensions.paddingSizeSmall),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        vertical: Dimensions.paddingSizeLarge,
                        horizontal: Dimensions.paddingSizeDefault),
                    child: Column(
                      children: [
                        SizedBox(width: 40, child: Image.asset(Images.upload)),
                        const SizedBox(height: 6),
                        Text('upload_file'.tr, style: textRegular),
                      ],
                    ),
                  ),
                ),
              )
            : Container(
                padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius:
                      BorderRadius.circular(Dimensions.paddingSizeExtraLarge),
                  border: Border.all(
                      color: Theme.of(context).primaryColor.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.insert_drive_file,
                        color: Theme.of(context).primaryColor),
                    const SizedBox(width: Dimensions.paddingSizeSmall),
                    Expanded(
                      child: Text(
                        p.basename(file.path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textRegular,
                      ),
                    ),
                    InkWell(
                      onTap: onRemove,
                      child:
                          const Icon(Icons.clear, color: Colors.red, size: 20),
                    ),
                  ],
                ),
              ),
      ],
    );
  }

  Future<void> _submitRegistration(AuthController authController) async {
    if (authController.pickedProfileFile == null) {
      showCustomSnackBar('profile_image_is_required'.tr);
      return;
    }
    if (authController.passwordController.text.isEmpty ||
        authController.confirmPasswordController.text.isEmpty) {
      showCustomSnackBar('password_is_required'.tr);
      return;
    }

    final List<String> services = ['ride_request'];

    String? deviceToken;
    try {
      deviceToken = await FirebaseMessaging.instance.getToken();
      log("fcm token: $deviceToken");
    } catch (e) {
      log("Failed to get FCM token during signup: $e");
    }

    final String phoneDigits = authController.phoneController.text.trim();
    final String email = authController.emailController.text.trim().isEmpty
        ? '$phoneDigits@driver.rakeb.app'
        : authController.emailController.text.trim();
    final String address = authController.addressController.text.trim();
    final String gender = authController.selectedGender.isNotEmpty
        ? authController.selectedGender
        : (IdCardOcrHelper.genderFromNationalId(
                authController.identityNumberController.text) ??
            'male');

    final profileController = Get.find<ProfileController>();
    VehicleBody? vehicleBody;
    if (profileController.selectedBrand != null &&
        profileController.selectedBrand!.id != null &&
        profileController.selectedBrand!.id != 'abc') {
      vehicleBody = VehicleBody(
        brandId: profileController.selectedBrand!.id,
        modelId: profileController.selectedModel.id != 'abc'
            ? profileController.selectedModel.id
            : null,
        categoryId: profileController.selectedCategory.id != 'abc'
            ? profileController.selectedCategory.id
            : null,
        licencePlateNumber: authController.vehiclePlateController.text.trim(),
        licenceExpireDate: profileController.startDate != null
            ? profileController.dateFormat.format(profileController.startDate!)
            : null,
        fuelType: profileController.selectedFuelType != 'select_fuel_type'
            ? profileController.selectedFuelType
            : null,
        ownership: 'driver',
        hasAc: authController.vehicleHasAc,
        bagCapacity: int.tryParse(
            authController.vehicleBagCapacityController.text.trim()),
      );
    }

    final SignUpBody signUpBody = SignUpBody(
      email: email,
      address: address,
      identityNumber: IdCardOcrHelper.normalizeDigits(
              authController.identityNumberController.text)
          .replaceAll(RegExp(r'\D'), ''),
      identificationType: authController.identityType.isEmpty
          ? 'nid'
          : authController.identityType,
      identityExpireDate: authController.formattedIdentityExpireDate,
      fName: authController.fNameController.text.trim(),
      lName: authController.lNameController.text.trim(),
      phone: authController.countryDialCode + phoneDigits,
      password: authController.passwordController.text,
      confirmPassword: authController.confirmPasswordController.text,
      deviceToken: authController.getDeviceToken(),
      services: services,
      referralCode: authController.referralCodeController.text.trim(),
      fcmToken: deviceToken,
      gender: gender,
      vehicleBody: vehicleBody,
    );

    await authController.register(authController.countryDialCode, signUpBody);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: GetBuilder<AuthController>(builder: (authController) {
        return SizedBox.expand(
          child: Stack(
            children: [
              // Header
              Container(
                height: MediaQuery.of(context).size.height * 0.3,
                width: MediaQuery.of(context).size.width,
                color: Theme.of(context).primaryColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(Images.logoNameWhite, height: 40),
                    const SizedBox(height: Dimensions.paddingSizeDefault),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'signup_as_a_driver'.tr,
                          style: textBold.copyWith(
                            color: Colors.white,
                            fontSize: Dimensions.fontSizeLarge,
                          ),
                        ),
                        const SizedBox(width: Dimensions.paddingSizeSmall),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '2_of_2'.tr,
                            style: textRegular.copyWith(
                              color: Colors.white,
                              fontSize: Dimensions.fontSizeExtraSmall,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Content Card
              Positioned(
                top: MediaQuery.of(context).size.height * 0.3 - 40,
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(40),
                      topRight: Radius.circular(40),
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Dimensions.paddingSizeLarge,
                            vertical: Dimensions.paddingSizeOver,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Text(
                                  'verification_documents'.tr,
                                  style: textBold.copyWith(
                                    color: Theme.of(context).primaryColor,
                                    fontSize: 22,
                                  ),
                                ),
                              ),
                              const SizedBox(
                                  height: Dimensions.paddingSizeExtraSmall),
                              Center(
                                child: Text(
                                  'signup_step2_hint'.tr,
                                  textAlign: TextAlign.center,
                                  style: textRegular.copyWith(
                                    color: Theme.of(context)
                                        .primaryColor
                                        .withOpacity(0.6),
                                    fontSize: Dimensions.fontSizeSmall,
                                  ),
                                ),
                              ),
                              const SizedBox(
                                  height: Dimensions.paddingSizeLarge),
                              Center(
                                child: Column(
                                  children: [
                                    Text('${'profile_image'.tr}*',
                                        style: textMedium),
                                    const SizedBox(height: 10),
                                    Stack(
                                      children: [
                                        authController.pickedProfileFile ==
                                                null
                                            ? ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(50),
                                                child: Image.asset(
                                                  Images.personPlaceholder,
                                                  height: 90,
                                                  width: 90,
                                                  fit: BoxFit.cover,
                                                ),
                                              )
                                            : CircleAvatar(
                                                radius: 45,
                                                backgroundImage: FileImage(
                                                  File(authController
                                                      .pickedProfileFile!.path),
                                                ),
                                              ),
                                        Positioned(
                                          right: 0,
                                          bottom: 0,
                                          child: InkWell(
                                            onTap: () => authController
                                                .pickImage(false, true),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: Theme.of(context)
                                                    .primaryColor,
                                                shape: BoxShape.circle,
                                              ),
                                              padding: const EdgeInsets.all(8),
                                              child: const Icon(
                                                Icons.camera_enhance_rounded,
                                                color: Colors.white,
                                                size: 16,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(
                                  height: Dimensions.paddingSizeOver),

                              _buildDocUploadCard(
                                context,
                                title:
                                    '${'criminal_record'.tr} (${'optional'.tr})',
                                subtitle: 'criminal_record_hint'.tr,
                                file: authController.criminalRecordFile,
                                onPick: () =>
                                    authController.pickVerificationDoc(true),
                                onRemove: () =>
                                    authController.removeVerificationDoc(true),
                              ),

                              const SizedBox(
                                  height: Dimensions.paddingSizeLarge),

                              _buildDocUploadCard(
                                context,
                                title: '${'drug_test'.tr} (${'optional'.tr})',
                                subtitle: 'drug_test_hint'.tr,
                                file: authController.drugTestFile,
                                onPick: () =>
                                    authController.pickVerificationDoc(false),
                                onRemove: () =>
                                    authController.removeVerificationDoc(false),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Bottom Buttons
                      Padding(
                        padding:
                            const EdgeInsets.all(Dimensions.paddingSizeLarge),
                        child: authController.isLoading
                            ? Center(
                                child: SpinKitCircle(
                                  color: Theme.of(context).primaryColor,
                                  size: 40.0,
                                ),
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(48),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(50),
                                        ),
                                        side: BorderSide(
                                            color:
                                                Theme.of(context).primaryColor),
                                      ),
                                      onPressed: () async {
                                        await authController
                                            .saveRegistrationDraft(step: 2);
                                        showCustomSnackBar(
                                            'draft_saved_successfully'.tr,
                                            isError: false);
                                      },
                                      child: Text('save_as_draft'.tr),
                                    ),
                                  ),
                                  const SizedBox(
                                      width: Dimensions.paddingSizeSmall),
                                  Expanded(
                                    flex: 2,
                                    child: ButtonWidget(
                                      radius: 50,
                                      buttonText: 'submit'.tr,
                                      onPressed: () =>
                                          _submitRegistration(authController),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),

              // Back Button
              Positioned(
                top: 40,
                left: 20,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
                  onPressed: () => Get.back(),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
