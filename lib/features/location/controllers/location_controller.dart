import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:ride_sharing_user_app/features/location/domain/services/location_service_interface.dart';
import 'package:ride_sharing_user_app/util/images.dart';
import 'package:ride_sharing_user_app/features/auth/controllers/auth_controller.dart';
import 'package:ride_sharing_user_app/features/location/domain/models/zone_response.dart';
import 'package:ride_sharing_user_app/features/map/controllers/map_controller.dart';
import 'package:ride_sharing_user_app/common_widgets/confirmation_dialog_widget.dart';

class LocationController extends GetxController implements GetxService {
  final LocationServiceInterface locationServiceInterface;
  LocationController({required this.locationServiceInterface});

  Position _position = Position(
      longitude: 0,
      latitude: 0,
      timestamp: DateTime.now(),
      accuracy: 1,
      altitude: 1,
      heading: 1,
      speed: 1,
      speedAccuracy: 1,
      altitudeAccuracy: 1,
      headingAccuracy: 1);
  String _address = '';
  bool _isLoading = false;
  MapController? _mapController;
  bool get isLoading => _isLoading;
  Position get position => _position;
  String get address => _address;
  MapController get mapController => _mapController!;
  LatLng _initialPosition = const LatLng(23.83721, 90.363715);
  LatLng get initialPosition => _initialPosition;

  StreamSubscription<Position>? _locationSubscription;
  bool _tracking = false;
  DateTime? _lastMarkerUpdate;
  DateTime? _lastServerUpdate;

  static const LocationSettings _oneShotSettings = LocationSettings(
    accuracy: LocationAccuracy.low,
    timeLimit: Duration(seconds: 4),
  );

