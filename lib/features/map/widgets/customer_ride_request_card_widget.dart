import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/features/auth/controllers/auth_controller.dart';
import 'package:ride_sharing_user_app/features/schedule/controllers/schedule_controller.dart';
import 'package:ride_sharing_user_app/features/schedule/screens/schedule_screen.dart';
import 'package:ride_sharing_user_app/helper/date_converter.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/util/styles.dart';
import 'package:ride_sharing_user_app/features/dashboard/screens/dashboard_screen.dart';
import 'package:ride_sharing_user_app/features/map/controllers/map_controller.dart';
import 'package:ride_sharing_user_app/features/map/screens/map_screen.dart';
import 'package:ride_sharing_user_app/features/map/widgets/bid_accepting_dialog_widget.dart';
import 'package:ride_sharing_user_app/features/map/widgets/bidding_dialog_widget.dart';
import 'package:ride_sharing_user_app/features/map/widgets/customer_info_widget.dart';
import 'package:ride_sharing_user_app/features/map/widgets/route_widget.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';
import 'package:ride_sharing_user_app/features/ride/domain/models/trip_details_model.dart';
import 'package:ride_sharing_user_app/features/ride/widgets/trip_extra_badges_widget.dart';
import 'package:ride_sharing_user_app/features/splash/controllers/splash_controller.dart';
import 'package:ride_sharing_user_app/features/trip/screens/payment_received_screen.dart';
import 'package:ride_sharing_user_app/features/trip/screens/review_this_customer_screen.dart';
import 'package:ride_sharing_user_app/common_widgets/confirmation_dialog_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';

class CustomerRideRequestCardWidget extends StatelessWidget {
  final TripDetail rideRequest;
  final bool fromList;
  final String? pickupTime;
  final bool fromParcel;
  final int? index;
  const CustomerRideRequestCardWidget(
      {super.key,
      required this.rideRequest,
      this.fromList = false,
      this.pickupTime,
      this.fromParcel = false,
      this.index});

