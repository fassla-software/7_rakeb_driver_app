import 'package:flutter/material.dart';
import 'package:flutter_switch/flutter_switch.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/common_widgets/image_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/loader_widget.dart';
import 'package:ride_sharing_user_app/features/location/controllers/location_controller.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/features/splash/controllers/splash_controller.dart';
import 'package:ride_sharing_user_app/helper/driver_map_helper.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class ProfileStatusCardWidget extends StatelessWidget {
  final ProfileController profileController;
  const ProfileStatusCardWidget({super.key, required this.profileController});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(horizontal: Dimensions.paddingSizeDefault),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(Dimensions.paddingSizeDefault),
          border: Border.all(width: .5, color: Theme.of(context).primaryColor),
        ),
        child: profileController.profileInfo != null &&
                profileController.profileInfo!.firstName != null
            ? Padding(
                padding: const EdgeInsets.all(Dimensions.paddingSize),
                child: Row(children: [
                  SizedBox(
                      child: ClipRRect(
                    borderRadius:
                        BorderRadius.circular(Dimensions.paddingSizeExtraSmall),
                    child: ImageWidget(
                      width: 40,
                      height: 40,
                      image:
                          '${Get.find<SplashController>().config!.imageBaseUrl!.profileImage}/${profileController.profileInfo!.profileImage}',
                    ),
                  )),
                  const SizedBox(width: Dimensions.paddingSizeDefault),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '${profileController.profileInfo!.firstName!}  ${profileController.profileInfo!.lastName!}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textBold.copyWith(
                                  color: Theme.of(context).primaryColor,
                                  fontSize: Dimensions.fontSizeLarge,
                                ),
                              ),
                            ),
                            if (profileController.profileInfo?.isVerified ??
                                false) ...[
                              const SizedBox(width: 4),
                              Icon(Icons.verified,
                                  color: Theme.of(context).primaryColor,
                                  size: 18),
                            ],
                          ],
                        ),
                        const SizedBox(
                            height: Dimensions.paddingSizeExtraSmall),
                        if (Get.find<SplashController>().config!.levelStatus!)
                          Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .primaryColor
                                  .withOpacity(.10),
                              borderRadius: BorderRadius.circular(
                                  Dimensions.paddingSizeExtraSmall),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 2.0,
                                horizontal: Dimensions.paddingSizeExtraSmall,
                              ),
                              child: Text(
                                profileController.profileInfo!.level != null
                                    ? profileController
                                        .profileInfo!.level!.name!
                                    : '',
                                style: textRegular.copyWith(
                                    color: Theme.of(context).primaryColor),
                              ),
                            ),
                          ),
                      ])),
                  FlutterSwitch(
                    width: 95.0,
                    height: 30.0,
                    valueFontSize: 14.0,
                    toggleSize: 28.0,
                    value: profileController.isOnline == "1",
                    borderRadius: 30.0,
                    padding: 3,
                    activeColor: Theme.of(context).primaryColor.withOpacity(.1),
                    toggleBorder: Border.all(
                        width: 5, color: Colors.white.withOpacity(.75)),
                    activeText: 'online'.tr,
                    inactiveText: 'offline'.tr,
                    activeTextColor: Get.isDarkMode
                        ? Theme.of(context).scaffoldBackgroundColor
                        : Theme.of(context).primaryColor,
                    showOnOff: true,
                    activeTextFontWeight: FontWeight.w700,
                    toggleColor: Colors.green,
                    onToggle: (val) async {
                      if (val &&
                          (profileController.profileInfo?.hasExpiredDocuments ??
                              false)) {
                        Get.dialog(
                          AlertDialog(
                            title: Text('account_paused_title'.tr,
                                style: textBold),
                            content: Text('documents_expired_update_required'.tr,
                                style: textRegular),
                            actions: [
                              TextButton(
                                onPressed: () => Get.back(),
                                child: Text('ok'.tr),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      if (val && await profileController.needsDailySelfie()) {
                        Get.dialog(
                          AlertDialog(
                            title: Text('daily_selfie_title'.tr, style: textBold),
                            content: Text('daily_selfie_message'.tr,
                                style: textRegular),
                            actions: [
                              TextButton(
                                onPressed: () => Get.back(),
                                child: Text('cancel'.tr),
                              ),
                              ElevatedButton(
                                onPressed: () async {
                                  Get.back();
                                  final bool verified = await profileController
                                      .captureAndVerifyDailySelfie();
                                  // Selfie done: carry on going online, the
                                  // driver doesn't have to switch again.
                                  if (verified &&
                                      profileController.isOnline != '1') {
                                    await _switchOnlineStatus(
                                        profileController, true);
                                  }
                                },
                                child: Text('take_selfie'.tr),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      await _switchOnlineStatus(profileController, val);
                    },
                  ),
                ]),
              )
            : const SizedBox(),
      ),
    );
  }
  static Future<void> _switchOnlineStatus(
      ProfileController profileController, bool val) async {
    Future<void> send() async {
      Get.dialog(const LoaderWidget(), barrierDismissible: false);
      final Response value = await profileController.profileOnlineOffline(val);
      if (value.statusCode == 200) {
        if (Get.isDialogOpen ?? false) Get.back();
        // Online now: show the map with the trip requests right away.
        if (val && profileController.isOnline == '1') {
          DriverMapHelper.onWentOnline();
        }
      }
    }

    if (GetPlatform.isIOS) {
      await send();
    } else {
      Get.find<LocationController>().checkPermission(() async {
        await send();
      });
    }
  }
}

