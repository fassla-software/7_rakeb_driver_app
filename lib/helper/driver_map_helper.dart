import 'package:get/get.dart';
import 'package:ride_sharing_user_app/features/map/controllers/map_controller.dart';
import 'package:ride_sharing_user_app/features/map/screens/map_screen.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';

/// Opens the driver's map (the screen with "stay online" and the trip
/// requests). Drivers could only reach it through the small tab on the side
/// of the home screen and didn't find it, so it now opens by itself when the
/// driver is online.
class DriverMapHelper {
  static int _openMaps = 0;
  static bool get isMapOpen => _openMaps > 0;
  static void mapOpened() => _openMaps++;
  static void mapClosed() => _openMaps = _openMaps > 0 ? _openMaps - 1 : 0;
  static bool _opening = false;
  static bool _autoOpened = false;

  /// Same steps as the side tab: load the current trip state, then open.
  static Future<void> open() async {
    if (isMapOpen || _opening) return;
    _opening = true;
    try {
      final RideController rideController = Get.find<RideController>();
      final Response res = await rideController
          .getRideDetails(rideController.rideId ?? '1', fromHomeScreen: true);
      if (res.statusCode == 403) {
        // Without a waiting request this used to ask the server for trip "1"
        // and showed its "No trips near you" error every time the map opened.
        final String? rideId = rideController.rideId;
        final Response? pendingRes = rideId == null
            ? null
            : await rideController.getRideDetailBeforeAccept(rideId,
                showError: false);
        if (pendingRes?.statusCode == 200) {
          Get.find<RiderMapController>().getPickupToDestinationPolyline();
          Get.find<RiderMapController>().setRideCurrentState(RideState.pending);
          Get.find<RiderMapController>().setSheetHeight(450, true);
        } else {
          Get.find<RiderMapController>().setRideCurrentState(RideState.initial);
        }
      } else if (rideController.tripDetail?.currentStatus == 'returning' ||
          rideController.tripDetail?.currentStatus == 'returned') {
        Get.find<RiderMapController>().setRideCurrentState(RideState.initial);
      }
      if (!isMapOpen) {
        await Get.to(() => const MapScreen());
      }
    } finally {
      _opening = false;
    }
  }

  /// Opens the map once per app launch when the driver is online and can
  /// work (has a subscription). Going back to home doesn't reopen it.
  static Future<void> openWhenOnline() async {
    if (_autoOpened || isMapOpen) return;
    final ProfileController profile = Get.find<ProfileController>();
    if (profile.isOnline != '1') return;
    final int? subscription = profile.subscriptionStatus;
    if (subscription == null || subscription == 0) return;
    if (Get.isDialogOpen ?? false) return;
    _autoOpened = true;
    await open();
  }

  /// The driver just went online: open the map right away.
  static Future<void> onWentOnline() async {
    _autoOpened = true;
    await open();
  }
}