  @override
  Widget build(BuildContext context) {
    print(rideRequest.createdAt ?? '');
    String firstRoute = '';
    String secondRoute = '';
    List<dynamic> extraRoute = [];
    if (rideRequest.intermediateAddresses != null &&
        rideRequest.intermediateAddresses != '[[, ]]') {
      extraRoute = jsonDecode(rideRequest.intermediateAddresses!);
      if (extraRoute.isNotEmpty) {
        firstRoute = extraRoute[0];
      }
      if (extraRoute.isNotEmpty && extraRoute.length > 1) {
        secondRoute = extraRoute[1];
      }
    }
    bool bidOn = Get.find<SplashController>().config!.bidOnFare!;

    return !fromList
        ? GetBuilder<RideController>(builder: (rideController) {
            return InkWell(
              onTap: () {
                if (fromParcel) {
                  Get.find<RiderMapController>()
                      .setRideCurrentState(RideState.ongoing);
                  Get.find<RideController>()
                      .getRideDetails(rideRequest.id!)
                      .then((value) {
                    if (value.statusCode == 200) {
                      Get.find<RideController>()
                          .updateRoute(false, notify: true);
                      Get.to(() => const MapScreen(fromScreen: 'splash'));
                    }
                  });
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimensions.paddingSizeDefault,
                  vertical: Dimensions.paddingSizeExtraSmall,
                ),
                child: Container(
                  padding: const EdgeInsets.all(Dimensions.paddingSizeSmall),
                  decoration: BoxDecoration(
                    color: Theme.of(Get.context!).cardColor,
                    borderRadius:
                        BorderRadius.circular(Dimensions.paddingSizeDefault),
                    border: Border.all(
                        color: Theme.of(Get.context!).primaryColor, width: .35),
                    boxShadow: [
                      BoxShadow(
                        color:
                            Theme.of(Get.context!).primaryColor.withOpacity(.1),
                        blurRadius: 1,
                        spreadRadius: 1,
                        offset: const Offset(0, 0),
                      )
                    ],
                  ),
                  child: Column(children: [
                    if (!fromParcel)
                      Text(
                        'swipe_to_reject'.tr,
                        style: textRegular.copyWith(
                            color: Theme.of(Get.context!).primaryColor),
                      ),
                    Text(
                      '${'total_distance'.tr} : ${rideRequest.estimatedDistance?.toStringAsFixed(2) ?? '0'} km',
                      style: textRegular.copyWith(
                          color: Theme.of(Get.context!).primaryColor),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: Dimensions.paddingSizeDefault),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'trip_type'.tr,
                              style: textRegular.copyWith(
                                  color: Theme.of(Get.context!).primaryColor),
                            ),
                            const SizedBox(
                                width: Dimensions.paddingSizeExtraSmall),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Dimensions.paddingSizeSmall,
                                vertical: Dimensions.paddingSizeExtraSmall,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).primaryColor,
                                borderRadius: BorderRadius.circular(
                                    Dimensions.paddingSizeExtraSmall),
                              ),
                              child: Text(
                                !(rideRequest.isScheduled ?? false)
                                    ? "ride_request".tr
                                    : "schedule_trip".tr,
                                style: textRegular.copyWith(
                                    color: Theme.of(Get.context!).cardColor),
                              ),
                            ),
                          ]),
                    ),
                    TripExtraBadgesWidget(tripDetail: rideRequest),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "this_trip_start_at".tr,
                          style: textRegular,
                        ),
                        Text(
                          DateConverter.formatDate(
                              DateTime.parse(rideRequest.createdAt ?? "")),
                          style: textRegular.copyWith(
                              color: Theme.of(Get.context!).primaryColor),
                        )
                      ],
                    ),
                    SizedBox(
                      height: Dimensions.paddingSizeSmall,
                    ),
                    RouteWidget(
                      fromCard: true,
                      pickupAddress: rideRequest.pickupAddress!,
                      destinationAddress: rideRequest.destinationAddress!,
                      pickupCoords: rideRequest.pickupCoordinates?.coordinates,
                      destinationCoords:
                          rideRequest.destinationCoordinates?.coordinates,
                      extraOne: firstRoute,
                      extraTwo: secondRoute,
                      entrance: rideRequest.entrance ?? '',
                    ),
                    if (rideRequest.customer != null)
                      CustomerInfoWidget(
                        fromTripDetails: false,
                        customer: rideRequest.customer!,
                        fare: rideRequest.estimatedFare!,
                        customerRating: rideRequest.customerAvgRating!,
                      ),
                    Get.find<RideController>().matchedMode != null
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: Dimensions.paddingSizeDefault),
                            child: Row(children: [
                              Icon(
                                Icons.arrow_forward_outlined,
                                color: Theme.of(Get.context!).primaryColor,
                                size: Dimensions.iconSizeMedium,
                              ),
                              const SizedBox(
                                  width: Dimensions.paddingSizeSmall),
                              Text(
                                '${Get.find<RideController>().matchedMode!.duration!} ${'pickup_time'.tr}',
                                style: textRegular.copyWith(
                                    color: Theme.of(Get.context!).primaryColor),
                              ),
                            ]),
                          )
                        : const SizedBox(),
                    fromParcel
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(
                              Dimensions.paddingSizeDefault,
                              Dimensions.paddingSizeSmall,
                              Dimensions.paddingSizeDefault,
                              Dimensions.paddingSizeDefault,
                            ),
                            child: SizedBox(
                              width: 250,
                              child: Row(children: [
                                Expanded(
                                    child: ButtonWidget(
                                  buttonText: 'complete'.tr,
                                  radius: Dimensions.paddingSizeSmall,
                                  onPressed: () async {
                                    if (rideRequest.paymentStatus == 'paid') {
                                      Get.dialog(
                                          barrierDismissible: false,
                                          ConfirmationDialogWidget(
                                            icon: Images.logo,
                                            description: 'are_you_sure'.tr,
                                            onYesPressed: () {
                                              if (Get.find<RideController>()
                                                          .matchedMode !=
                                                      null &&
                                                  (Get.find<RideController>()
                                                              .matchedMode!
                                                              .distance! *
                                                          1000) <=
                                                      Get.find<
                                                              SplashController>()
                                                          .config!
                                                          .completionRadius!) {
                                                Get.find<RideController>()
                                                    .tripStatusUpdate(
                                                  'completed',
                                                  rideRequest.id!,
                                                  "trip_completed_successfully",
                                                  '',
                                                )
                                                    .then((value) async {
                                                  if (value.statusCode == 200) {
                                                    if (Get.find<
                                                            SplashController>()
                                                        .config!
                                                        .reviewStatus!) {
                                                      Get.offAll(() =>
                                                          ReviewThisCustomerScreen(
                                                              tripId:
                                                                  rideRequest
                                                                      .id!));
                                                    } else {
                                                      Get.find<
                                                              RiderMapController>()
                                                          .setRideCurrentState(
                                                              RideState
                                                                  .initial);
                                                      Get.off(() =>
                                                          const DashboardScreen());
                                                    }
                                                  }
                                                });
                                              } else {
                                                Get.back();
                                                showCustomSnackBar(
                                                  "you_are_not_reached_destination"
                                                      .tr,
                                                );
                                              }
                                            },
                                          ));
                                    } else {
                                      if (rideRequest
                                              .parcelInformation!.payer ==
                                          'sender') {
                                        rideController
                                            .tripStatusUpdate(
                                          'completed',
                                          rideRequest.id!,
                                          "trip_completed_successfully",
                                          '',
                                        )
                                            .then((value) async {
                                          rideController
                                              .getFinalFare(rideRequest.id!)
                                              .then((value) {
                                            if (value.statusCode == 200) {
                                              if (Get.find<SplashController>()
                                                  .config!
                                                  .reviewStatus!) {
                                                Get.offAll(() =>
                                                    ReviewThisCustomerScreen(
                                                      tripId: rideController
                                                          .tripDetail!.id!,
                                                    ));
                                              } else {
                                                Get.offAll(() =>
                                                    const DashboardScreen());
                                              }
                                            }
                                          });
                                        });
                                      } else {
                                        if (Get.find<RideController>()
                                                    .matchedMode !=
                                                null &&
                                            (Get.find<RideController>()
                                                        .matchedMode!
                                                        .distance! *
                                                    1000) <=
                                                Get.find<SplashController>()
                                                    .config!
                                                    .completionRadius!) {
                                          rideController
                                              .tripStatusUpdate(
                                            'completed',
                                            rideRequest.id!,
                                            "trip_completed_successfully",
                                            '',
                                          )
                                              .then((value) async {
                                            if (value.statusCode == 200) {
                                              Get.find<RideController>()
                                                  .getFinalFare(rideRequest.id!)
                                                  .then((value) {
                                                if (value.statusCode == 200) {
                                                  Get.find<RiderMapController>()
                                                      .setRideCurrentState(
                                                          RideState.initial);
                                                  Get.to(() =>
                                                      const PaymentReceivedScreen());
                                                }
                                              });
                                            }
                                          });
                                        } else {
                                          showCustomSnackBar(
                                            "you_are_not_reached_destination"
                                                .tr,
                                          );
                                        }
                                      }
                                    }
                                  },
                                )),
                              ]),
                            ),
                          )
                        : GetBuilder<RideController>(builder: (rideController) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Dimensions.paddingSizeDefault,
                                vertical: Dimensions.paddingSizeDefault,
                              ),
                              child: rideController.accepting
                                  ? SpinKitCircle(
                                      color: Theme.of(context).primaryColor,
                                      size: 40.0)
                                  : Row(children: [
                                      Expanded(
                                          child: ButtonWidget(
                                        buttonText: (bidOn &&
                                                rideRequest.type != 'parcel' &&
                                                rideRequest.fareBiddings !=
                                                    null &&
                                                rideRequest
                                                    .fareBiddings!.isEmpty)
                                            ? 'bid'.tr
                                            : 'reject'.tr,
                                        transparent: true,
                                        borderWidth: 1,
                                        showBorder: true,
                                        radius: Dimensions.paddingSizeSmall,
                                        borderColor:
                                            Theme.of(Get.context!).primaryColor,
                                        onPressed: () {
                                          if (bidOn &&
                                              rideRequest.fareBiddings !=
                                                  null &&
                                              rideRequest
                                                  .fareBiddings!.isEmpty &&
                                              rideRequest.type != 'parcel') {
                                            showDialog(
                                              context: Get.context!,
                                              builder: (_) =>
                                                  BiddingDialogWidget(
                                                      rideRequest: rideRequest),
                                            );
                                          } else {
                                            rideController
                                                .tripAcceptOrRejected(
                                                    rideRequest.id!, 'rejected')
                                                .then((value) async {
                                              if (value.statusCode == 200) {
                                                Get.offAll(() =>
                                                    const DashboardScreen());
                                                Get.find<RiderMapController>()
                                                    .setRideCurrentState(
                                                        RideState.initial);
                                              }
                                            });
                                          }
                                        },
                                      )),
                                      const SizedBox(
                                          width: Dimensions.paddingSizeLarge),
                                      GetBuilder<ScheduleController>(
                                          builder: (controller) {
                                        return GetBuilder<RideController>(
                                            builder: (rideController) {
                                          final bool isAccepting =
                                              controller.loadingTripId ==
                                                      rideRequest.id! ||
                                                  (rideController.accepting &&
                                                      rideController
                                                              .onPressedTripId ==
                                                          rideRequest.id!);
                                          return Expanded(
                                              child: isAccepting
                                                  ? Center(
                                                      child: SpinKitCircle(
                                                          color:
                                                              Theme.of(context)
                                                                  .primaryColor,
                                                          size: 40.0),
                                                    )
                                                  : ButtonWidget(
                                                        buttonText: 'accept'.tr,
                                                        radius: Dimensions
                                                            .paddingSizeSmall,
                                                        onPressed: () async {
                                                          !(rideRequest
                                                                      .isScheduled ??
                                                                  false)
                                                              ? Get.find<
                                                                      RideController>()
                                                                  .tripAcceptOrRejected(
                                                                      rideRequest
                                                                          .id!,
                                                                      'accepted',
                                                                      index:
                                                                          index ??
                                                                              0)
                                                                  .then(
                                                                      (value) async {
                                                                  if (value
                                                                          .statusCode ==
                                                                      200) {
                                                                    Get.find<
                                                                            AuthController>()
                                                                        .saveRideCreatedTime();
                                                                    if (Get.isRegistered<
                                                                        ScheduleController>()) {
                                                                      Get.find<
                                                                              ScheduleController>()
                                                                          .getSchedules();
                                                                      Get.find<
                                                                              ScheduleController>()
                                                                          .getAcceptedSchedules();
                                                                    }
                                                                    if (fromList) {
                                                                      Get.find<
                                                                              RideController>()
                                                                          .getRideDetails(rideRequest
                                                                              .id!)
                                                                          .then(
                                                                              (value) async {
                                                                        if (value.statusCode ==
                                                                            200) {
                                                                          Get.find<RiderMapController>()
                                                                              .setRideCurrentState(RideState.accepted);
                                                                          Get.find<RideController>().updateRoute(
                                                                              false,
                                                                              notify: true);
                                                                          Get.off(() =>
                                                                              const MapScreen());
                                                                        }
                                                                      });
                                                                    } else {
                                                                      Get.find<
                                                                              RiderMapController>()
                                                                          .setRideCurrentState(
                                                                              RideState.accepted);
                                                                      Get.find<
                                                                              RideController>()
                                                                          .getRideDetails(rideRequest
                                                                              .id!)
                                                                          .then(
                                                                              (value) async {
                                                                        if (value.statusCode ==
                                                                            200) {
                                                                          Get.find<RideController>().updateRoute(
                                                                              false,
                                                                              notify: true);
                                                                          Get.find<RiderMapController>()
                                                                              .setMarkersInitialPosition();
                                                                        }
                                                                      });
                                                                    }
                                                                  }
                                                                })
                                                              : controller
                                                                  .acceptScheduleTrip(
                                                                      rideRequest
                                                                          .id!)
                                                                  .then(
                                                                      (value) async {
                                                                  if (value
                                                                          .statusCode ==
                                                                      200) {
                                                                    Get.find<
                                                                            RiderMapController>()
                                                                        .setRideCurrentState(
                                                                            RideState.initial);
                                                                    await Get.find<
                                                                            RideController>()
                                                                        .getPendingRideRequestList(
                                                                            1);

                                                                    Get.to(() =>
                                                                        const ScheduleScreen(
                                                                          initialIndex:
                                                                              1,
                                                                        ));
                                                                  }
                                                                });
                                                        },
                                                      ));
                                        });
                                      }),
                                    ]),
                            );
                          }),
                  ]),
                ),
              ),
            );
          })
        : Slidable(
            key: const ValueKey(0),
            endActionPane: ActionPane(
              motion: const ScrollMotion(),
              dragDismissible: false,
              children: [
                SlidableAction(
                  onPressed: (value) {
                    Get.find<RideController>()
                        .tripAcceptOrRejected(rideRequest.id!, 'rejected')
                        .then((value) {
                      if (value.statusCode == 200) {
                        Get.find<RideController>().getPendingRideRequestList(1);
                        if (!fromList) {
                          Get.find<RiderMapController>()
                              .setRideCurrentState(RideState.initial);
                        }
                      }
                    });
                  },
                  backgroundColor:
                      Theme.of(context).colorScheme.error.withOpacity(.5),
                  foregroundColor: Theme.of(context).colorScheme.error,
                  icon: Icons.delete_forever_rounded,
                  label: 'reject'.tr,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Dimensions.paddingSizeDefault,
                vertical: Dimensions.paddingSizeExtraSmall,
              ),
              child: Container(
                padding: const EdgeInsets.all(Dimensions.paddingSizeSmall),
                decoration: BoxDecoration(
                  color: Theme.of(Get.context!).cardColor,
                  borderRadius:
                      BorderRadius.circular(Dimensions.paddingSizeDefault),
                  border: Border.all(
                      color: Theme.of(Get.context!).primaryColor, width: .35),
                  boxShadow: [
                    BoxShadow(
                      color:
                          Theme.of(Get.context!).primaryColor.withOpacity(.1),
                      blurRadius: 1,
                      spreadRadius: 1,
                      offset: const Offset(0, 0),
                    )
                  ],
                ),
                child: Column(children: [
                  Text(
                    'swipe_to_reject'.tr,
                    style: textRegular.copyWith(
                        color: Theme.of(Get.context!).primaryColor),
                  ),
                  Text(
                    '${'total_distance'.tr} : ${rideRequest.estimatedDistance?.toStringAsFixed(2) ?? '0'} km',
                    style: textRegular.copyWith(
                        color: Theme.of(Get.context!).primaryColor),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: Dimensions.paddingSizeDefault),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'trip_type'.tr,
                            style: textRegular.copyWith(
                                color: Theme.of(Get.context!).primaryColor),
                          ),
                          const SizedBox(
                              width: Dimensions.paddingSizeExtraSmall),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Dimensions.paddingSizeSmall,
                              vertical: Dimensions.paddingSizeExtraSmall,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              borderRadius: BorderRadius.circular(
                                  Dimensions.paddingSizeExtraSmall),
                            ),
                            child: Text(
                                !(rideRequest.isScheduled ?? false)
                                    ? "ride_request".tr
                                    : "schedule_trip".tr,
                                style: textRegular.copyWith(
                                    color: Theme.of(Get.context!).cardColor)),
                          ),
                        ]),
                  ),
                  TripExtraBadgesWidget(tripDetail: rideRequest),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "this_trip_start_at".tr,
                        style: textRegular,
                      ),
                      Text(
                        DateConverter.formatDate(
                            DateTime.parse(rideRequest.createdAt ?? "")),
                        style: textRegular.copyWith(
                            color: Theme.of(Get.context!).primaryColor),
                      )
                    ],
                  ),
                  SizedBox(
                    height: Dimensions.paddingSizeSmall,
                  ),
                  RouteWidget(
                    fromCard: true,
                    pickupAddress: rideRequest.pickupAddress!,
                    destinationAddress: rideRequest.destinationAddress!,
                    pickupCoords: rideRequest.pickupCoordinates?.coordinates,
                    destinationCoords:
                        rideRequest.destinationCoordinates?.coordinates,
                    extraOne: firstRoute,
                    extraTwo: secondRoute,
                    entrance: rideRequest.entrance ?? '',
                  ),
                  if (rideRequest.customer != null)
                    CustomerInfoWidget(
                      fromTripDetails: false,
                      customer: rideRequest.customer!,
                      fare: rideRequest.estimatedFare!,
                      customerRating: rideRequest.customerAvgRating!,
                    ),
                  GetBuilder<RideController>(builder: (rideController) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Dimensions.paddingSizeDefault,
                        vertical: Dimensions.paddingSizeDefault,
                      ),
                      child: ((index != null &&
                                      rideController.pendingRideRequestModel !=
                                          null &&
                                      rideController
                                              .pendingRideRequestModel!.data !=
                                          null &&
                                      index! <
                                          rideController
                                              .pendingRideRequestModel!
                                              .data!
                                              .length)
                                  ? rideController.pendingRideRequestModel!
                                          .data![index!].id ==
                                      rideController.onPressedTripId
                                  : rideRequest.id ==
                                      rideController.onPressedTripId) &&
                              rideController.accepting
                          ? SpinKitCircle(
                              color: Theme.of(context).primaryColor, size: 40.0)
                          : Row(children: [
                              Expanded(
                                  child: ButtonWidget(
                                buttonText: (bidOn &&
                                        rideRequest.type != 'parcel' &&
                                        rideRequest.fareBiddings != null &&
                                        rideRequest.fareBiddings!.isEmpty)
                                    ? 'bid'.tr
                                    : 'reject'.tr,
                                transparent: true,
                                borderWidth: 1,
                                showBorder: true,
                                radius: Dimensions.paddingSizeSmall,
                                borderColor:
                                    Theme.of(Get.context!).primaryColor,
                                onPressed: () {
                                  if (bidOn &&
                                      rideRequest.fareBiddings != null &&
                                      rideRequest.fareBiddings!.isEmpty &&
                                      rideRequest.type != 'parcel') {
                                    showDialog(
                                      context: Get.context!,
                                      builder: (_) => BiddingDialogWidget(
                                          rideRequest: rideRequest),
                                    );
                                  } else {
                                    Get.find<RideController>()
                                        .tripAcceptOrRejected(
                                            rideRequest.id!, 'rejected',
                                            index: index ?? 0)
                                        .then((value) {
                                      if (value.statusCode == 200) {
                                        Get.find<RideController>()
                                            .getPendingRideRequestList(1);
                                        if (fromList) {
                                          Get.find<RiderMapController>()
                                              .setRideCurrentState(
                                                  RideState.initial);
                                        }
                                      }
                                    });
                                  }
                                },
                              )),
                              const SizedBox(
                                  width: Dimensions.paddingSizeLarge),
                              GetBuilder<ScheduleController>(
                                  builder: (controller) {
                                return GetBuilder<RideController>(
                                    builder: (rideController) {
                                  final bool isAccepting =
                                      controller.loadingTripId ==
                                              rideRequest.id! ||
                                          (rideController.accepting &&
                                              rideController.onPressedTripId ==
                                                  rideRequest.id!);
                                  return Expanded(
                                      child: isAccepting
                                          ? Center(
                                              child: SpinKitCircle(
                                                  color: Theme.of(context)
                                                      .primaryColor,
                                                  size: 40.0),
                                            )
                                          : ButtonWidget(
                                            buttonText: 'accept'.tr,
                                            radius: Dimensions.paddingSizeSmall,
                                            onPressed: () async {
                                              !(rideRequest.isScheduled ??
                                                      false)
                                                  ? Get.find<RideController>()
                                                      .tripAcceptOrRejected(
                                                          rideRequest.id!,
                                                          'accepted',
                                                          index: index ?? 0)
                                                      .then((value) async {
                                                      if (value.statusCode ==
                                                          200) {
                                                        Get.find<
                                                                AuthController>()
                                                            .saveRideCreatedTime();
                                                        if (Get.isRegistered<
                                                            ScheduleController>()) {
                                                          Get.find<
                                                                  ScheduleController>()
                                                              .getSchedules();
                                                          Get.find<
                                                                  ScheduleController>()
                                                              .getAcceptedSchedules();
                                                        }
                                                        if (fromList) {
                                                          Get.find<
                                                                  RideController>()
                                                              .getRideDetails(
                                                                  rideRequest
                                                                      .id!)
                                                              .then(
                                                                  (value) async {
                                                            if (value
                                                                    .statusCode ==
                                                                200) {
                                                              Get.find<
                                                                      RiderMapController>()
                                                                  .setRideCurrentState(
                                                                      RideState
                                                                          .accepted);
                                                              Get.find<
                                                                      RideController>()
                                                                  .updateRoute(
                                                                      false,
                                                                      notify:
                                                                          true);
                                                              Get.off(() =>
                                                                  const MapScreen());
                                                            }
                                                          });
                                                        } else {
                                                          Get.find<
                                                                  RiderMapController>()
                                                              .setRideCurrentState(
                                                                  RideState
                                                                      .accepted);
                                                          Get.find<
                                                                  RideController>()
                                                              .getRideDetails(
                                                                  rideRequest
                                                                      .id!)
                                                              .then(
                                                                  (value) async {
                                                            if (value
                                                                    .statusCode ==
                                                                200) {
                                                              Get.find<
                                                                      RideController>()
                                                                  .updateRoute(
                                                                      false,
                                                                      notify:
                                                                          true);
                                                              Get.find<
                                                                      RiderMapController>()
                                                                  .setMarkersInitialPosition();
                                                            }
                                                          });
                                                        }
                                                      }
                                                    })
                                                  : controller
                                                      .acceptScheduleTrip(
                                                          rideRequest.id!)
                                                      .then((value) async {
                                                      if (value.statusCode ==
                                                          200) {
                                                        Get.find<
                                                                RiderMapController>()
                                                            .setRideCurrentState(
                                                                RideState
                                                                    .initial);
                                                        await Get.find<
                                                                RideController>()
                                                            .getPendingRideRequestList(
                                                                1);
                                                        await controller
                                                            .getSchedules();
                                                        await controller
                                                            .getAcceptedSchedules();

                                                        Get.offAll(() =>
                                                            const DashboardScreen(
                                                              initialScreen: 2,
                                                            ));
                                                      }
                                                    });
                                            },
                                          ));
                                });
                              }),
                            ]),
                    );
                  }),
                ]),
              ),
            ),
          );
  }
}
