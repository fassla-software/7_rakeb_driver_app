import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:ride_sharing_user_app/features/location/controllers/location_controller.dart';
import 'package:ride_sharing_user_app/features/splash/controllers/splash_controller.dart';
import 'package:ride_sharing_user_app/util/app_constants.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';

enum RideState {
  initial,
  pending,
  accepted,
  ongoing,
  acceptingRider,
  end,
  completed,
  fareCalculating
}

class RiderMapController extends GetxController implements GetxService {
  final bool _showCancelTripButton = false;
  bool get showCancelTripButton => _showCancelTripButton;

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  bool isRefresh = false;

  bool _checkIsRideAccept = false;
  bool get checkIsRideAccept => _checkIsRideAccept;
  bool isTrafficEnable = false;

  List<Marker> markers = [];
  PolylinePoints polylinePoints = PolylinePoints();
  List<Polyline> polylines = [];
  List<LatLng> polylineCoordinateList = [];

  MapController? mapController;
  final GlobalKey mapBoundaryKey = GlobalKey();

  Future<Uint8List?> captureMapSnapshot() async {
    try {
      final boundary = mapBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('Failed to capture map snapshot: $e');
      return null;
    }
  }

  bool profileOnline = true;
  void toggleProfileStatus() {
    profileOnline = !profileOnline;
    update();
  }

  bool clickedAssistant = false;
  void toggleAssistant() {
    clickedAssistant = !clickedAssistant;
    update();
  }

  double panelHeightOpen = 0;

  RideState currentRideState = RideState.initial;
  void setRideCurrentState(RideState newState, {bool notify = true}) {
    currentRideState = newState;
    if (currentRideState == RideState.initial) {
      initializeData();
    }

    if (notify) {
      update();
    }
  }

