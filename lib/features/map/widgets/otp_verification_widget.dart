import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/expandable_bottom_sheet.dart';
import 'package:ride_sharing_user_app/features/map/controllers/otp_time_count_Controller.dart';
import 'package:ride_sharing_user_app/features/map/screens/trip_otp_screen.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';
import 'package:ride_sharing_user_app/localization/localization_controller.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/util/styles.dart';
import 'dart:math' as math;

class OtpVerificationWidget extends StatefulWidget {
  final bool fromOtp;
  final GlobalKey<ExpandableBottomSheetState> expandableKey;
  const OtpVerificationWidget(
      {super.key, this.fromOtp = true, required this.expandableKey});

  @override
  State<OtpVerificationWidget> createState() => _OtpVerificationWidgetState();
}

class _OtpVerificationWidgetState extends State<OtpVerificationWidget> {
  @override
  void initState() {
    Get.find<OtpTimeCountController>().startCountingState();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<RideController>(builder: (rideController) {
      return GetBuilder<OtpTimeCountController>(builder: (otpTimeController) {
        return Column(children: [
          widget.fromOtp
              ? Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Dimensions.paddingSizeSmall,
                      vertical: Dimensions.paddingSizeExtraSmall,
                    ),
                    margin: const EdgeInsets.symmetric(
                        horizontal: Dimensions.paddingSizeLarge),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      color: Theme.of(context).hintColor.withOpacity(.085),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                          '${otpTimeController.min.toString().padLeft(2, '0')}:${otpTimeController.sec.toString().padLeft(2, '0')}',
                          style: textBold),
                      const SizedBox(width: Dimensions.paddingSizeSmall),
                      Image.asset(Images.clockIcon, height: 17, width: 17),
                    ]),
                  ),
                )
              : const SizedBox(height: Dimensions.paddingSizeExtraSmall),
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: Dimensions.paddingSizeSignUp),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius:
                  BorderRadius.circular(Dimensions.paddingSizeDefault),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              otpTimeController.currentState == 0
                  ? Text('enter_trip_otp'.tr,
                      style:
                          textBold.copyWith(fontSize: Dimensions.fontSizeLarge))
                  : Text('did_customer_arrived'.tr,
                      style: textBold.copyWith(
                          fontSize: Dimensions.fontSizeDefault)),
              otpTimeController.currentState == 0
                  ? Text('collect_the_otp_from_customer'.tr,
                      style: textRegular.copyWith(),
                      textAlign: TextAlign.center)
                  : Text('please_hold_on_a_little_more'.tr,
                      style: textBold.copyWith(
                        color: Theme.of(context).primaryColor,
                        fontSize: Dimensions.fontSizeDefault,
                      )),
              // The PIN is typed on its own full screen, not in this sheet.
              Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: Dimensions.paddingSizeDefault),
                child: ButtonWidget(
                  buttonText: 'enter_trip_pin'.tr,
                  icon: Icons.lock_outline_rounded,
                  radius: Dimensions.paddingSizeSmall,
                  onPressed: () => TripOtpScreen.open(),
                ),
              ),
            ]),
          ),
        ]);
      });
    });
  }
}
