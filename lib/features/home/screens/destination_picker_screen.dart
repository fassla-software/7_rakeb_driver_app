import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:get/get.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:ride_sharing_user_app/common_widgets/app_bar_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';
import 'package:ride_sharing_user_app/features/location/controllers/location_controller.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class DestinationPickerScreen extends StatefulWidget {
  const DestinationPickerScreen({super.key});

  @override
  State<DestinationPickerScreen> createState() =>
      _DestinationPickerScreenState();
}

class _DestinationPickerScreenState extends State<DestinationPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  final MapController _mapController = MapController();
  LatLng _selectedLatLng = const LatLng(30.0444, 31.2357);
  String _selectedAddress = '';
  bool _resolvingAddress = false;
  Timer? _debounce;
  List<dynamic> _predictions = [];

  @override
  void initState() {
    super.initState();
    final loc = Get.find<LocationController>();
    if (loc.initialPosition.latitude != 0 && loc.initialPosition.longitude != 0) {
      _selectedLatLng = LatLng(
        loc.initialPosition.latitude,
        loc.initialPosition.longitude,
      );
    }
    _resolveAddress(_selectedLatLng);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _resolveAddress(LatLng latLng) async {
    setState(() => _resolvingAddress = true);
    try {
      final addr =
          await Get.find<LocationController>().getAddressFromGeocode(latLng);
      if (mounted) {
        setState(() {
          _selectedAddress = addr;
          _resolvingAddress = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _resolvingAddress = false);
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().length < 2) {
      setState(() => _predictions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final res = await Get.find<LocationController>()
          .locationServiceInterface
          .searchLocation(query.trim());
      if (res != null &&
          res.statusCode == 200 &&
          res.body is Map &&
          res.body['data'] != null &&
          res.body['data']['predictions'] is List) {
        if (mounted) {
          setState(() => _predictions = res.body['data']['predictions']);
        }
      }
    });
  }

  Future<void> _selectPrediction(dynamic item) async {
    final String? placeId = item['place_id']?.toString();
    final String description = item['description']?.toString() ?? '';
    setState(() {
      _predictions = [];
      _searchController.text = description;
      _selectedAddress = description;
    });
    FocusScope.of(context).unfocus();
    if (placeId == null) return;

    final res = await Get.find<LocationController>()
        .locationServiceInterface
        .getPlaceDetails(placeId);
    if (res != null && res.statusCode == 200 && res.body is Map) {
      final loc = res.body['data']?['result']?['geometry']?['location'];
      if (loc != null) {
        final lat = double.tryParse(loc['lat'].toString());
        final lng = double.tryParse(loc['lng'].toString());
        if (lat != null && lng != null) {
          final target = LatLng(lat, lng);
          setState(() => _selectedLatLng = target);
          _mapController.move(target, 14);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarWidget(
        title: 'select_destination'.tr,
        regularAppbar: true,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLatLng,
              initialZoom: 14,
              onPositionChanged: (pos, hasGesture) {
                _selectedLatLng = pos.center;
              },
              onMapEvent: (event) {
                if (event is MapEventMoveEnd) {
                  _resolveAddress(_selectedLatLng);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.rakebdriver.hwilo',
              ),
            ],
          ),

          // Center pin
          const Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 36),
              child: Icon(Icons.location_pin, color: Colors.red, size: 44),
            ),
          ),

          // Search bar + predictions
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(12),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'search_destination_hint'.tr,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _predictions = []);
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 14),
                    ),
                  ),
                ),
                if (_predictions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    constraints: const BoxConstraints(maxHeight: 220),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(color: Colors.black12, blurRadius: 6)
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _predictions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _predictions[index];
                        return ListTile(
                          leading: const Icon(Icons.place_outlined),
                          title: Text(
                            item['description']?.toString() ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textRegular.copyWith(
                                fontSize: Dimensions.fontSizeSmall),
                          ),
                          onTap: () => _selectPrediction(item),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          // Bottom confirm card
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: GetBuilder<ProfileController>(builder: (profileController) {
              return Container(
                padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 8)
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('selected_destination'.tr,
                        style: textMedium.copyWith(
                            color: Theme.of(context).hintColor,
                            fontSize: Dimensions.fontSizeSmall)),
                    const SizedBox(height: 4),
                    Text(
                      _resolvingAddress
                          ? 'loading'.tr
                          : (_selectedAddress.isNotEmpty
                              ? _selectedAddress
                              : '${_selectedLatLng.latitude.toStringAsFixed(5)}, ${_selectedLatLng.longitude.toStringAsFixed(5)}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textBold.copyWith(
                          fontSize: Dimensions.fontSizeDefault),
                    ),
                    const SizedBox(height: 12),
                    profileController.destinationLoading
                        ? Center(
                            child: SpinKitCircle(
                              color: Theme.of(context).primaryColor,
                              size: 36,
                            ),
                          )
                        : ButtonWidget(
                            buttonText: 'confirm_destination'.tr,
                            radius: 50,
                            onPressed: () async {
                              final ok = await profileController
                                  .toggleDestinationMode(
                                enabled: true,
                                lat: _selectedLatLng.latitude,
                                lng: _selectedLatLng.longitude,
                                address: _selectedAddress,
                              );
                              if (ok && context.mounted) {
                                Get.back();
                              }
                            },
                          ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