  Future<Uint8List> getBytesFromAsset(String path, int width) async {
    ByteData data = await rootBundle.load(path);
    ui.Codec codec = await ui.instantiateImageCodec(data.buffer.asUint8List(),
        targetWidth: width);
    ui.FrameInfo fi = await codec.getNextFrame();
    return (await fi.image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
  }

  final double _distance = 0;
  double get distance => _distance;
  late Position _position;
  Position get position => _position;
  LatLng _initialPosition = const LatLng(23.83721, 90.363715);
  LatLng get initialPosition => _initialPosition;

  final LatLng _customerPosition = const LatLng(12, 12);
  late LatLng _destinationPosition = const LatLng(23.83721, 90.363715);
  LatLng get customerInitialPosition => _customerPosition;
  LatLng get destinationPosition => _destinationPosition;

  @override
  void onInit() {
    initializeData();
    super.onInit();
  }

  void initializeData() {
    Get.find<RideController>().polyline = '';
    markers = [];
    polylines = [];
    _isLoading = false;
  }

  void acceptedRideRequest() {
    _checkIsRideAccept = !_checkIsRideAccept;
  }

  void setMapController(MapController controller) {
    mapController = controller;
  }

  double sheetHeight = 0;
  void setSheetHeight(double height, bool notify) {
    sheetHeight = height;
    if (notify) {
      update();
    }
  }

  void getPickupToDestinationPolyline({bool updateLiveLocation = false}) async {
    List<LatLng> polylineCoordinates = [];
    if (Get.find<RideController>().polyline != '') {
      List<PointLatLng> result =
          polylinePoints.decodePolyline(Get.find<RideController>().polyline);
      if (kDebugMode) {
        print(
            'here is latlng initial==> ${result.length},${result[0].latitude}-/${result[result.length - 1].latitude},/${result[result.length - 1].longitude}');
      }
      if (result.isNotEmpty) {
        for (var point in result) {
          polylineCoordinates.add(LatLng(point.latitude, point.longitude));
        }

        _initialPosition = LatLng(result[0].latitude, result[0].longitude);
        _destinationPosition = LatLng(result[result.length - 1].latitude,
            result[result.length - 1].longitude);
      }
      _addPolyLine(polylineCoordinates);

      polylineCoordinateList = polylineCoordinates;
      updateMarkerAndCircle(Get.find<LocationController>().initialPosition);

      setFromToMarker(_initialPosition, _destinationPosition,
          updateLiveLocation: updateLiveLocation);
    }
    update();
  }

  bool isBound = true;
  void getDriverToPickupOrDestinationPolyline(String lines,
      {bool mapBound = false}) async {
    List<LatLng> polylineCoordinates = [];
    if (lines != '') {
      List<PointLatLng> result = polylinePoints.decodePolyline(lines);
      if (kDebugMode) {
        print(
            'here is latlng ==> ${result.length},${result[0].latitude}-/${result[result.length - 1].latitude},/${result[result.length - 1].longitude}');
      }
      if (result.isNotEmpty) {
        for (var point in result) {
          polylineCoordinates.add(LatLng(point.latitude, point.longitude));
        }
        _initialPosition = LatLng(result[0].latitude, result[0].longitude);
        _destinationPosition = LatLng(result[result.length - 1].latitude,
            result[result.length - 1].longitude);
      }
      _addPolyLine(polylineCoordinates);

      polylineCoordinateList = polylineCoordinates;
      updateMarkerAndCircle(polylineCoordinates.first);

      isInsideCircle(
          result[0].latitude,
          result[0].longitude,
          result[result.length - 1].latitude,
          result[result.length - 1].longitude,
          Get.find<SplashController>().config!.completionRadius!);
      if (mapBound) {
        boundMapScreen(_initialPosition, _destinationPosition);
      }
    }
    update();
  }

  _addPolyLine(List<LatLng> polylineCoordinates) {
    polylines.clear();
    Polyline polyline = Polyline(
      points: polylineCoordinates,
      strokeWidth: 5,
      color: Theme.of(Get.context!).primaryColor,
    );
    polylines.add(polyline);
    update();
  }

  void setFromToMarker(LatLng from, LatLng to,
      {bool updateLiveLocation = false}) async {
    markers = [];

    markers.add(Marker(
      key: const Key('from'),
      point: from,
      width: 45,
      height: 45,
      alignment: Alignment.topCenter,
      child: Image.asset(Images.fromIcon),
    ));

    markers.add(Marker(
      key: const Key('to'),
      point: to,
      width: 35,
      height: 35,
      alignment: Alignment.topCenter,
      child: Image.asset(Images.targetLocationIcon),
    ));

    try {
      if (mapController != null) {
        final bounds = LatLngBounds.fromPoints([from, to]);
        mapController!.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(60),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error fitting camera bounds: $e');
    }

    update();
  }

  void updateMarkerAndCircle(LatLng? latLong) async {
    markers.removeWhere((marker) => marker.key == const Key('home'));
    final String carAsset = currentRideState.name == "initial"
        ? Images.mapLocationIcon
        : (Get.find<ProfileController>().profileInfo?.vehicle?.category?.type ==
                'car'
            ? Images.carIconTop
            : Images.bike);

    if (polylineCoordinateList.isNotEmpty) {
      final double bearing = _calculateBearing(
          polylineCoordinateList.first,
          polylineCoordinateList.length > 1
              ? polylineCoordinateList[1]
              : polylineCoordinateList.last);
      markers.add(Marker(
        key: const Key('home'),
        point: latLong ?? polylineCoordinateList.first,
        width: 40,
        height: 40,
        alignment: Alignment.center,
        child: Transform.rotate(
          angle: bearing * (math.pi / 180.0),
          child: Image.asset(carAsset),
        ),
      ));
    }
    update();
  }

  double _calculateBearing(LatLng startPoint, LatLng endPoint) {
    final double startLat = _toRadians(startPoint.latitude);
    final double startLng = _toRadians(startPoint.longitude);
    final double endLat = _toRadians(endPoint.latitude);
    final double endLng = _toRadians(endPoint.longitude);

    final double deltaLng = endLng - startLng;

    final double y = math.sin(deltaLng) * math.cos(endLat);
    final double x = math.cos(startLat) * math.sin(endLat) -
        math.sin(startLat) * math.cos(endLat) * math.cos(deltaLng);

    final double bearing = math.atan2(y, x);

    return (_toDegrees(bearing) + 360) % 360;
  }

  double _toRadians(double degrees) => degrees * (math.pi / 180.0);

  double _toDegrees(double radians) => radians * (180.0 / math.pi);

  Future<Uint8List> convertAssetToUnit8List(String imagePath,
      {int width = 50}) async {
    ByteData data = await rootBundle.load(imagePath);
    ui.Codec codec = await ui.instantiateImageCodec(data.buffer.asUint8List(),
        targetWidth: width);
    ui.FrameInfo fi = await codec.getNextFrame();
    return (await fi.image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
  }

  Future<void> setMapPosition(MapController? controller, LatLngBounds? bounds,
      LatLng centerBounds, double bearing,
      {double padding = 0.5}) async {
    try {
      controller?.move(_initialPosition, AppConstants.mapZoom);
    } catch (e) {
      debugPrint('Error moving camera: $e');
    }
    update();
  }

  void boundMapScreen(LatLng startingPoint, LatLng endingPoint) {
    try {
      if (mapController != null) {
        final bounds = LatLngBounds.fromPoints([startingPoint, endingPoint]);
        mapController!.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(60),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error bounding map screen: $e');
    }
  }

  bool _isInside = false;
  bool get isInside => _isInside;

  void isInsideCircle(double lat, double lng, double latCenter,
      double lngCenter, double radius) {
    // Calculate the distance between two points using Haversine formula
    double distance = distanceBetween(lat, lng, latCenter, lngCenter);
    // Check if the distance is less than or equal to the radius
    _isInside = (distance <= radius) ? true : false;
    update();
  }

  double distanceBetween(double startLatitude, double startLongitude,
      double endLatitude, double endLongitude) {
    double distance = Geolocator.distanceBetween(
        startLatitude, startLongitude, endLatitude, endLongitude);
    return distance; // Distance in meters
  }

  void setMarkersInitialPosition() {
    if (Get.find<RideController>().polyline != '') {
      List<PointLatLng> result =
          polylinePoints.decodePolyline(Get.find<RideController>().polyline);

      _initialPosition = LatLng(result[0].latitude, result[0].longitude);
      _destinationPosition = LatLng(result[result.length - 1].latitude,
          result[result.length - 1].longitude);

      setFromToMarker(_initialPosition, _destinationPosition,
          updateLiveLocation: false);
    }
  }

  void toggleTrafficView() {
    isTrafficEnable = !isTrafficEnable;
    update();
  }
}