  LocationSettings get _trackingSettings {
    if (GetPlatform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.medium,
        distanceFilter: 20,
        intervalDuration: const Duration(seconds: 8),
      );
    }
    if (GetPlatform.isIOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.medium,
        distanceFilter: 20,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.medium,
      distanceFilter: 20,
    );
  }

  Future<Position> getCurrentLocation(
      {bool isAnimate = true,
      MapController? mapController,
      bool callZone = true}) async {
    try {
      return await _readCurrentLocation(
        isAnimate: isAnimate,
        mapController: mapController,
        callZone: callZone,
      ).timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('getCurrentLocation gave up: $e');
      return _position;
    }
  }

  Future<Position> _readCurrentLocation(
      {bool isAnimate = true,
      MapController? mapController,
      bool callZone = true}) async {
    final bool isSuccess = await checkPermission(() {})
        .timeout(const Duration(seconds: 5), onTimeout: () => false);
    if (!isSuccess) {
      return _position;
    }
    try {
      final Position location = await Geolocator.getCurrentPosition(
        locationSettings: _oneShotSettings,
      );
      _applyPosition(location,
          moveCamera: isAnimate, mapController: mapController);
    } catch (e) {
      debugPrint('getCurrentLocation: $e');
      try {
        final Position? last = await Geolocator.getLastKnownPosition()
            .timeout(const Duration(seconds: 2));
        if (last != null) {
          _applyPosition(last,
              moveCamera: isAnimate, mapController: mapController);
        }
      } catch (lastError) {
        debugPrint('last known position: $lastError');
      }
    }
    if (_position.latitude != 0 || _position.longitude != 0) {
      if (callZone) {
        getZone(_position.latitude.toString(), _position.longitude.toString(),
            false);
        getAddressFromGeocode(_initialPosition);
      }
      _pushLocationToServer(force: true);
    }
    return _position;
  }

  /// Keeps a single, throttled GPS stream while the driver is online.
  Future<void> startTracking() async {
    if (_tracking || _locationSubscription != null) return;
    _tracking = true;
    final bool isSuccess = await checkPermission(() {})
        .timeout(const Duration(seconds: 5), onTimeout: () => false);
    if (!isSuccess) {
      _tracking = false;
      return;
    }
    if (!_tracking || _locationSubscription != null) return;
    if (_position.latitude == 0 && _position.longitude == 0) {
      try {
        final Position? last = await Geolocator.getLastKnownPosition()
            .timeout(const Duration(seconds: 2));
        if (last != null) _applyPosition(last);
      } catch (_) {}
    }
    if (!_tracking || _locationSubscription != null) return;
    _locationSubscription = Geolocator.getPositionStream(
      locationSettings: _trackingSettings,
    ).listen((Position position) {
      _applyPosition(position);
    }, onError: (Object e) {
      debugPrint('location stream: $e');
    });
  }

  void stopTracking() {
    _tracking = false;
    _locationSubscription?.cancel();
    _locationSubscription = null;
  }

  void _applyPosition(
    Position position, {
    bool moveCamera = false,
    MapController? mapController,
  }) {
    _position = position;
    _initialPosition = LatLng(position.latitude, position.longitude);
    if (moveCamera) {
      _moveCamera(mapController, _initialPosition);
    }
    final DateTime now = DateTime.now();
    if (_lastMarkerUpdate != null &&
        now.difference(_lastMarkerUpdate!) < const Duration(seconds: 2)) {
      return;
    }
    _lastMarkerUpdate = now;
    if (Get.isRegistered<RiderMapController>()) {
      Get.find<RiderMapController>().updateMarkerAndCircle(_initialPosition);
    }
  }

  void _moveCamera(MapController? mapController, LatLng target) {
    final MapController? map = mapController ?? _mapController;
    if (map == null) return;
    try {
      map.move(target, 16);
    } catch (e) {
      debugPrint('Error moving camera: $e');
    }
  }

  void _pushLocationToServer({bool force = false}) {
    if (!Get.isRegistered<AuthController>() ||
        !Get.find<AuthController>().isLoggedIn()) {
      return;
    }
    if (_position.latitude == 0 && _position.longitude == 0) return;
    final DateTime now = DateTime.now();
    if (!force &&
        _lastServerUpdate != null &&
        now.difference(_lastServerUpdate!) < const Duration(seconds: 20)) {
      return;
    }
    _lastServerUpdate = now;
    updateLastLocation(
      _position.latitude.toString(),
      _position.longitude.toString(),
    );
  }

  @override
  void onClose() {
    stopTracking();
    super.onClose();
  }

  String zoneID = '';
  Future<ZoneResponseModel> getZone(
      String lat, String long, bool markerLoad) async {
    _isLoading = true;
    update();
    ZoneResponseModel responseModel;
    Response response = await locationServiceInterface.getZone(lat, long);
    if (response.statusCode == 200) {
      zoneID = response.body['data']['id'];
      if (Get.find<AuthController>().isLoggedIn()) {
        storeLastLocationApi(lat, long, zoneID);
      }
      responseModel = ZoneResponseModel(true, '', zoneID);
      if (kDebugMode) {
        print('Here is your zoneId==> $zoneID');
      }
      if (zoneID != '') {
        setUserZoneId(zoneID);
        Get.find<AuthController>().updateZoneId(zoneID);
      }
    } else {
      responseModel = ZoneResponseModel(false, response.statusText, '');
    }
    _isLoading = false;
    update();
    return responseModel;
  }

  Future<void> setUserZoneId(String zoneId) async {
    locationServiceInterface.saveUserZoneId(zoneId);
  }

  Future<void> updateLastLocation(String lat, String lng) async {
    storeLastLocationApi(lat, lng, zoneID);
/*    final wsUrl = Uri.parse('${Get.find<SplashController>().config!.webSocketUrl}:${Get.find<SplashController>().config!.webSocketPort}${AppConstants.updateLastLocationUsingSocket}=${Get.find<SplashController>().config!.webSocketKey}');
    var channel = WebSocketChannel.connect(wsUrl);
    log("socket key==> ${wsUrl}");
    Stream stream = channel.stream;
    stream.listen((event) {
      Map<String, dynamic> jsonData =
      {"user_id" : "${Get.find<ProfileController>().profileInfo!.id}",
        "type" : "driver",
        "latitude" : lat,
        "longitude" : lng,
        "zone_id" : zoneID};
      channel.sink.add(jsonEncode(jsonData));
      channel.sink.close(status.goingAway);
    },onError: (e){
      storeLastLocationApi(lat, lng, zoneID);
    }, onDone: (() {
    })
    );*/
    update();
  }

  bool lastLocationLoading = false;
  Future<void> storeLastLocationApi(
      String lat, String lng, String zoneID) async {
    if (lastLocationLoading) return;
    lastLocationLoading = true;
    update();
    try {
      await locationServiceInterface.storeLastLocationApi(lat, lng, zoneID);
    } catch (e) {
      debugPrint('storeLastLocation: $e');
    } finally {
      lastLocationLoading = false;
      update();
    }
  }

  Future<String> getAddressFromGeocode(LatLng latLng) async {
    Response response =
        await locationServiceInterface.getAddressFromGeocode(latLng);
    if (response.statusCode == 200) {
      _address =
          response.body['data']['results'][0]['formatted_address'].toString();
    }
    return _address;
  }

  Future<bool> checkPermission(Function onTap) async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      onTap();
      return true;
    }
    if (permission == LocationPermission.deniedForever &&
        !(Get.isDialogOpen ?? false)) {
      Get.dialog(
          ConfirmationDialogWidget(
              description: 'you_have_to_allow'.tr,
              fromOpenLocation: true,
              onYesPressed: () async {
                Get.back();
                await Geolocator.openAppSettings();
              },
              icon: Images.logo),
          barrierDismissible: false);
    }
    return false;
  }
}
