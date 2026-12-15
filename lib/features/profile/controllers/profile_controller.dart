import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:location/location.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:ride_sharing_user_app/common_widgets/config.dart';
import 'package:ride_sharing_user_app/common_widgets/confirmation_dialog_widget.dart';
import 'package:ride_sharing_user_app/data/api_checker.dart';
import 'package:ride_sharing_user_app/data/api_client.dart';
import 'package:ride_sharing_user_app/helper/face_detection_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ride_sharing_user_app/features/auth/controllers/auth_controller.dart';
import 'package:ride_sharing_user_app/features/dashboard/screens/dashboard_screen.dart';
import 'package:ride_sharing_user_app/features/location/controllers/location_controller.dart';
import 'package:ride_sharing_user_app/features/map/controllers/map_controller.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/categoty_model.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/level_model.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/profile_model.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/reward_model.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/vehicle_body.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/vehicle_brand_model.dart';
import 'package:ride_sharing_user_app/features/profile/domain/services/profile_service_interface.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/helper/driver_map_helper.dart';
import 'package:ride_sharing_user_app/util/images.dart';

class ProfileController extends GetxController implements GetxService {
  final ProfileServiceInterface profileServiceInterface;

  ProfileController({required this.profileServiceInterface});

  bool isLoading = false;
  List<RewardModel> rewardList = [];
  List<String> termList = [];

  List<String> profileType = [
    'my_profile',
    'my_level',
    'my_vehicle',
  ];

  int _profileTypeIndex = 0;

  int get profileTypeIndex => _profileTypeIndex;

  bool isFirstTimeShowBottomSheet = true;

  void updateFirstTimeShowBottomSheet(bool status) {
    isFirstTimeShowBottomSheet = status;
  }

  void setProfileTypeIndex(int index) {
    _profileTypeIndex = index;
    update();
  }

  final zoomDrawerController = ZoomDrawerController();
  bool toggle = false;

  void toggleDrawer() {
    zoomDrawerController.toggle?.call();
    toggle = !toggle;
    debugPrint("Toggle drawer===>$toggle");
    update();
  }

  int _offerSelectedIndex = 0;

  int get offerSelectedIndex => _offerSelectedIndex;

  void setOfferTypeIndex(int index) {
    _offerSelectedIndex = index;
    update();
  }

  ProfileInfo? profileInfo;

  String driverName = '';
  String driverImage = '';
  String driverId = '';

  String isOnline = '0';
  int? subscriptionStatus;

