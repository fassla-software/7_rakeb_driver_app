import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:ride_sharing_user_app/common_widgets/app_bar_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/image_widget.dart';
import 'package:ride_sharing_user_app/features/chat/controllers/chat_controller.dart';
import 'package:ride_sharing_user_app/features/map/controllers/otp_time_count_Controller.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';
import 'package:ride_sharing_user_app/features/splash/controllers/splash_controller.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

/// Full screen where the driver types the 4-digit trip PIN the customer
/// gives him, to start the trip. Opened by the driver from the map's bottom
/// sheet once he reaches the customer (never by itself on accept).
class TripOtpScreen extends StatefulWidget {
  const TripOtpScreen({super.key});

  static bool _isOpen = false;

  static Future<void> open() async {
    if (_isOpen) return;
    _isOpen = true;
    try {
      await Get.to(() => const TripOtpScreen());
    } finally {
      _isOpen = false;
    }
  }

  @override
  State<TripOtpScreen> createState() => _TripOtpScreenState();
}

class _TripOtpScreenState extends State<TripOtpScreen> {
  final TextEditingController _pinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Clear any old code after the first frame: clearing it calls update(),
    // which must not happen while the screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Get.find<RideController>().clearVerificationCode();
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _startTrip(RideController rideController) async {
    final tripId = rideController.tripDetail?.id;
    if (tripId == null) return;
    if (rideController.verificationCode.length != 4) {
      showCustomSnackBar('pin_code_is_required'.tr);
      return;
    }
    FocusScope.of(context).unfocus();
    final response = await rideController.matchOtp(
      tripId,
      rideController.verificationCode,
    );
    if (!mounted) return;
    if (response.statusCode == 200) {
      Navigator.of(context).pop();
    } else {
      _pinController.clear();
      rideController.clearVerificationCode();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBarWidget(title: 'trip_pin_title'.tr, regularAppbar: true),
      body: GetBuilder<RideController>(builder: (rideController) {
        final trip = rideController.tripDetail;
        final customer = trip?.customer;
        final customerName = [customer?.firstName, customer?.lastName]
            .whereType<String>()
            .where((part) => part.trim().isNotEmpty)
            .join(' ');

        return SafeArea(
          child: Column(children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Dimensions.paddingSizeLarge),
                child: Column(children: [
                  if (customer != null)
                    Container(
                      padding:
                          const EdgeInsets.all(Dimensions.paddingSizeSmall),
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(Dimensions.paddingSizeSmall),
                        border: Border.all(
                          width: .75,
                          color: theme.hintColor.withOpacity(0.25),
                        ),
                      ),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(100),
                          child: ImageWidget(
                            width: 48,
                            height: 48,
                            image: customer.profileImage != null
                                ? '${Get.find<SplashController>().config!.imageBaseUrl!.profileImageCustomer}'
                                    '/${customer.profileImage}'
                                : '',
                          ),
                        ),
                        const SizedBox(width: Dimensions.paddingSizeSmall),
                        Expanded(
                          child: Text(
                            customerName.isNotEmpty
                                ? customerName
                                : 'customer'.tr,
                            style: textBold.copyWith(
                                fontSize: Dimensions.fontSizeDefault),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        InkWell(
                          onTap: () => Get.find<ChatController>().createChannel(
                            customer.id!,
                            tripId: trip?.id,
                          ),
                          child: SizedBox(
                            width: Dimensions.iconSizeLarge,
                            child: Image.asset(Images.customerMessage),
                          ),
                        ),
                        const SizedBox(width: Dimensions.paddingSizeDefault),
                        InkWell(
                          onTap: () async {
                            final phone =
                                customer.phone?.replaceAll('+200', '+20');
                            await Get.find<SplashController>()
                                .sendMailOrCall('tel:$phone', false);
                          },
                          child: SizedBox(
                            width: Dimensions.iconSizeLarge,
                            child: Image.asset(Images.customerCall),
                          ),
                        ),
                      ]),
                    ),
                  const SizedBox(height: Dimensions.paddingSizeExtraLarge),
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.primaryColor.withOpacity(0.12),
                    ),
                    child: Icon(Icons.lock_outline_rounded,
                        size: 44, color: theme.primaryColor),
                  ),
                  const SizedBox(height: Dimensions.paddingSizeLarge),
                  Text(
                    'trip_pin_heading'.tr,
                    style: textBold.copyWith(
                        fontSize: Dimensions.fontSizeExtraLarge),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: Dimensions.paddingSizeSmall),
                  Text(
                    'trip_pin_subtitle'.tr,
                    style: textRegular.copyWith(
                      fontSize: Dimensions.fontSizeDefault,
                      color: theme.hintColor,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: Dimensions.paddingSizeLarge),
                  GetBuilder<OtpTimeCountController>(
                    builder: (otpTimeController) {
                      if (otpTimeController.currentState != 0) {
                        return Text(
                          'please_hold_on_a_little_more'.tr,
                          style: textBold.copyWith(color: theme.primaryColor),
                        );
                      }
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Dimensions.paddingSizeDefault,
                          vertical: Dimensions.paddingSizeExtraSmall,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(100),
                          color: theme.hintColor.withOpacity(.085),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(
                            '${otpTimeController.min.toString().padLeft(2, '0')}:'
                            '${otpTimeController.sec.toString().padLeft(2, '0')}',
                            style: textBold,
                          ),
                          const SizedBox(width: Dimensions.paddingSizeSmall),
                          Image.asset(Images.clockIcon, height: 17, width: 17),
                        ]),
                      );
                    },
                  ),
                  const SizedBox(height: Dimensions.paddingSizeExtraLarge),
                  // Digits are always typed left to right, also in Arabic.
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: PinCodeTextField(
                      length: 4,
                      appContext: context,
                      controller: _pinController,
                      autoFocus: true,
                      obscureText: false,
                      showCursor: true,
                      keyboardType: TextInputType.number,
                      animationType: AnimationType.fade,
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      textStyle: textBold.copyWith(fontSize: 24),
                      pinTheme: PinTheme(
                        shape: PinCodeFieldShape.box,
                        fieldHeight: 64,
                        fieldWidth: 60,
                        borderWidth: 1.5,
                        borderRadius: BorderRadius.circular(14),
                        selectedColor: theme.primaryColor,
                        selectedFillColor: theme.primaryColor.withOpacity(.12),
                        inactiveFillColor:
                            theme.disabledColor.withOpacity(.125),
                        inactiveColor: theme.disabledColor.withOpacity(.25),
                        activeColor: theme.primaryColor,
                        activeFillColor: theme.primaryColor.withOpacity(.12),
                      ),
                      animationDuration: const Duration(milliseconds: 300),
                      backgroundColor: Colors.transparent,
                      enableActiveFill: true,
                      onChanged: rideController.updateVerificationCode,
                      onCompleted: (_) => _startTrip(rideController),
                      beforeTextPaste: (text) => true,
                    ),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Dimensions.paddingSizeLarge),
              child: rideController.isPinVerificationLoading
                  ? const SizedBox(
                      height: 45,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : ButtonWidget(
                      buttonText: 'start_trip'.tr,
                      radius: Dimensions.paddingSizeSmall,
                      onPressed: () => _startTrip(rideController),
                    ),
            ),
          ]),
        );
      }),
    );
  }
}
