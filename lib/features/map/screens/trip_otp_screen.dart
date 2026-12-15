import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter/services.dart';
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
    if (tripId == null || rideController.isPinVerificationLoading) return;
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
                  TripPinInput(
                    controller: _pinController,
                    onChanged: rideController.updateVerificationCode,
                    onCompleted: (_) => _startTrip(rideController),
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


/// Four boxes for the trip PIN. One hidden text field holds the code and the
/// boxes are drawn from it, so each typed digit always lands in the next box
/// and backspace always clears the last one. Arabic digits (٠-٩) are turned
/// into 0-9 so the server gets the code it expects.
class TripPinInput extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onCompleted;
  final int length;
  const TripPinInput({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onCompleted,
    this.length = 4,
  });

  @override
  State<TripPinInput> createState() => _TripPinInputState();
}

class _TripPinInputState extends State<TripPinInput> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _focusNode.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focusNode.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _onChanged(String value) {
    widget.onChanged(value);
    if (value.length == widget.length) {
      widget.onCompleted(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String code = widget.controller.text;
    final bool focused = _focusNode.hasFocus;

    return Directionality(
      // Digits are always typed left to right, also in Arabic.
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 64,
        child: Stack(children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(widget.length, (index) {
              final bool filled = index < code.length;
              final bool current = focused &&
                  (index == code.length ||
                      (code.length == widget.length &&
                          index == widget.length - 1));
              return AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 60,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: filled || current
                      ? theme.primaryColor.withOpacity(.12)
                      : theme.disabledColor.withOpacity(.125),
                  border: Border.all(
                    width: 1.5,
                    color: current || filled
                        ? theme.primaryColor
                        : theme.disabledColor.withOpacity(.25),
                  ),
                ),
                child: Text(
                  filled ? code[index] : '',
                  style: textBold.copyWith(fontSize: 24),
                ),
              );
            }),
          ),
          // The real input sits on top of the boxes, invisible, so tapping
          // any box opens the keyboard.
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                autofocus: true,
                keyboardType: TextInputType.number,
                showCursor: false,
                enableInteractiveSelection: false,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: widget.length,
                inputFormatters: [
                  _DigitsOnlyFormatter(),
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                ),
                onChanged: _onChanged,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _DigitsOnlyFormatter extends TextInputFormatter {
  static const String _arabic = '٠١٢٣٤٥٦٧٨٩';
  static const String _persian = '۰۱۲۳۴۵۶۷۸۹';

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final StringBuffer digits = StringBuffer();
    for (final int rune in newValue.text.runes) {
      final String char = String.fromCharCode(rune);
      int index = _arabic.indexOf(char);
      if (index < 0) index = _persian.indexOf(char);
      if (index >= 0) {
        digits.write(index);
      } else if (RegExp(r'[0-9]').hasMatch(char)) {
        digits.write(char);
      }
    }
    final String text = digits.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