  Future<Response> getProfileInfo() async {
    isLoading = true;
    Response? response = await profileServiceInterface.getProfileInfo();
    if (response!.statusCode == 200) {
      profileInfo = ProfileModel.fromJson(response.body).data!;
      Get.find<AuthController>().addImageAndRemoveMultiParseData();
      driverId = profileInfo!.id!;
      driverImage = profileInfo!.profileImage ?? '';
      isOnline = profileInfo?.details?.isOnline ?? '0';
      subscriptionStatus = profileInfo?.subscriptionStatus;
      if (isOnline == "1") {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse) {
          startLocationRecord();
        } else {
          Get.dialog(
              ConfirmationDialogWidget(
                icon: Images.location,
                description: 'this_app_collects_location_data'.tr,
                onYesPressed: () {
                  Get.back();
                  _checkPermission(() => startLocationRecord());
                },
              ),
              barrierDismissible: false);
        }
      } else {
        stopLocationRecord();
      }
      if (isOnline == "1") {
        _afterOnlineProfileLoaded();
      }
    } else {
      ApiChecker.checkApi(response);
    }
    isLoading = false;
    update();
    return response;
  }

  /// While online: ask for the daily selfie if a new day started, otherwise
  /// open the trips map once (drivers didn't find it behind the side tab).
  void _afterOnlineProfileLoaded() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (await needsDailySelfie()) {
        await promptDailySelfieWhileOnline();
      }
      if (Get.isRegistered<RideController>() &&
          Get.find<RideController>().notSplashRoute) {
        DriverMapHelper.openWhenOnline();
      }
    });
  }

  Timer? _selfieCheckTimer;
  bool _selfiePromptOpen = false;

  @override
  void onInit() {
    super.onInit();
    // The selfie used to be asked only when switching to online, so a driver
    // who stayed online past 8 AM was never asked. Check every few minutes.
    _selfieCheckTimer ??= Timer.periodic(
        const Duration(minutes: 5), (_) => promptDailySelfieWhileOnline());
  }

  @override
  void onClose() {
    _selfieCheckTimer?.cancel();
    super.onClose();
  }

  DateTime? _selfieSnoozedUntil;

  Future<void> promptDailySelfieWhileOnline() async {
    if (_selfiePromptOpen || isOnline != '1' || profileInfo == null) return;
    // "Later" waits 5 minutes before asking again.
    if (_selfieSnoozedUntil != null &&
        DateTime.now().isBefore(_selfieSnoozedUntil!)) {
      return;
    }
    if (!await needsDailySelfie()) return;
    if (Get.isDialogOpen ?? false) return;
    _selfiePromptOpen = true;
    try {
      final dynamic takeSelfie = await Get.dialog(
        AlertDialog(
          title: Text('daily_selfie_title'.tr,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          content: Text('daily_selfie_message'.tr),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text('later'.tr),
            ),
            ElevatedButton(
              onPressed: () => Get.back(result: true),
              child: Text('take_selfie'.tr),
            ),
          ],
        ),
        barrierDismissible: false,
      );
      if (takeSelfie == true) {
        await captureAndVerifyDailySelfie();
      } else {
        _selfieSnoozedUntil = DateTime.now().add(const Duration(minutes: 5));
      }
    } finally {
      _selfiePromptOpen = false;
    }
  }

  Future<void> getDailyLog() async {
    Response? response = await profileServiceInterface.dailyLog();
    if (response!.statusCode == 200) {}
    update();
  }

  Future<Response> updateProfile(String firstName, String lastName,
      String email, String identityNumber, List<String> services,
      {String? identityExpireDate,
      XFile? criminalRecord,
      XFile? drugTest}) async {
    isLoading = true;
    update();
    Response? response = await profileServiceInterface.updateProfileInfo(
      firstName,
      lastName,
      email,
      Get.find<AuthController>().identityType,
      identityNumber,
      Get.find<AuthController>().pickedProfileFile,
      Get.find<AuthController>().multipartList,
      services,
      identityExpireDate: identityExpireDate,
      criminalRecord: criminalRecord,
      drugTest: drugTest,
    );
    if (response!.statusCode == 200) {
      Get.find<AuthController>().criminalRecordFile = null;
      Get.find<AuthController>().drugTestFile = null;
      Get.back();
      showCustomSnackBar('profile_info_updated_successfully'.tr,
          isError: false);
      isLoading = false;
      getProfileInfo();
    } else {
      isLoading = false;
      ApiChecker.checkApi(response);
    }

    isLoading = false;
    update();
    return response;
  }

  static const String _dailySelfieKey = 'last_daily_selfie_at';
  DateTime? _dailySelfieVerifiedAt;

  String get _dailySelfiePrefsKey =>
      '${_dailySelfieKey}_${profileInfo?.id ?? ''}';

  DateTime? _parseLocalDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim())?.toLocal();
  }

  /// A selfie counts from 08:00 until 08:00 the next day.
  bool _coversCurrentSelfieWindow(DateTime? verifiedAt, DateTime now) {
    if (verifiedAt == null) return false;
    final DateTime today8 = DateTime(now.year, now.month, now.day, 8);
    final DateTime windowStart = now.isBefore(today8)
        ? today8.subtract(const Duration(days: 1))
        : today8;
    return !verifiedAt.isBefore(windowStart);
  }

  Future<bool> needsDailySelfie() async {
    final DateTime now = DateTime.now();
    if (_coversCurrentSelfieWindow(_dailySelfieVerifiedAt, now)) return false;

    if (_coversCurrentSelfieWindow(
        _parseLocalDate(profileInfo?.lastSelfieVerifiedAt), now)) {
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    final DateTime? localDt = _parseLocalDate(prefs.getString(_dailySelfiePrefsKey)) ??
        _parseLocalDate(prefs.getString(_dailySelfieKey));
    if (_coversCurrentSelfieWindow(localDt, now)) {
      _dailySelfieVerifiedAt = localDt;
      return false;
    }

    final DateTime today8 = DateTime(now.year, now.month, now.day, 8);
    if (now.isBefore(today8) && profileInfo?.requiresDailySelfie != true) {
      return false;
    }
    return true;
  }

  Future<bool> captureAndVerifyDailySelfie() async {
    final XFile? picked = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return false;

    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );
    final faceResult = await FaceDetectionHelper.verifySelfie(picked);
    if (Get.isDialogOpen ?? false) {
      Get.back();
    }
    if (!faceResult.isValid) {
      showCustomSnackBar((faceResult.errorKey ?? 'selfie_no_face_detected').tr);
      return false;
    }

    if (profileInfo == null) return false;
    isLoading = true;
    update();
    final response = await profileServiceInterface.updateProfileInfo(
      profileInfo!.firstName ?? '',
      profileInfo!.lastName ?? '',
      profileInfo!.email ?? '',
      profileInfo!.identificationType ?? '',
      profileInfo!.identificationNumber ?? '',
      picked,
      [],
      profileInfo!.details?.services ?? ['ride_request'],
      identityExpireDate: profileInfo!.identityExpireDate,
    );
    isLoading = false;
    if (response != null && response.statusCode == 200) {
      final DateTime verifiedAt = DateTime.now();
      _dailySelfieVerifiedAt = verifiedAt;
      profileInfo?.requiresDailySelfie = false;
      profileInfo?.lastSelfieVerifiedAt = verifiedAt.toIso8601String();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _dailySelfiePrefsKey, verifiedAt.toIso8601String());
      await getProfileInfo();
      showCustomSnackBar('daily_selfie_verified_msg'.tr, isError: false);
      update();
      return true;
    } else if (response != null) {
      ApiChecker.checkApi(response);
    }
    update();
    return false;
  }

  Future<Response> profileOnlineOffline(bool value) async {
    if (value && (profileInfo?.hasExpiredDocuments ?? false)) {
      showCustomSnackBar('documents_expired_update_required'.tr);
      return const Response(statusCode: 400, statusText: 'Documents expired');
    }
    isLoading = true;
    update();
    Response? response = await profileServiceInterface.profileOnlineOffline();
    if (response!.statusCode == 200) {
      if (isOnline == "0") {
        isOnline = "1";
      } else if (isOnline == "1") {
        isOnline = "0";
      }
    } else {
      Get.back();
      isLoading = false;
      if (response.statusCode == 403 &&
          response.body is Map &&
          response.body['response_code'] == 'documents_expired_403') {
        profileInfo?.accountStatus = 'documents_expired';
        if (response.body['expired_documents'] is List) {
          profileInfo?.expiredDocuments = List<String>.from(
              response.body['expired_documents'].map((e) => e.toString()));
        }
        showCustomSnackBar('documents_expired_update_required'.tr);
      } else {
        ApiChecker.checkApi(response);
      }
    }
    isLoading = false;
    update();
    return response;
  }

  bool destinationLoading = false;

  Future<bool> toggleDestinationMode({
    required bool enabled,
    double? lat,
    double? lng,
    String? address,
  }) async {
    destinationLoading = true;
    update();
    Response? response = await profileServiceInterface.setDestinationMode(
      enabled: enabled,
      lat: lat,
      lng: lng,
      address: address,
    );
    destinationLoading = false;
    if (response != null && response.statusCode == 200) {
      await getProfileInfo();
      showCustomSnackBar(
        enabled
            ? 'destination_mode_enabled_msg'.tr
            : 'destination_mode_disabled_msg'.tr,
        isError: false,
      );
      update();
      return true;
    } else if (response != null &&
        response.statusCode == 403 &&
        response.body is Map &&
        response.body['response_code'] == 'destination_limit_reached_403') {
      profileInfo?.canUseDestinationToday = false;
      showCustomSnackBar('destination_limit_reached'.tr);
    } else if (response != null) {
      ApiChecker.checkApi(response);
    }
    update();
    return false;
  }

  List<Brand> brandList = [];
  List<VehicleModels> modelList = [];
  int selectedBrandIndex = 0;
  int selectedBrandId = 0;
  int selectedModelId = 0;
  int selectedModelIndex = 0;
  List<int> brandIds = [];
  List<int> modelIds = [];

  Brand? selectedBrand;

  Future<Response> getVehicleBrandList(int offset) async {
    brandIds = [];
    brandIds.add(0);
    isLoading = true;
    Response? response =
        await profileServiceInterface.getVehicleBrandList(offset);
    if (response!.statusCode == 200) {
      brandList = [];
      brandList.add(
          Brand(id: 'abc', name: 'select_brand_model'.tr, vehicleModels: []));
      brandList.addAll(VehicleBrandModel.fromJson(response.body).data!);

      int index = brandList.indexWhere(
          (value) => value.name == profileInfo?.vehicle?.brand?.name);
      if (index == -1) {
        setBrandIndex(brandList[0], true);
      } else {
        setBrandIndex(brandList[index], true);
      }
    } else {
      ApiChecker.checkApi(response);
    }
    isLoading = false;
    update();
    return response;
  }

  void setBrandIndex(Brand brand, bool notify) {
    selectedBrand = brand;
    modelList = [];
    if (selectedBrand != null) {
      modelList.add(VehicleModels(id: 'abc', name: 'select_vehicle_model'));
      modelList.addAll(selectedBrand!.vehicleModels!);

      int index = modelList.indexWhere(
          (value) => value.name == profileInfo?.vehicle?.model?.name);
      if (index == -1) {
        selectedModel = modelList[0];
      } else {
        selectedModel = modelList[index];
      }
    }
    if (notify) {
      update();
    }
  }

  VehicleModels selectedModel = VehicleModels();

  void setModelIndex(VehicleModels model, bool notify) {
    selectedModel = model;
    if (notify) {
      update();
    }
  }

  List<String> fuelType = [
    "select_fuel_type",
    "petrol",
    "diesel",
    "cng",
    "lpg"
  ];
  String selectedFuelType = 'select_fuel_type';

  void setFuelType(String type, bool notify) {
    selectedFuelType = type;
    if (notify) {
      update();
    }
  }

  List<Category> categoryList = [];

  Future<void> getCategoryList(int offset) async {
    Response? response = await profileServiceInterface.getCategoryList(offset);
    if (response!.statusCode == 200 && response.body['data'] != null) {
      categoryList = [];
      categoryList.add(Category(id: 'abc', name: 'select_vehicle_category'));
      categoryList.addAll(CategoryModel.fromJson(response.body).data!);
      int index = categoryList.indexWhere(
          (value) => value.name == profileInfo?.vehicle?.category?.name);
      if (index == -1) {
        selectedCategory = categoryList[0];
      } else {
        selectedCategory = categoryList[index];
      }
    } else {
      isLoading = false;
      ApiChecker.checkApi(response);
    }
    update();
  }

  Category selectedCategory = Category();

  void setCategoryIndex(Category category, bool notify) {
    selectedCategory = category;
    if (notify) {
      update();
    }
  }

  DateTime? _startDate;
  DateTime? _endDate;
  final DateFormat _dateFormat = DateFormat('yyyy-MM-d');

  DateTime? get startDate => _startDate;

  DateTime? get endDate => _endDate;

  DateFormat get dateFormat => _dateFormat;

  void setStartDate(DateTime startDate) {
    _startDate = startDate;
  }

  void selectDate(String type, BuildContext context) {
    showDatePicker(
      cancelText: 'cancel'.tr,
      confirmText: 'ok'.tr,
      helpText: 'select_date'.tr,
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2022),
      lastDate: DateTime(2030),
    ).then((date) {
      if (type == 'start') {
        _startDate = date!;
      } else {
        _endDate = date!;
      }
      update();
    });
  }

  bool creating = false;

  Future<void> addNewVehicle(VehicleBody vehicleBody) async {
    creating = true;
    update();
    Response? response =
        await profileServiceInterface.addNewVehicle(vehicleBody, documents);
    if (response!.statusCode == 200) {
      creating = false;
      getProfileInfo().then((value) {
        if (value.statusCode == 200) {
          Get.offAll(() => const DashboardScreen());
          showCustomSnackBar('vehicle_added_successfully'.tr, isError: false);
        }
      });
    } else {
      creating = false;
      ApiChecker.checkApi(response);
    }
    creating = false;
    update();
  }

  Future<Response> updateVehicle(
      VehicleBody vehicleBody, String driverId) async {
    creating = true;
    update();
    Response? response =
        await profileServiceInterface.updateVehicle(vehicleBody, driverId);
    if (response!.statusCode == 200) {
      creating = false;
      getProfileInfo().then((value) {
        if (value.statusCode == 200) {
          showCustomSnackBar('vehicle_update_successfully'.tr, isError: false);
        }
      });
    } else {
      creating = false;
      ApiChecker.checkApi(response);
    }
    creating = false;
    update();
    return response;
  }

  void clearVehicleData() {
    listOfDocuments = [];
  }

  File? selectedFileForImport = File('');

  void setSelectedFileName(File fileName) {
    selectedFileForImport = fileName;
    update();
  }

  List<MultipartDocument> documents = [];
  FilePickerResult? _otherFile;

  FilePickerResult? get otherFile => _otherFile;
  List<FilePickerResult> listOfDocuments = [];
  PlatformFile? objFile;

  Future<bool> pickOtherFile(bool isRemove) async {
    if (isRemove) {
      _otherFile = null;
    } else {
      final result = await FilePicker.platform.pickFiles(withReadStream: true);
      if (result == null) return false;
      _otherFile = result;
      listOfDocuments.add(_otherFile!);
      final pickedFile = _otherFile!.files.single;
      if (pickedFile.path != null) {
        try {
          final dir = await getApplicationDocumentsDirectory();
          final ext = p.extension(pickedFile.path!);
          final destPath =
              '${dir.path}/veh_doc_${DateTime.now().millisecondsSinceEpoch}$ext';
          final copied = await File(pickedFile.path!).copy(destPath);
          objFile = PlatformFile(
            name: pickedFile.name,
            size: pickedFile.size,
            path: copied.path,
          );
        } catch (_) {
          objFile = pickedFile;
        }
      } else {
        objFile = pickedFile;
      }
      documents.add(MultipartDocument('upload_documents[]', objFile));
    }
    update();
    return true;
  }

  void removeFile(int index) async {
    listOfDocuments.removeAt(index);
    documents.removeAt(index);
    update();
  }

  Timer? _timer;
  final Location _location = Location();

  void startLocationRecord() {
    _location.enableBackgroundMode(enable: true);
    if (Get.isRegistered<LocationController>()) {
      Get.find<LocationController>().startTracking();
    }
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 20), (timer) {
      List<String> status = ['accepted', 'ongoing'];
      if (Get.find<RideController>().tripDetail != null &&
          status
              .contains(Get.find<RiderMapController>().currentRideState.name) &&
          Get.find<AuthController>().getUserToken() != '') {
        Get.find<RideController>()
            .remainingDistance(Get.find<RideController>().tripDetail!.id!);
      }
      if (Get.isRegistered<LocationController>()) {
        final LocationController locationController =
            Get.find<LocationController>();
        final pos = locationController.position;
        if ((pos.latitude != 0 || pos.longitude != 0) &&
            Get.find<AuthController>().isLoggedIn()) {
          locationController.updateLastLocation(
            pos.latitude.toString(),
            pos.longitude.toString(),
          );
        }
      }
    });
  }

  void stopLocationRecord() {
    _location.enableBackgroundMode(enable: false);
    _timer?.cancel();
    _timer = null;
    if (Get.isRegistered<LocationController>()) {
      Get.find<LocationController>().stopTracking();
    }
  }

  void _checkPermission(Function callback) async {
    await Get.find<LocationController>().checkPermission(callback);
    await Permission.notification.isDenied.then((value) {
      if (value) {
        Permission.notification.request();
      }
    });
  }

  LevelModel? _levelModel;

  LevelModel? get levelModel => _levelModel;

  Future<void> getProfileLevelInfo() async {
    Response response = await profileServiceInterface.getProfileLevelInfo();
    if (response.statusCode == 200) {
      _levelModel = LevelModel.fromJson(response.body);
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }
}
