import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/features/home/screens/destination_picker_screen.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class DestinationModeCardWidget extends StatelessWidget {
  const DestinationModeCardWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ProfileController>(builder: (profileController) {
      final info = profileController.profileInfo;
      if (info == null) return const SizedBox();

      final bool isActive = info.details?.destinationModeEnabled ?? false;
      final bool canUseToday = info.canUseDestinationToday ?? true;
      final String? address = info.details?.destinationAddress;

      return Container(
        margin: const EdgeInsets.symmetric(
          horizontal: Dimensions.paddingSizeDefault,
          vertical: Dimensions.paddingSizeSmall,
        ),
        padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(Dimensions.radiusDefault),
          border: Border.all(
            color: isActive
                ? Theme.of(context).primaryColor
                : Theme.of(context).hintColor.withOpacity(0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (isActive
                        ? Theme.of(context).primaryColor
                        : Theme.of(context).hintColor)
                    .withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.near_me_rounded,
                color: isActive
                    ? Theme.of(context).primaryColor
                    : Theme.of(context).hintColor,
              ),
            ),
            const SizedBox(width: Dimensions.paddingSizeDefault),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'destination_mode'.tr,
                    style: textBold.copyWith(
                      fontSize: Dimensions.fontSizeDefault,
                      color: Theme.of(context).textTheme.bodyMedium!.color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isActive
                        ? (address != null && address.isNotEmpty
                            ? address
                            : 'destination_active_subtitle'.tr)
                        : (canUseToday
                            ? 'destination_once_a_day_hint'.tr
                            : 'destination_limit_reached'.tr),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textRegular.copyWith(
                      fontSize: Dimensions.fontSizeSmall,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Dimensions.paddingSizeSmall),
            if (profileController.destinationLoading)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (isActive)
              TextButton(
                onPressed: () =>
                    profileController.toggleDestinationMode(enabled: false),
                child: Text(
                  'turn_off'.tr,
                  style: textBold.copyWith(
                      color: Theme.of(context).colorScheme.error),
                ),
              )
            else if (canUseToday)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () => Get.to(() => const DestinationPickerScreen()),
                child: Text('set_destination'.tr),
              )
            else
              Icon(Icons.lock_clock, color: Theme.of(context).hintColor),
          ],
        ),
      );
    });
  }
}
