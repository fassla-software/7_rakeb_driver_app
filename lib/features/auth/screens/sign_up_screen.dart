import 'dart:io';

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/date_picker_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/text_field_widget.dart';
import 'package:ride_sharing_user_app/features/auth/controllers/auth_controller.dart';
import 'package:ride_sharing_user_app/features/auth/screens/additional_sign_up_verification_screen.dart';
import 'package:ride_sharing_user_app/features/auth/widgets/registration_draft_auto_save_mixin.dart';
import 'package:ride_sharing_user_app/features/auth/widgets/text_field_title_widget.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/helper/id_card_ocr_helper.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen>
    with RegistrationDraftAutoSaveMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  int get registrationStep => 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkDraft());
  }

  Future<void> _checkDraft() async {
    final authController = Get.find<AuthController>();
    final hasDraft = await authController.hasRegistrationDraft();
    if (hasDraft && mounted) {
      Get.dialog(
        AlertDialog(
          title: Text('resume_draft_title'.tr, style: textBold),
          content: Text('resume_draft_message'.tr, style: textRegular),
          actions: [
            TextButton(
              onPressed: () async {
                await authController.clearRegistrationDraft();
                Get.back();
              },
              child: Text('start_fresh'.tr),
            ),
            ElevatedButton(
              onPressed: () async {
                final step = await authController.loadRegistrationDraft();
                Get.back();
                if (step >= 2) {
                  Get.to(() => const AdditionalSignUpVerificationScreen());
                }
              },
              child: Text('resume_draft'.tr),
            ),
          ],
        ),
        barrierDismissible: false,
      );
    }
  }

  void _goNext(AuthController authController) {
    authController.syncFullName();
    if (!_formKey.currentState!.validate()) return;
    if (authController.identityImages.isEmpty) {
      showCustomSnackBar('id_card_photo_required'.tr);
      return;
    }
    if (authController.fNameController.text.trim().isEmpty) {
      showCustomSnackBar('id_first_name_required'.tr);
      return;
    }
    if (authController.lNameController.text.trim().isEmpty) {
      showCustomSnackBar('id_rest_name_required'.tr);
      return;
    }
    if (authController.addressController.text.trim().isEmpty) {
      showCustomSnackBar('address_is_required'.tr);
      return;
    }
    final String number = IdCardOcrHelper.normalizeDigits(
            authController.identityNumberController.text)
        .trim();
    if (!IdCardOcrHelper.isPlausibleEgyptianNationalId(number)) {
      showCustomSnackBar('id_number_not_read'.tr);
      return;
    }
    if (authController.identityExpireDate == null) {
      showCustomSnackBar('id_expiry_not_found_photograph_back'.tr);
      return;
    }
    authController.confirmPasswordController.text =
        authController.passwordController.text;
    authController.identityNumberController.text =
        IdCardOcrHelper.toArabicIndicDigits(number);
    if (authController.identityType.isEmpty) {
      authController.setIdentityType('nid');
    }
    if (authController.selectedGender.isEmpty) {
      final String? gender = IdCardOcrHelper.genderFromNationalId(number);
      if (gender != null) authController.setSelectedGender(gender);
    }
    if (authController.selectedGender.isEmpty) {
      showCustomSnackBar('gender_is_required'.tr);
      return;
    }
    Get.to(() => const AdditionalSignUpVerificationScreen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: GetBuilder<AuthController>(builder: (authController) {
        return SizedBox.expand(
          child: Stack(
            children: [
              Container(
                height: MediaQuery.of(context).size.height * 0.28,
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
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '1_of_2'.tr,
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
              Positioned(
                top: MediaQuery.of(context).size.height * 0.28 - 30,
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
                            vertical: Dimensions.paddingSizeLarge,
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: Text(
                                    'driver_registration'.tr,
                                    style: textBold.copyWith(
                                      color: Theme.of(context).primaryColor,
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Center(
                                  child: Text(
                                    'signup_step1_hint'.tr,
                                    textAlign: TextAlign.center,
                                    style: textRegular.copyWith(
                                      color: Theme.of(context)
                                          .primaryColor
                                          .withValues(alpha: 0.6),
                                      fontSize: Dimensions.fontSizeSmall,
                                    ),
                                  ),
                                ),
                                const SizedBox(
                                    height: Dimensions.paddingSizeLarge),
                                TextFieldTitleWidget(
                                    title: '${'identity_image'.tr}*'),
                                Text(
                                  'id_card_photo_hint'.tr,
                                  style: textRegular.copyWith(
                                    color: Theme.of(context).hintColor,
                                    fontSize: Dimensions.fontSizeSmall,
                                  ),
                                ),
                                const SizedBox(
                                    height: Dimensions.paddingSizeSmall),
                                if (authController.identityImages.length < 2)
                                  GestureDetector(
                                    onTap: () =>
                                        authController.pickImage(false, false),
                                    child: DottedBorder(
                                      strokeWidth: 2,
                                      dashPattern: const [10, 5],
                                      color: Theme.of(context).hintColor,
                                      borderType: BorderType.RRect,
                                      radius: const Radius.circular(
                                          Dimensions.paddingSizeSmall),
                                      child: SizedBox(
                                        height: 110,
                                        width: double.infinity,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.photo_camera_outlined,
                                                color: Theme.of(context)
                                                    .primaryColor,
                                                size: 32),
                                            const SizedBox(height: 6),
                                            Text('take_photo'.tr,
                                                style: textRegular),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ...List.generate(
                                    authController.identityImages.length,
                                    (index) {
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Image.file(
                                            File(authController
                                                .identityImages[index].path),
                                            height: 90,
                                            width: double.infinity,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Positioned(
                                          top: 4,
                                          right: 4,
                                          child: InkWell(
                                            onTap: () => authController
                                                .removeImage(index),
                                            child: const CircleAvatar(
                                              radius: 12,
                                              backgroundColor: Colors.red,
                                              child: Icon(Icons.close,
                                                  size: 14,
                                                  color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                                const SizedBox(
                                    height: Dimensions.paddingSizeDefault),
                                TextFieldTitleWidget(
                                    title: '${'id_first_name'.tr}*'),
                                TextFieldWidget(
                                  hintText: 'id_first_name'.tr,
                                  inputType: TextInputType.name,
                                  prefixIcon: Images.person,
                                  controller: authController.fNameController,
                                  focusNode: authController.fNameNode,
                                  nextFocus: authController.lNameNode,
                                  inputAction: TextInputAction.next,
                                  borderRadius: 15,
                                  showBorder: true,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'id_first_name_required'.tr;
                                    }
                                    return null;
                                  },
                                ),
                                TextFieldTitleWidget(
                                    title: '${'id_rest_of_name'.tr}*'),
                                TextFieldWidget(
                                  hintText: 'id_rest_of_name'.tr,
                                  inputType: TextInputType.name,
                                  prefixIcon: Images.person,
                                  controller: authController.lNameController,
                                  focusNode: authController.lNameNode,
                                  nextFocus: authController.addressNode,
                                  inputAction: TextInputAction.next,
                                  borderRadius: 15,
                                  showBorder: true,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'id_rest_name_required'.tr;
                                    }
                                    return null;
                                  },
                                ),
                                TextFieldTitleWidget(
                                    title: '${'id_residence'.tr}*'),
                                TextFieldWidget(
                                  hintText: 'id_residence'.tr,
                                  inputType: TextInputType.streetAddress,
                                  prefixIcon: Images.location,
                                  controller: authController.addressController,
                                  focusNode: authController.addressNode,
                                  nextFocus: authController.identityNumberNode,
                                  inputAction: TextInputAction.next,
                                  borderRadius: 15,
                                  showBorder: true,
                                  maxLines: 2,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'address_is_required'.tr;
                                    }
                                    return null;
                                  },
                                ),
                                TextFieldTitleWidget(title: '${'id_gender'.tr}*'),
                                Container(
                                  height: 50,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: Dimensions.paddingSizeDefault),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor,
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      width: .5,
                                      color: Theme.of(context)
                                          .hintColor
                                          .withValues(alpha: .7),
                                    ),
                                  ),
                                  child: DropdownButton<String>(
                                    isExpanded: true,
                                    underline: const SizedBox(),
                                    hint: Text(
                                      'id_gender'.tr,
                                      style: textRegular.copyWith(
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .color,
                                      ),
                                    ),
                                    value: authController.selectedGender.isEmpty
                                        ? null
                                        : authController.selectedGender,
                                    items: authController.genderList
                                        .map((String value) {
                                      return DropdownMenuItem<String>(
                                        value: value,
                                        child: Text(value.tr, style: textRegular),
                                      );
                                    }).toList(),
                                    onChanged: (String? value) {
                                      if (value != null) {
                                        authController.setSelectedGender(value);
                                      }
                                    },
                                  ),
                                ),
                                TextFieldTitleWidget(
                                    title: '${'id_national_number'.tr}*'),
                                TextFieldWidget(
                                  hintText: '٢٩٨٠١٠١١٢٣٤٥٦٧',
                                  inputType: TextInputType.text,
                                  prefixIcon: Images.identity,
                                  controller:
                                      authController.identityNumberController,
                                  focusNode: authController.identityNumberNode,
                                  nextFocus: authController.phoneNode,
                                  inputAction: TextInputAction.next,
                                  borderRadius: 15,
                                  showBorder: true,
                                  validator: (value) {
                                    final String number =
                                        IdCardOcrHelper.normalizeDigits(
                                                value ?? '')
                                            .replaceAll(RegExp(r'\D'), '');
                                    if (number.isEmpty) {
                                      return 'id_number_not_read'.tr;
                                    }
                                    if (!IdCardOcrHelper
                                        .isPlausibleEgyptianNationalId(
                                            number)) {
                                      return 'invalid_national_id'.tr;
                                    }
                                    return null;
                                  },
                                ),
                                DatePickerWidget(
                                  title: 'id_expiry'.tr,
                                  text: authController.identityExpireDate !=
                                          null
                                      ? authController
                                          .formattedIdentityExpireDate
                                      : 'yyyy-mm-dd',
                                  image: Images.calender,
                                  requiredField: true,
                                  selectDate: () => authController
                                      .selectIdentityExpireDate(context),
                                ),
                                TextFieldTitleWidget(title: '${'phone'.tr}*'),
                                TextFieldWidget(
                                  hintText: 'phone'.tr,
                                  inputType: TextInputType.number,
                                  prefixIcon: Images.call,
                                  showCountryCode: false,
                                  controller: authController.phoneController,
                                  focusNode: authController.phoneNode,
                                  nextFocus: authController.passwordNode,
                                  inputAction: TextInputAction.next,
                                  borderRadius: 15,
                                  showBorder: true,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'phone_is_required'.tr;
                                    } else if (!GetUtils.isPhoneNumber(
                                        authController.countryDialCode +
                                            value)) {
                                      return 'phone_number_is_not_valid'.tr;
                                    }
                                    return null;
                                  },
                                ),
                                TextFieldTitleWidget(
                                    title: '${'password'.tr}*'),
                                TextFieldWidget(
                                  hintText: 'password'.tr,
                                  inputType: TextInputType.text,
                                  prefixIcon: Images.lock,
                                  controller: authController.passwordController,
                                  focusNode: authController.passwordNode,
                                  inputAction: TextInputAction.done,
                                  borderRadius: 15,
                                  showBorder: true,
                                  isPassword: true,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'password_is_required'.tr;
                                    } else if (value.length < 8) {
                                      return 'minimum_password_length_is_8'.tr;
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding:
                            const EdgeInsets.all(Dimensions.paddingSizeLarge),
                        child: ButtonWidget(
                          radius: 50,
                          buttonText: 'next'.tr,
                          onPressed: () => _goNext(authController),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
