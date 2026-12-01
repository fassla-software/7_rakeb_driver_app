import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/date_picker_widget.dart';
import 'package:ride_sharing_user_app/features/auth/controllers/auth_controller.dart';
import 'package:ride_sharing_user_app/features/auth/widgets/registration_draft_auto_save_mixin.dart';
import 'package:ride_sharing_user_app/features/auth/screens/additional_sign_up_verification_screen.dart';
import 'package:ride_sharing_user_app/features/auth/widgets/text_field_title_widget.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/categoty_model.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/vehicle_brand_model.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class AdditionalSignUpVehicleScreen extends StatefulWidget {
  const AdditionalSignUpVehicleScreen({super.key});

  @override
  State<AdditionalSignUpVehicleScreen> createState() =>
      _AdditionalSignUpVehicleScreenState();
}

class _AdditionalSignUpVehicleScreenState
    extends State<AdditionalSignUpVehicleScreen>
    with RegistrationDraftAutoSaveMixin {

  @override
  int get registrationStep => 4;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final profileController = Get.find<ProfileController>();
    if (profileController.brandList.isEmpty) {
      profileController.getVehicleBrandList(1);
    }
    if (profileController.categoryList.isEmpty) {
      profileController.getCategoryList(1);
    }
  }

  InputDecoration _pillDecoration(BuildContext context, String hint) {
    return InputDecoration(
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(50),
        borderSide: BorderSide(
            width: 0.5, color: Theme.of(context).hintColor.withOpacity(0.5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(50),
        borderSide:
            BorderSide(width: 0.5, color: Theme.of(context).primaryColor),
      ),
      hintText: hint,
      fillColor: Theme.of(context).cardColor,
      hintStyle: textRegular.copyWith(
        fontSize: Dimensions.fontSizeSmall,
        color: Theme.of(context).textTheme.bodyMedium!.color!.withOpacity(0.5),
      ),
      filled: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: GetBuilder<AuthController>(builder: (authController) {
        return GetBuilder<ProfileController>(builder: (profileController) {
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
                              '4_of_5'.tr,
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
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: Dimensions.paddingSizeLarge,
                              vertical: Dimensions.paddingSizeOver,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: Text(
                                    'vehicle_information'.tr,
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
                                    'add_vehicle_details'.tr,
                                    textAlign: TextAlign.center,
                                    style: textRegular.copyWith(
                                      color: Theme.of(context)
                                          .primaryColor
                                          .withOpacity(0.5),
                                      fontSize: Dimensions.fontSizeSmall,
                                    ),
                                  ),
                                ),
                                const SizedBox(
                                    height: Dimensions.paddingSizeLarge),

                                // Brand & Model
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          TextFieldTitleWidget(
                                              title: '${'vehicle_brand'.tr}*'),
                                          if (profileController
                                              .brandList.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: Dimensions
                                                          .paddingSizeDefault),
                                              decoration: BoxDecoration(
                                                color:
                                                    Theme.of(context).cardColor,
                                                border: Border.all(
                                                    width: .5,
                                                    color: Theme.of(context)
                                                        .hintColor
                                                        .withOpacity(.7)),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        Dimensions
                                                            .paddingSizeOverLarge),
                                              ),
                                              child: DropdownButton<Brand>(
                                                items: profileController
                                                    .brandList
                                                    .map((item) {
                                                  return DropdownMenuItem<
                                                      Brand>(
                                                    value: item,
                                                    child: Text(
                                                      item.name!.tr,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style:
                                                          textRegular.copyWith(
                                                        color: Theme.of(context)
                                                            .textTheme
                                                            .bodyMedium!
                                                            .color,
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                                onChanged: (newVal) {
                                                  if (newVal != null) {
                                                    profileController
                                                        .setBrandIndex(
                                                            newVal, true);
                                                  }
                                                },
                                                isExpanded: true,
                                                underline: const SizedBox(),
                                                value: profileController
                                                    .selectedBrand,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(
                                        width: Dimensions.paddingSizeSmall),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (profileController
                                              .modelList.isNotEmpty)
                                            TextFieldTitleWidget(
                                                title:
                                                    '${'vehicle_model'.tr}*'),
                                          if (profileController
                                              .modelList.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: Dimensions
                                                          .paddingSizeDefault),
                                              decoration: BoxDecoration(
                                                color:
                                                    Theme.of(context).cardColor,
                                                border: Border.all(
                                                    width: .5,
                                                    color: Theme.of(context)
                                                        .hintColor
                                                        .withOpacity(.7)),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        Dimensions
                                                            .paddingSizeOverLarge),
                                              ),
                                              child:
                                                  DropdownButton<VehicleModels>(
                                                items: profileController
                                                    .modelList
                                                    .map((item) {
                                                  return DropdownMenuItem<
                                                      VehicleModels>(
                                                    value: item,
                                                    child: Text(
                                                      item.name!.tr,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style:
                                                          textRegular.copyWith(
                                                        color: Theme.of(context)
                                                            .textTheme
                                                            .bodyMedium!
                                                            .color,
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                                onChanged: (newVal) {
                                                  if (newVal != null) {
                                                    profileController
                                                        .setModelIndex(
                                                            newVal, true);
                                                  }
                                                },
                                                isExpanded: true,
                                                underline: const SizedBox(),
                                                value: profileController
                                                    .selectedModel,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),

                                // Category
                                TextFieldTitleWidget(
                                    title: '${'vehicle_category'.tr}*'),
                                if (profileController.categoryList.isNotEmpty)
                                  Container(
                                    width: Get.width,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal:
                                            Dimensions.paddingSizeDefault),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).cardColor,
                                      border: Border.all(
                                          width: .5,
                                          color: Theme.of(context)
                                              .hintColor
                                              .withOpacity(.7)),
                                      borderRadius: BorderRadius.circular(
                                          Dimensions.paddingSizeOverLarge),
                                    ),
                                    child: DropdownButton<Category>(
                                      items: profileController.categoryList
                                          .map((item) {
                                        return DropdownMenuItem<Category>(
                                          value: item,
                                          child: Text(
                                            item.name!.tr,
                                            style: textRegular.copyWith(
                                              color: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium!
                                                  .color,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (newVal) {
                                        if (newVal != null) {
                                          profileController.setCategoryIndex(
                                              newVal, true);
                                        }
                                      },
                                      isExpanded: true,
                                      underline: const SizedBox(),
                                      value: profileController.selectedCategory,
                                    ),
                                  ),

                                // Parcel Weight Capacity (Optional, numeric)
                                TextFieldTitleWidget(
                                    title: 'parcel_weight_capacity'.tr),
                                TextField(
                                  controller:
                                      authController.vehicleColorController,
                                  style: textRegular.copyWith(
                                    fontSize: Dimensions.fontSizeDefault,
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration:
                                      _pillDecoration(context, 'Ex: 50'),
                                ),

                                // Licence Plate Number
                                TextFieldTitleWidget(
                                    title: '${'licence_plate_number'.tr}*'),
                                TextField(
                                  controller:
                                      authController.vehiclePlateController,
                                  style: textRegular.copyWith(
                                    fontSize: Dimensions.fontSizeDefault,
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.words,
                                  decoration:
                                      _pillDecoration(context, 'EX: DB-3212'),
                                ),

                                const SizedBox(
                                    height: Dimensions.paddingSizeDefault),

                                // Licence Expire Date
                                DatePickerWidget(
                                  title: 'licence_expire_date'.tr,
                                  text: profileController.startDate != null
                                      ? profileController.dateFormat
                                          .format(profileController.startDate!)
                                      : 'dd-mm-yyyy',
                                  image: Images.calender,
                                  requiredField: true,
                                  selectDate: () => profileController
                                      .selectDate("start", context),
                                ),

                                // Fuel Type
                                TextFieldTitleWidget(
                                    title: '${'fuel_type'.tr}*'),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal:
                                          Dimensions.paddingSizeDefault),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor,
                                    border: Border.all(
                                        width: .7,
                                        color: Theme.of(context)
                                            .hintColor
                                            .withOpacity(.3)),
                                    borderRadius: BorderRadius.circular(
                                        Dimensions.paddingSizeExtraLarge),
                                  ),
                                  child: DropdownButton<String>(
                                    value: profileController.selectedFuelType,
                                    items: profileController.fuelType
                                        .map((String value) {
                                      return DropdownMenuItem<String>(
                                        value: value,
                                        child: Text(
                                          value.tr,
                                          style: textRegular.copyWith(
                                            color: Theme.of(context)
                                                .textTheme
                                                .bodyMedium!
                                                .color,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      if (value != null) {
                                        profileController.setFuelType(
                                            value, true);
                                      }
                                    },
                                    isExpanded: true,
                                    underline: const SizedBox(),
                                  ),
                                ),

                                // Bag Capacity (Optional)
                                TextFieldTitleWidget(
                                    title: 'bag_capacity'.tr),
                                TextField(
                                  controller: authController
                                      .vehicleBagCapacityController,
                                  style: textRegular.copyWith(
                                    fontSize: Dimensions.fontSizeDefault,
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color,
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  textInputAction: TextInputAction.done,
                                  decoration: _pillDecoration(
                                      context, 'enter_bag_capacity'.tr),
                                ),

                                const SizedBox(
                                    height: Dimensions.paddingSizeDefault),

                                // Air Conditioning Toggle (has_ac)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Dimensions.paddingSizeDefault,
                                    vertical: Dimensions.paddingSizeExtraSmall,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor,
                                    borderRadius: BorderRadius.circular(
                                        Dimensions.paddingSizeExtraLarge),
                                    border: Border.all(
                                        width: .7,
                                        color: Theme.of(context)
                                            .hintColor
                                            .withOpacity(.3)),
                                  ),
                                  child: SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      'has_ac'.tr,
                                      style: textMedium.copyWith(
                                        fontSize: Dimensions.fontSizeDefault,
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .color,
                                      ),
                                    ),
                                    subtitle: Text(
                                      authController.vehicleHasAc
                                          ? 'ac_working'.tr
                                          : 'ac_not_working'.tr,
                                      style: textRegular.copyWith(
                                        fontSize: Dimensions.fontSizeSmall,
                                        color: Theme.of(context).hintColor,
                                      ),
                                    ),
                                    value: authController.vehicleHasAc,
                                    activeColor: Theme.of(context).primaryColor,
                                    onChanged: (val) =>
                                        authController.setVehicleHasAc(val),
                                  ),
                                ),

                                // Vehicle Documents
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      0, Dimensions.paddingSizeDefault, 0, 0),
                                  child: DottedBorder(
                                    dashPattern: const [4, 5],
                                    borderType: BorderType.RRect,
                                    color: Theme.of(context).hintColor,
                                    radius: const Radius.circular(10),
                                    child: Container(
                                      padding: const EdgeInsets.all(
                                          Dimensions.paddingSizeSmall),
                                      width: MediaQuery.of(context).size.width,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).cardColor,
                                        borderRadius: BorderRadius.circular(
                                            Dimensions.paddingSizeExtraSmall),
                                      ),
                                      child: InkWell(
                                        onTap: () async {
                                          await profileController
                                              .pickOtherFile(false);
                                        },
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                                width: 50,
                                                child:
                                                    Image.asset(Images.upload)),
                                            Text('upload_documents'.tr),
                                            Text('upload_file'.tr,
                                                style: textRegular),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                if (profileController
                                    .listOfDocuments.isNotEmpty)
                                  ListView.builder(
                                    itemCount:
                                        profileController.listOfDocuments.length,
                                    shrinkWrap: true,
                                    padding: EdgeInsets.zero,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemBuilder: (context, index) {
                                      return InkWell(
                                        onTap: () =>
                                            profileController.removeFile(index),
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                              top: Dimensions.paddingSizeSmall),
                                          child: Container(
                                            padding: const EdgeInsets.all(
                                                Dimensions.paddingSizeDefault),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      Dimensions
                                                          .paddingSizeExtraLarge),
                                              color: Theme.of(context).cardColor,
                                              border: Border.all(
                                                  color: Theme.of(context)
                                                      .hintColor
                                                      .withOpacity(0.2)),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                    width: Dimensions
                                                        .iconSizeMedium,
                                                    child: Image.asset(
                                                        Images.clip)),
                                                const SizedBox(
                                                    width: Dimensions
                                                        .paddingSizeSmall),
                                                Expanded(
                                                  child: Text(
                                                    profileController
                                                        .listOfDocuments[index]
                                                        .files
                                                        .first
                                                        .name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const Icon(Icons.clear,
                                                    color: Colors.red, size: 20)
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),

                        // Bottom Buttons
                        Padding(
                          padding:
                              const EdgeInsets.all(Dimensions.paddingSizeLarge),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(50),
                                    ),
                                    side: BorderSide(
                                        color: Theme.of(context).primaryColor),
                                  ),
                                  onPressed: () async {
                                    await authController.saveRegistrationDraft(
                                        step: 4);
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
                                  buttonText: 'next'.tr,
                                  onPressed: () {
                                    if (profileController.selectedBrand ==
                                            null ||
                                        profileController.selectedBrand!.id ==
                                            'abc') {
                                      showCustomSnackBar(
                                          'select_vehicle_brand'.tr);
                                    } else if (profileController
                                            .selectedModel.id ==
                                        'abc') {
                                      showCustomSnackBar(
                                          'select_vehicle_model'.tr);
                                    } else if (profileController
                                            .selectedCategory.id ==
                                        'abc') {
                                      showCustomSnackBar(
                                          'select_vehicle_category'.tr);
                                    } else if (authController
                                        .vehiclePlateController.text
                                        .trim()
                                        .isEmpty) {
                                      showCustomSnackBar(
                                          'licence_plate_number_is_required'.tr);
                                    } else if (profileController.startDate ==
                                        null) {
                                      showCustomSnackBar(
                                          'expire_date_is_required'.tr);
                                    } else if (profileController
                                            .selectedFuelType ==
                                        'select_fuel_type') {
                                      showCustomSnackBar(
                                          'fuel_type_is_required'.tr);
                                    } else {
                                      Get.to(() =>
                                          const AdditionalSignUpVerificationScreen());
                                    }
                                  },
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
        });
      }),
    );
  }
}
