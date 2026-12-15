import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:ride_sharing_user_app/common_widgets/expandable_bottom_sheet.dart';
import 'package:ride_sharing_user_app/common_widgets/sos_sheet_widget.dart';
import 'package:ride_sharing_user_app/localization/localization_controller.dart';
import 'package:ride_sharing_user_app/features/dashboard/screens/dashboard_screen.dart';
import 'package:ride_sharing_user_app/features/location/controllers/location_controller.dart';
import 'package:ride_sharing_user_app/features/map/controllers/map_controller.dart';
import 'package:ride_sharing_user_app/features/map/widgets/custom_icon_card_widget.dart';
import 'package:ride_sharing_user_app/features/map/widgets/driver_header_info_widget.dart';
import 'package:ride_sharing_user_app/features/map/widgets/expendale_bottom_sheet_widget.dart';
import 'package:ride_sharing_user_app/features/profile/screens/profile_screen.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';
import 'package:ride_sharing_user_app/features/ride/screens/ride_request_list_screen.dart';
import 'package:ride_sharing_user_app/helper/driver_map_helper.dart';
import 'package:ride_sharing_user_app/theme/theme_controller.dart';
import 'package:ride_sharing_user_app/util/app_constants.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class MapScreen extends StatefulWidget {
  final String fromScreen;
  const MapScreen({super.key, this.fromScreen = 'home'});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  final MapController _mapController = MapController();
  GlobalKey<ExpandableBottomSheetState> key =
      GlobalKey<ExpandableBottomSheetState>();
  @override
  void initState() {
    super.initState();
    DriverMapHelper.mapOpened();
    WidgetsBinding.instance.addObserver(this);
    _findingCurrentRoute();
  }

  _findingCurrentRoute() async {
    Get.find<RideController>().updateRoute(false, notify: false);
    final hasOngoing = Get.find<RideController>().ongoingTrip != null &&
        Get.find<RideController>().ongoingTrip!.isNotEmpty &&
        (Get.find<RideController>().ongoingTrip![0].currentStatus ==
                'ongoing' ||
            // Get.find<RideController>().ongoingTrip![0].currentStatus ==
            //     'accepted' ||
            // Get.find<RideController>().ongoingTrip![0].currentStatus ==
            //     'scheduled_assigned' ||
            Get.find<RideController>().ongoingTrip![0].currentStatus ==
                'driver_schedule_accept' ||
            (Get.find<RideController>().ongoingTrip![0].currentStatus ==
                    'completed' &&
                Get.find<RideController>().ongoingTrip![0].paymentStatus ==
                    'unpaid'));
    if (Get.find<RiderMapController>().currentRideState != RideState.pending &&
        !hasOngoing) {
      Get.find<RiderMapController>()
          .setRideCurrentState(RideState.initial, notify: false);
    }
    Get.find<RideController>()
        .getCurrentRideStatus(
            froDetails: true, isUpdate: false, fromMapScreen: true)
        .then((response) {
      if (!mounted) return;

      bool hasOngoing = false;
      if (response.statusCode == 200 &&
          Get.find<RideController>().tripDetail != null) {
        final currentStatus =
            Get.find<RideController>().tripDetail!.currentStatus;
        final paymentStatus =
            Get.find<RideController>().tripDetail!.paymentStatus;
        if (currentStatus == 'accepted' ||
            currentStatus == 'ongoing' ||
            // currentStatus == 'driver_schedule_accept' ||
            (currentStatus == 'completed' && paymentStatus == 'unpaid')) {
          hasOngoing = true;
          Get.find<RiderMapController>().setSheetHeight(450, true);
          Get.find<RiderMapController>().setMarkersInitialPosition();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            key.currentState?.expand();
          });
        }
      }

      if (!hasOngoing) {
        if (Get.find<RiderMapController>().currentRideState !=
            RideState.pending) {
          Get.find<RiderMapController>()
              .setRideCurrentState(RideState.initial, notify: false);
          // Keep the "stay online" part and its buttons (trip requests,
          // refresh) open; at 0 the sheet was folded away and drivers
          // couldn't find their requests.
          Get.find<RiderMapController>().setSheetHeight(400, true);
        }

        Get.find<RideController>()
            .getPendingRideRequestList(1)
            .then((value) async {
          if (!mounted) return;
          if (value.statusCode == 200) {
            final rideController = Get.find<RideController>();
            if (rideController.getPendingRideRequestModel != null &&
                rideController.getPendingRideRequestModel!.data != null &&
                rideController.getPendingRideRequestModel!.data!.isNotEmpty) {
              Get.find<RiderMapController>()
                  .setRideCurrentState(RideState.pending, notify: true);
              Get.find<RiderMapController>().setSheetHeight(450, true);
              rideController.tripDetail =
                  rideController.getPendingRideRequestModel!.data![0];
              rideController.update();
              Get.find<RiderMapController>().setMarkersInitialPosition();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                key.currentState?.expand();
              });
            }
          }
        });
      } else {
        Get.find<RiderMapController>().setMarkersInitialPosition();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          key.currentState?.expand();
        });
      }
    });
    Get.find<LocationController>().getCurrentLocation(
        mapController: _mapController,
        isAnimate:
            Get.find<RiderMapController>().currentRideState.name == 'initial');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Get.find<RideController>().getCurrentRideStatus(froDetails: true, isUpdate: false,fromMapScreen: true);
    }
  }

  @override
  void dispose() {
    DriverMapHelper.mapClosed();
    if (Get.isRegistered<RiderMapController>() &&
        Get.find<RiderMapController>().mapController == _mapController) {
      Get.find<RiderMapController>().mapController = null;
    }
    _mapController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: Navigator.canPop(context),
      onPopInvokedWithResult: (res, val) {
        if (res) {
          Get.find<RideController>().getOngoingParcelList();
          Get.find<RideController>().getLastTrip();
          Get.find<RideController>().updateRoute(true, notify: true);
        } else {
          Get.offAll(() => const DashboardScreen());
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: GetBuilder<RiderMapController>(builder: (riderMapController) {
          return GetBuilder<RideController>(builder: (rideController) {
            return ExpandableBottomSheet(
              key: key,
              persistentContentHeight: riderMapController.sheetHeight,
              background: GetBuilder<RideController>(builder: (rideController) {
                return Stack(children: [
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: (riderMapController.sheetHeight - 20)
                          .clamp(0.0, double.infinity),
                    ),
                    child: RepaintBoundary(
                      key: riderMapController.mapBoundaryKey,
                      child: FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: (rideController.tripDetail != null &&
                                rideController.tripDetail!.pickupCoordinates !=
                                    null)
                            ? LatLng(
                                rideController.tripDetail!.pickupCoordinates!
                                    .coordinates![1],
                                rideController.tripDetail!.pickupCoordinates!
                                    .coordinates![0],
                              )
                            : Get.find<LocationController>().initialPosition,
                        initialZoom: 14,
                        minZoom: 0,
                        maxZoom: AppConstants.mapZoom,
                        onMapReady: () {
                          riderMapController.mapController = _mapController;
                          if (riderMapController.currentRideState.name !=
                              'initial') {
                            if (riderMapController.currentRideState.name ==
                                    'accepted' ||
                                riderMapController.currentRideState.name ==
                                    'ongoing') {
                              Get.find<RideController>().remainingDistance(
                                  Get.find<RideController>().tripDetail!.id!,
                                  mapBound: true);
                            } else {
                              riderMapController
                                  .getPickupToDestinationPolyline();
                            }
                          }
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.rakebdriver.hwilo',
                        ),
                        PolylineLayer(polylines: riderMapController.polylines),
                        MarkerLayer(markers: riderMapController.markers),
                      ],
                    ),
                    ),
                  ),
                  InkWell(
                    onTap: () => Get.to(const ProfileScreen()),
                    child: const DriverHeaderInfoWidget(),
                  ),
                  // SOS while a trip is accepted or ongoing.
                  if (riderMapController.currentRideState ==
                          RideState.accepted ||
                      riderMapController.currentRideState ==
                          RideState.ongoing)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 120,
                      left: Get.find<LocalizationController>().isLtr
                          ? Dimensions.paddingSizeDefault
                          : null,
                      right: Get.find<LocalizationController>().isLtr
                          ? null
                          : Dimensions.paddingSizeDefault,
                      child: SosButtonWidget(
                        tripSummary: rideController.tripDetail == null
                            ? null
                            : '${'pickup'.tr}: ${rideController.tripDetail?.pickupAddress ?? ''}\n'
                                '${'destination'.tr}: ${rideController.tripDetail?.destinationAddress ?? ''}',
                      ),
                    ),
                  Positioned(
                      bottom: math.max(Get.width * 0.87,
                          riderMapController.sheetHeight + 70),
                      right: 0,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: GetBuilder<LocationController>(
                            builder: (locationController) {
                          return CustomIconCardWidget(
                            title: '',
                            index: 5,
                            icon: riderMapController.isTrafficEnable
                                ? Images.trafficOnlineIcon
                                : Images.trafficOfflineIcon,
                            iconColor: riderMapController.isTrafficEnable
                                ? Theme.of(context)
                                    .colorScheme
                                    .secondaryContainer
                                : Theme.of(context).hintColor,
                            onTap: () => riderMapController.toggleTrafficView(),
                          );
                        }),
                      )),
                  Positioned(
                      bottom: math.max(Get.width * 0.73,
                          riderMapController.sheetHeight + 10),
                      right: 0,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: GetBuilder<LocationController>(
                            builder: (locationController) {
                          return CustomIconCardWidget(
                            iconColor: Theme.of(context).primaryColor,
                            title: '',
                            index: 5,
                            icon: Images.currentLocation,
                            onTap: () async {
                              await locationController.getCurrentLocation(
                                  mapController: _mapController,
                                  isAnimate: true,
                                  callZone: false);
                            },
                          );
                        }),
                      )),
                  Positioned(
                      child: Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      onTap: () {
                        Get.find<RideController>()
                            .updateRoute(true, notify: true);
                        Get.off(() => const DashboardScreen());
                      },
                      onHorizontalDragEnd: (DragEndDetails details) {
                        _onHorizontalDrag(details);
                        Get.find<RideController>()
                            .updateRoute(true, notify: true);
                        Get.off(() => const DashboardScreen());
                      },
                      child: Stack(children: [
                        SizedBox(
                            width: Dimensions.iconSizeExtraLarge,
                            child: Image.asset(
                              Images.mapToHomeIcon,
                              color: Theme.of(context).primaryColor,
                            )),
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: 5,
                          right: 5,
                          child: SizedBox(
                              width: 15,
                              child: Image.asset(
                                Images.homeSmallIcon,
                                color: Theme.of(context).colorScheme.shadow,
                              )),
                        )
                      ]),
                    ),
                  )),
                ]);
              }),
              persistentHeader: SizedBox(
                  height: 50,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child:
                          GetBuilder<RideController>(builder: (rideController) {
                        return InkWell(
                          onTap: () => Get.to(() => const RideRequestScreen()),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              borderRadius: BorderRadius.circular(
                                  Dimensions.paddingSizeExtraLarge),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Dimensions.paddingSizeDefault,
                                vertical: Dimensions.paddingSizeSmall,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                      height: Dimensions.iconSizeSmall,
                                      child: Image.asset(Images.reqListIcon)),
                                  const SizedBox(
                                      width: Dimensions.paddingSizeSmall),
                                  Text(
                                    '${rideController.getPendingRideRequestModel?.totalSize ?? 0} ${'more_request'.tr}',
                                    style: textRegular.copyWith(
                                        color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      })),
                    ],
                  )),
              expandableContent: Builder(builder: (context) {
                return Column(mainAxisSize: MainAxisSize.max, children: [
                  RiderBottomSheetWidget(expandableKey: key),
                  SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
                ]);
              }),
            );
          });
        }),
      ),
    );
  }

  void _onHorizontalDrag(DragEndDetails details) {
    if (details.primaryVelocity == 0)
      return; // user have just tapped on screen (no dragging)

    if (details.primaryVelocity!.compareTo(0) == -1) {
    } else {}
  }
}
