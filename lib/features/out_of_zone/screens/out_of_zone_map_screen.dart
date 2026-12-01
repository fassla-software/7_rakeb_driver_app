import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:ride_sharing_user_app/common_widgets/app_bar_widget.dart';
import 'package:ride_sharing_user_app/features/location/controllers/location_controller.dart';
import 'package:ride_sharing_user_app/features/map/controllers/map_controller.dart';
import 'package:ride_sharing_user_app/features/map/widgets/custom_icon_card_widget.dart';
import 'package:ride_sharing_user_app/features/out_of_zone/controllers/out_of_zone_controller.dart';
import 'package:ride_sharing_user_app/util/app_constants.dart';
import 'package:ride_sharing_user_app/util/images.dart';

class OutOfZoneMapScreen extends StatefulWidget {
  const OutOfZoneMapScreen({super.key});

  @override
  State<OutOfZoneMapScreen> createState() => _OutOfZoneMapScreenState();
}

class _OutOfZoneMapScreenState extends State<OutOfZoneMapScreen> {
  final MapController _mapController = MapController();
  Timer? _timer;
  List<Polygon> _polygons = [];
  List<Polyline> _polyLine = [];
  List<LatLng> polygonLatLongs = [];
  List<Marker> _markers = [];
  Position? location;

  Future _loadData() async {
    polygonLatLongs = [];

    for (final v in Get.find<OutOfZoneController>().nearestZone) {
      polygonLatLongs.add(LatLng(v.latitude, v.longitude));
    }

    _polygons = [
      Polygon(
        points: polygonLatLongs,
        color: Colors.green.withValues(alpha: 0.15),
        borderColor: Colors.green,
        borderStrokeWidth: 2,
      ),
    ];

    _polyLine = [
      Polyline(
        points: polygonLatLongs,
        color: Colors.green,
        strokeWidth: 2,
      ),
    ];

    location = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);

    _markers = [
      Marker(
        key: const Key('marker id'),
        point: LatLng(location!.latitude, location!.longitude),
        width: 35,
        height: 35,
        child: Image.asset(Images.carTop),
      ),
    ];

    _timer = Timer.periodic(const Duration(seconds: 10), (_) async {
      location = await Geolocator.getCurrentPosition(
        timeLimit: const Duration(seconds: 1),
        desiredAccuracy: LocationAccuracy.high,
      );

      _markers = [
        Marker(
          key: const Key('marker id'),
          point: LatLng(location!.latitude, location!.longitude),
          width: 35,
          height: 35,
          child: Image.asset(Images.carTop),
        ),
      ];

      if (Get.find<OutOfZoneController>().nearestZone.isNotEmpty &&
          polygonLatLongs.isNotEmpty &&
          !(Get.find<OutOfZoneController>().nearestZone[0].latitude ==
              polygonLatLongs[0].latitude)) {
        polygonLatLongs = [];
        for (final v in Get.find<OutOfZoneController>().nearestZone) {
          polygonLatLongs.add(LatLng(v.latitude, v.longitude));
        }
        _polygons = [
          Polygon(
            points: polygonLatLongs,
            color: Colors.green.withValues(alpha: 0.15),
            borderColor: Colors.green,
            borderStrokeWidth: 2,
          ),
        ];
        _polyLine = [
          Polyline(
            points: polygonLatLongs,
            color: Colors.green,
            strokeWidth: 2,
          ),
        ];

        _setMapBounds();
      }

      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _mapController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarWidget(
          title: 'your_location'.tr, showBackButton: true, regularAppbar: true),
      body: GetBuilder<RiderMapController>(builder: (riderMapController) {
        return Stack(children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: Get.find<LocationController>().initialPosition,
              initialZoom: 16,
              minZoom: 0,
              maxZoom: AppConstants.mapZoom,
              onMapReady: () async {
                await _loadData();
                _setMapBounds();
                if (mounted) {
                  setState(() {});
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.rakebdriver.hwilo',
              ),
              PolygonLayer(polygons: _polygons),
              PolylineLayer(polylines: _polyLine),
              MarkerLayer(markers: _markers),
            ],
          ),
          Positioned(
              bottom: Get.width * 0.2,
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
                        ? Theme.of(context).colorScheme.secondaryContainer
                        : Theme.of(context).hintColor,
                    onTap: () => riderMapController.toggleTrafficView(),
                  );
                }),
              )),
          Positioned(
              bottom: Get.width * 0.05,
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
                      try {
                        if (location != null) {
                          _mapController.move(
                            LatLng(location!.latitude, location!.longitude),
                            12,
                          );
                        }
                      } catch (e) {
                        debugPrint('Error moving camera: $e');
                      }
                    },
                  );
                }),
              )),
        ]);
      }),
    );
  }

  void _setMapBounds() {
    if (location == null || polygonLatLongs.isEmpty) return;
    final bounds = LatLngBounds.fromPoints([
      LatLng(location!.latitude, location!.longitude),
      ...polygonLatLongs,
    ]);
    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(40)),
    );
  }
}
