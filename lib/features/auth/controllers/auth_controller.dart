import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ride_sharing_user_app/common_widgets/snackbar_widget.dart';
import 'package:ride_sharing_user_app/data/api_checker.dart';
import 'package:ride_sharing_user_app/data/api_client.dart';
import 'package:ride_sharing_user_app/features/auth/domain/enums/verification_from_enum.dart';
import 'package:ride_sharing_user_app/features/auth/domain/models/signup_body.dart';
import 'package:ride_sharing_user_app/features/auth/domain/services/auth_service_interface.dart';
import 'package:ride_sharing_user_app/features/auth/screens/reset_password_screen.dart';
import 'package:ride_sharing_user_app/features/auth/screens/sign_in_screen.dart';
import 'package:ride_sharing_user_app/features/auth/screens/smart_card_review_screen.dart';
import 'package:ride_sharing_user_app/features/auth/screens/verification_screen.dart';
import 'package:ride_sharing_user_app/features/auth/widgets/approve_dialog_widget.dart';
import 'package:ride_sharing_user_app/features/dashboard/screens/dashboard_screen.dart';
import 'package:ride_sharing_user_app/features/location/screens/access_location_screen.dart';
import 'package:ride_sharing_user_app/features/map/controllers/otp_time_count_Controller.dart';
import 'package:ride_sharing_user_app/features/out_of_zone/controllers/out_of_zone_controller.dart';
import 'package:ride_sharing_user_app/features/profile/controllers/profile_controller.dart';
import 'package:ride_sharing_user_app/features/ride/controllers/ride_controller.dart';
import 'package:ride_sharing_user_app/features/splash/controllers/splash_controller.dart';
import 'package:ride_sharing_user_app/features/splash/domain/models/config_model.dart';
import 'package:ride_sharing_user_app/helper/country_code_picke.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/helper/face_detection_helper.dart';
import 'package:ride_sharing_user_app/helper/id_card_ocr_helper.dart';
import 'package:ride_sharing_user_app/helper/pusher_helper.dart';
import 'package:ride_sharing_user_app/util/images.dart';

import '../../profile/screens/profile_screen.dart';

class AuthController extends GetxController implements GetxService {
  final AuthServiceInterface authServiceInterface;
  AuthController({required this.authServiceInterface});

  bool _isLoading = false;
  bool _acceptTerms = false;
  bool _isOtpSending = false;
  bool get isLoading => _isLoading;
  bool get acceptTerms => _acceptTerms;
  bool get isOtpSending => _isOtpSending;
  final String _mobileNumber = '';
  String get mobileNumber => _mobileNumber;
  XFile? _pickedProfileFile;
  XFile? get pickedProfileFile => _pickedProfileFile;
  XFile identityImage = XFile('');
  List<XFile> identityImages = [];
  List<MultipartBody> multipartList = [];
  String countryDialCode = '+20';
  bool isParcelShare = true;
  bool isRideShare = true;

  void setCountryCode(String code) {
    countryDialCode = code;
    update();
  }

  TextEditingController fNameController = TextEditingController();
  TextEditingController lNameController = TextEditingController();
  TextEditingController fullNameController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  TextEditingController confirmPasswordController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController addressController = TextEditingController();
  TextEditingController identityNumberController = TextEditingController();
  TextEditingController referralCodeController = TextEditingController();

  /// The registration step currently on top of the stack (0 = none).
  /// Used to auto-save the draft at the right step when the app is closed.
  int activeRegistrationStep = 0;

  // Identity expiry date
  DateTime? identityExpireDate;
  String get formattedIdentityExpireDate => identityExpireDate != null
      ? DateFormat('yyyy-MM-dd').format(identityExpireDate!)
      : '';

  Future<void> selectIdentityExpireDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: identityExpireDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      identityExpireDate = picked;
      update();
    }
  }

  // Vehicle registration fields
  TextEditingController vehiclePlateController = TextEditingController();
  TextEditingController vehicleColorController = TextEditingController();
  TextEditingController vehicleBagCapacityController = TextEditingController();
  bool vehicleHasAc = true;

  void setVehicleHasAc(bool value) {
    vehicleHasAc = value;
    update();
  }

  // Optional verification documents (Criminal record & Drug test)
  XFile? criminalRecordFile;
  XFile? drugTestFile;

  Future<void> pickVerificationDoc(bool isCriminalRecord) async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (result != null && result.files.single.path != null) {
      final file = await _persistPickedFile(
        XFile(result.files.single.path!),
        isCriminalRecord ? 'reg_criminal' : 'reg_drug',
      );
      if (isCriminalRecord) {
        criminalRecordFile = file;
      } else {
        drugTestFile = file;
      }
      update();
    }
  }

  void removeVerificationDoc(bool isCriminalRecord) {
    if (isCriminalRecord) {
      criminalRecordFile = null;
    } else {
      drugTestFile = null;
    }
    update();
  }

  FocusNode fNameNode = FocusNode();
  FocusNode lNameNode = FocusNode();
  FocusNode phoneNode = FocusNode();
  FocusNode passwordNode = FocusNode();
  FocusNode confirmPasswordNode = FocusNode();
  FocusNode emailNode = FocusNode();
  FocusNode addressNode = FocusNode();
  FocusNode identityNumberNode = FocusNode();
  FocusNode referralNode = FocusNode();

  void addImageAndRemoveMultiParseData() {
    multipartList.clear();
    identityImages.clear();
    update();
  }

  void updateServiceType(bool ride) {
    if (ride) {
      isRideShare = !isRideShare;
    } else {
      isParcelShare = !isParcelShare;
    }
    update();
  }

  Future<XFile> _persistPickedFile(XFile source, String prefix) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final ext = p.extension(source.path).isNotEmpty
          ? p.extension(source.path)
          : '.jpg';
      final destPath =
          '${dir.path}/${prefix}_${DateTime.now().millisecondsSinceEpoch}$ext';
      final copied = await File(source.path).copy(destPath);
      return XFile(copied.path);
    } catch (_) {
      return source;
    }
  }

  Future<XFile?> pickImage(bool isBack, bool isProfile) async {
    if (isProfile) {
      final XFile? picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return null;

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
        return null;
      }
      _pickedProfileFile = await _persistPickedFile(picked, 'reg_selfie');
      update();
      return _pickedProfileFile;
    }

    final ImageSource? source = await _chooseImageSource();
    if (source == null) return null;
    final XFile? picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2560,
      maxHeight: 2560,
      imageQuality: 95,
    );
    if (picked == null) return null;
    final persisted = await _persistPickedFile(picked, 'reg_id');
    identityImage = persisted;
    identityImages.add(persisted);
    multipartList.add(MultipartBody('identity_images[]', persisted));
    update();
    final BuildContext? context = Get.context;
    if (context != null && context.mounted) {
      await scanIdentityImageAndConfirm(context, persisted);
    }
    return persisted;
  }

  Future<ImageSource?> _chooseImageSource() async {
    ImageSource? source;
    await Get.bottomSheet(
      SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text('take_photo'.tr),
              onTap: () {
                source = ImageSource.camera;
                Get.back();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text('choose_from_gallery'.tr),
              onTap: () {
                source = ImageSource.gallery;
                Get.back();
              },
            ),
          ],
        ),
      ),
      backgroundColor: Get.theme.cardColor,
    );
    return source;
  }

  Future<void> scanIdentityImageAndConfirm(
      BuildContext context, XFile file) async {
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );
    IdCardOcrResult result = const IdCardOcrResult();
    try {
      result = await IdCardOcrHelper.extractFromImage(file);
    } catch (_) {
      // Handled below
    } finally {
      if (Get.isDialogOpen ?? false) {
        Get.back();
      }
    }

    if (!context.mounted) return;
    if (result.hasData) {
      _applyIdCardResult(result);
    } else {
      showCustomSnackBar('id_ocr_not_detected'.tr);
    }
    await autoSaveRegistrationDraft(activeRegistrationStep);
    await Get.to(
      () => SmartCardReviewScreen(
        initialImage: file,
        initialResult: result,
        onConfirm: (confirmed) async {
          _applyIdCardResult(confirmed);
          await autoSaveRegistrationDraft(activeRegistrationStep);
          showCustomSnackBar('id_data_filled_check'.tr, isError: false);
        },
      ),
    );
  }

  void _applyIdCardResult(IdCardOcrResult result) {
    final bool frontOfCard = result.firstName?.trim().isNotEmpty ?? false;
    if (result.nationalId != null &&
        (identityNumberController.text.trim().isEmpty || frontOfCard)) {
      identityNumberController.text =
          IdCardOcrHelper.toArabicIndicDigits(result.nationalId!);
      if (_identityType.isEmpty) {
        _identityType = 'nid';
      }
      final String? gender = result.gender ??
          IdCardOcrHelper.genderFromNationalId(result.nationalId!);
      if (gender != null) _selectedGender = gender;
    } else if (result.gender != null) {
      _selectedGender = result.gender!;
    }
    if (result.expiryDate != null) {
      identityExpireDate = result.expiryDate;
    }
    if (frontOfCard &&
        (fNameController.text.trim().isEmpty || result.firstName != null)) {
      fNameController.text = result.firstName!.trim();
      lNameController.text = result.restName?.trim() ?? '';
      fullNameController.text = result.fullName?.trim() ?? result.firstName!.trim();
    }
    if (result.address != null &&
        result.address!.trim().isNotEmpty &&
        (addressController.text.trim().isEmpty || frontOfCard)) {
      addressController.text = result.address!.trim();
    }
    if (result.phoneNumbers.isNotEmpty &&
        phoneController.text.trim().isEmpty) {
      phoneController.text = result.phoneNumbers.first;
    }
    update();
  }

  void syncFullName() {
    final String first = fNameController.text.trim();
    final String rest = lNameController.text.trim();
    fullNameController.text =
        [first, rest].where((part) => part.isNotEmpty).join(' ');
  }

  void removeImage(int index) {
    identityImages.removeAt(index);
    multipartList.removeAt(index);
    update();
  }

  final List<String> _genderList = ['male', 'female'];
  List<String> get genderList => _genderList;
  String _selectedGender = '';
  String get selectedGender => _selectedGender;

  void setSelectedGender(String gender) {
    _selectedGender = gender;
    update();
  }

  final List<String> _identityTypeList = [
    'passport',
    'driving_license',
    'nid',
  ];
  List<String> get identityTypeList => _identityTypeList;
  String _identityType = '';
  String get identityType => _identityType;

  void setIdentityType(String setValue) {
    _identityType = setValue;
    update();
  }

  Future<void> login(String countryCode, String phone, String password) async {
    _isLoading = true;
    update();
    final String fullPhoneNumber = countryCode + phone;

    Response? response = await authServiceInterface.login(
        phone: fullPhoneNumber, password: password);

    if (response!.statusCode == 200) {
      Map map = response.body;
      String token = '';
      token = map['data']['token'];
      setUserToken(token);
      PusherHelper.initilizePusher();
      updateToken().then((value) {
        Get.find<OutOfZoneController>().getZoneList();
        _navigateLogin(countryCode, phone, password);
      });
      _isLoading = false;
    } else if (response.statusCode == 202) {
      if (response.body['data']['is_phone_verified'] == 0) {
        final bool isPhoneNotVerified =
            response.body['data']['is_phone_verified'] == 0;
        final AuthController authController = Get.find<AuthController>();

        if (isPhoneNotVerified) {
          if (Get.find<SplashController>().config?.isFirebaseOtpVerification ??
              false) {
            authController.firebaseOtpSend(
                countryCode: countryCode,
                number: phone,
                from: VerificationForm.login);
          } else if (Get.find<SplashController>().config?.isSmsGateway ??
              false) {
            Get.to(() => VerificationScreen(
                countryCode: countryCode,
                number: phone,
                form: VerificationForm.login));
          } else {
            showCustomSnackBar('sms_gateway_not_integrate'.tr);
          }
        }
      }
    } else {
      _isLoading = false;
      ApiChecker.checkApi(response);
    }
    _isLoading = false;
    update();
  }

  bool logging = false;
  Future<void> logOut() async {
    logging = true;
    update();
    Response? response = await authServiceInterface.logOut();
    if (response!.statusCode == 200) {
      Get.find<RideController>().updateRoute(false, notify: true);
      Get.find<ProfileController>().stopLocationRecord();
      logging = false;
      Get.back();
      Get.offAll(() => const SignInScreen());

      PusherHelper().pusherDisconnectPusher();
    } else {
      logging = false;
      ApiChecker.checkApi(response);
    }
    update();
  }

  Future<void> permanentDelete() async {
    logging = true;
    update();
    Response? response = await authServiceInterface.permanentDelete();
    if (response!.statusCode == 200) {
      Get.find<RideController>().updateRoute(false, notify: true);
      Get.find<ProfileController>().stopLocationRecord();
      logging = false;
      Get.back();
      Get.offAll(() => const SignInScreen());
      showCustomSnackBar('successfully_delete_account'.tr, isError: false);
    } else {
      logging = false;
      ApiChecker.checkApi(response);
    }
    update();
  }

  static const String _draftKey = 'driver_registration_draft';

  Future<void> saveRegistrationDraft({int step = 1}) async {
    syncFullName();
    final prefs = await SharedPreferences.getInstance();
    final profileController = Get.find<ProfileController>();
    final Map<String, dynamic> draft = {
      'step': step,
      'isRideShare': isRideShare,
      'isParcelShare': isParcelShare,
      'fName': fNameController.text,
      'lName': lNameController.text,
      'fullName': fullNameController.text,
      'countryDialCode': countryDialCode,
      'phone': phoneController.text,
      'referralCode': referralCodeController.text,
      'selectedGender': _selectedGender,
      'email': emailController.text,
      'address': addressController.text,
      'identityType': _identityType,
      'identityNumber': identityNumberController.text,
      'identityExpireDate': identityExpireDate?.toIso8601String(),
      'pickedProfilePath': _pickedProfileFile?.path,
      'identityImagePaths': identityImages.map((e) => e.path).toList(),
      'vehiclePlate': vehiclePlateController.text,
      'vehicleColor': vehicleColorController.text,
      'vehicleBagCapacity': vehicleBagCapacityController.text,
      'vehicleHasAc': vehicleHasAc,
      'vehicleBrandId': profileController.selectedBrand?.id,
      'vehicleModelId': profileController.selectedModel.id,
      'vehicleCategoryId': profileController.selectedCategory.id,
      'vehicleFuelType': profileController.selectedFuelType,
      'vehicleLicenceExpireDate': profileController.startDate?.toIso8601String(),
      'criminalRecordPath': criminalRecordFile?.path,
      'drugTestPath': drugTestFile?.path,
    };
    await prefs.setString(_draftKey, jsonEncode(draft));
  }

  /// Saves the draft silently (used when the app goes to background / closes).
  Future<void> autoSaveRegistrationDraft(int step) async {
    if (step <= 0 || step != activeRegistrationStep) return;
    final bool isEmpty = fNameController.text.trim().isEmpty &&
        lNameController.text.trim().isEmpty &&
        phoneController.text.trim().isEmpty;
    if (isEmpty) return;
    try {
      await saveRegistrationDraft(step: step);
    } catch (_) {}
  }

  Future<bool> hasRegistrationDraft() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_draftKey);
  }

  Future<int> loadRegistrationDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKey);
    if (raw == null) return 1;
    try {
      final Map<String, dynamic> draft = jsonDecode(raw);
      isRideShare = draft['isRideShare'] ?? true;
      isParcelShare = draft['isParcelShare'] ?? true;
      fNameController.text = draft['fName'] ?? '';
      lNameController.text = draft['lName'] ?? '';
      fullNameController.text = (draft['fullName'] ?? '').toString().trim().isNotEmpty
          ? draft['fullName']
          : '${draft['fName'] ?? ''} ${draft['lName'] ?? ''}'.trim();
      countryDialCode = draft['countryDialCode'] ?? '+20';
      phoneController.text = draft['phone'] ?? '';
      referralCodeController.text = draft['referralCode'] ?? '';
      _selectedGender = draft['selectedGender'] ?? '';
      emailController.text = draft['email'] ?? '';
      addressController.text = draft['address'] ?? '';
      _identityType = draft['identityType'] ?? '';
      identityNumberController.text = draft['identityNumber'] ?? '';
      if (draft['identityExpireDate'] != null) {
        identityExpireDate = DateTime.tryParse(draft['identityExpireDate']);
      }
      if (draft['pickedProfilePath'] != null &&
          File(draft['pickedProfilePath']).existsSync()) {
        _pickedProfileFile = XFile(draft['pickedProfilePath']);
      }
      identityImages.clear();
      multipartList.clear();
      if (draft['identityImagePaths'] is List) {
        for (final path in draft['identityImagePaths']) {
          if (path is String && File(path).existsSync()) {
            final file = XFile(path);
            identityImages.add(file);
            multipartList.add(MultipartBody('identity_images[]', file));
          }
        }
      }
      vehiclePlateController.text = draft['vehiclePlate'] ?? '';
      vehicleColorController.text = draft['vehicleColor'] ?? '';
      vehicleBagCapacityController.text = draft['vehicleBagCapacity'] ?? '';
      vehicleHasAc = draft['vehicleHasAc'] ?? true;

      final profileController = Get.find<ProfileController>();
      if (draft['vehicleFuelType'] != null) {
        profileController.setFuelType(draft['vehicleFuelType'], false);
      }
      if (draft['vehicleLicenceExpireDate'] != null) {
        final dt = DateTime.tryParse(draft['vehicleLicenceExpireDate']);
        if (dt != null) {
          profileController.setStartDate(dt);
        }
      }
      if (draft['criminalRecordPath'] != null &&
          File(draft['criminalRecordPath']).existsSync()) {
        criminalRecordFile = XFile(draft['criminalRecordPath']);
      }
      if (draft['drugTestPath'] != null &&
          File(draft['drugTestPath']).existsSync()) {
        drugTestFile = XFile(draft['drugTestPath']);
      }
      update();
      return (draft['step'] is int) ? draft['step'] as int : 1;
    } catch (_) {
      return 1;
    }
  }

  Future<void> clearRegistrationDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
  }

  Future<void> register(String code, SignUpBody signUpBody) async {
    final ConfigModel? configModel = Get.find<SplashController>().config;
    final profileController = Get.find<ProfileController>();

    _isLoading = true;
    update();
    Response? response = await authServiceInterface.registration(
        signUpBody: signUpBody,
        profileImage: pickedProfileFile,
        identityImage: multipartList,
        criminalRecord: criminalRecordFile,
        drugTest: drugTestFile,
        vehicleDocuments: profileController.documents);
    if (response!.statusCode == 200) {
      activeRegistrationStep = 0;
      fNameController.clear();
      lNameController.clear();
      fullNameController.clear();
      passwordController.clear();
      phoneController.clear();
      confirmPasswordController.clear();
      emailController.clear();
      addressController.clear();
      identityNumberController.clear();
      identityExpireDate = null;
      _pickedProfileFile = null;
      identityImages.clear();
      multipartList.clear();
      referralCodeController.clear();
      _selectedGender = '';
      vehiclePlateController.clear();
      vehicleColorController.clear();
      vehicleBagCapacityController.clear();
      vehicleHasAc = true;
      criminalRecordFile = null;
      drugTestFile = null;
      profileController.clearVehicleData();
      profileController.documents.clear();
      await clearRegistrationDraft();
      _isLoading = false;

      if (configModel?.verification ?? false) {
        if (configModel?.isFirebaseOtpVerification ?? false) {
          Get.find<AuthController>().firebaseOtpSend(
            countryCode: code,
            number: signUpBody.phone?.replaceAll(code, '') ?? '',
            from: VerificationForm.login,
          );
        } else if (configModel?.isSmsGateway ?? false) {
          Get.to(() => VerificationScreen(
                countryCode: code,
                number: signUpBody.phone?.replaceAll(code, '') ?? '',
                form: VerificationForm.login,
              ));
        } else {
          showCustomSnackBar('sms_gateway_not_integrate'.tr);
        }
      } else {
        showCustomSnackBar('registration_completed_successfully'.tr,
            isError: false);
        Get.offAll(() => const SignInScreen());
      }
      Get.find<ProfileController>().updateFirstTimeShowBottomSheet(true);
    } else {
      _isLoading = false;
      ApiChecker.checkApi(response);
    }
    update();
  }

  _navigateLogin(String code, String phone, String password) {
    if (_isActiveRememberMe) {
      saveUserCredential(code, phone, password);
    } else {
      clearUserCredential();
    }
    Get.find<ProfileController>().getProfileInfo().then((value) {
      if (value.statusCode == 200) {
        if (value.body['data']['vehicle'] == null) {
          Get.find<ProfileController>().setProfileTypeIndex(2);
          Get.offAll(() => const ProfileScreen());
        } else if (Get.find<AuthController>().getZoneId() == '') {
          Get.offAll(() => const AccessLocationScreen());
        } else {
          Get.offAll(() => const DashboardScreen());
        }
        PusherHelper().driverTripRequestSubscribe(value.body['data']['id']);
      }
    });
  }

  Future<Response> sendOtp(
      {required String countryCode, required String number}) async {
    _isOtpSending = true;
    update();
    Response? response =
        await authServiceInterface.sendOtp(phone: countryCode + number);
    if (response!.statusCode == 200) {
      _isOtpSending = false;
      showCustomSnackBar('otp_sent_successfully'.tr, isError: false);
    } else {
      _isOtpSending = false;
      ApiChecker.checkApi(response);
    }
    update();
    return response;
  }

  Future<void> firebaseOtpSend(
      {required String countryCode,
      required String number,
      bool canRoute = true,
      required VerificationForm from}) async {
    _isOtpSending = true;
    update();

    Response? response = await authServiceInterface.isUserRegistered(
        phone: countryCode + number);
    if (response!.statusCode == 200) {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: countryCode + number,
        verificationCompleted: (PhoneAuthCredential credential) {},
        verificationFailed: (FirebaseAuthException e) {
          _isOtpSending = false;
          update();

          if (e.code == 'invalid-phone-number') {
            showCustomSnackBar('please_submit_a_valid_phone_number'.tr);
          } else {
            showCustomSnackBar(e.message?.replaceAll('_', ' ') ?? '');
          }
        },
        codeSent: (String vId, int? resendToken) {
          _isOtpSending = false;
          update();
          if (canRoute) {
            Get.to(() => VerificationScreen(
                countryCode: countryCode,
                number: number,
                session: vId,
                form: from));
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {},
      );
    } else {
      _isOtpSending = false;
      ApiChecker.checkApi(response);
      update();
    }
  }

  Future<Response?> otpVerification(String phoneNumber, String otp,
      {String password = '',
      required VerificationForm from,
      String? session}) async {
    _isLoading = true;
    update();

    Response? response;
    if (Get.find<SplashController>().config?.isFirebaseOtpVerification ??
        false) {
      response = await authServiceInterface.verifyFirebaseOtp(
          phone: phoneNumber, otp: otp, session: session!);
    } else {
      response =
          await authServiceInterface.verifyOtp(phone: phoneNumber, otp: otp);
    }

    if (response?.statusCode == 200) {
      clearVerificationCode();
      _isLoading = false;
      if (from == VerificationForm.signUp) {
        showDialog(
            context: Get.context!,
            builder: (_) => ApproveDialogWidget(
                icon: Images.waitForVerification,
                description: 'create_account_approve_description'.tr,
                title: 'registration_not_approve_yet'.tr,
                onYesPressed: () {
                  Get.offAll(() => const SignInScreen());
                }),
            barrierDismissible: false);
      } else if (from == VerificationForm.login) {
        Map map = response?.body;
        String token = '';
        token = map['data']['token'];
        setUserToken(token);
        _isLoading = false;
        updateToken().then((value) {
          Get.find<OutOfZoneController>().getZoneList();
          String countryCode =
              CountryCodeHelper.getCountryCode(phoneNumber) ?? '';
          _navigateLogin(
              countryCode, phoneNumber.replaceAll(countryCode, ''), password);
        });
      } else {
        Get.to(() => ResetPasswordScreen(phoneNumber: phoneNumber));
      }
    } else {
      _isLoading = false;
      ApiChecker.checkApi(response!);
    }
    update();
    return response;
  }

  Future<void> forgetPassword(String phone) async {
    _isLoading = true;
    update();
    Response? response = await authServiceInterface.forgetPassword(phone);
    if (response!.statusCode == 200) {
      _isLoading = false;
      SnackBarWidget('successfully_sent_otp'.tr, isError: false);
    } else {
      _isLoading = false;
      SnackBarWidget('invalid_number'.tr);
    }
    update();
  }

  Future<void> resetPassword(String phone, String password) async {
    _isLoading = true;
    update();
    Response? response =
        await authServiceInterface.resetPassword(phone, password);
    if (response!.statusCode == 200) {
      SnackBarWidget('password_change_successfully'.tr, isError: false);
      Get.offAll(() => const SignInScreen());
    } else {
      ApiChecker.checkApi(response);
    }
    _isLoading = false;
    update();
  }

  Future<void> changePassword(String password, String newPassword) async {
    _isLoading = true;
    update();
    Response? response =
        await authServiceInterface.changePassword(password, newPassword);
    if (response!.statusCode == 200) {
      SnackBarWidget('password_change_successfully'.tr, isError: false);
      Get.offAll(() => const DashboardScreen());
    } else {
      ApiChecker.checkApi(response);
    }
    _isLoading = false;
    update();
  }

  bool updateFcm = false;
  Future<void> updateToken() async {
    updateFcm = true;
    update();
    Response? response = await authServiceInterface.updateToken();
    if (response?.statusCode == 200) {
      updateFcm = false;
    } else {
      updateFcm = false;
      ApiChecker.checkApi(response!);
    }
    update();
  }

  String _verificationCode = '';
  String _otp = '';
  String get otp => _otp;
  String get verificationCode => _verificationCode;

  void updateVerificationCode(String query) {
    _verificationCode = query;
    if (_verificationCode.isNotEmpty) {
      _otp = _verificationCode;
    }
    update();
  }

  void clearVerificationCode({bool isUpdate = true}) {
    _otp = '';
    _verificationCode = '';
    if (isUpdate) {
      update();
    }
  }

  bool _isActiveRememberMe = false;
  bool get isActiveRememberMe => _isActiveRememberMe;

  void toggleTerms() {
    _acceptTerms = !_acceptTerms;
    update();
  }

  void toggleRememberMe() {
    _isActiveRememberMe = !_isActiveRememberMe;
    update();
  }

  void setRememberMe() {
    _isActiveRememberMe = true;
  }

  bool isLoggedIn() {
    return authServiceInterface.isLoggedIn();
  }

  Future<bool> clearSharedData() async {
    return authServiceInterface.clearSharedData();
  }

  void saveUserCredential(String code, String number, String password) {
    authServiceInterface.saveUserCredential(code, number, password);
  }

  String getUserNumber() {
    return authServiceInterface.getUserNumber();
  }

  String getUserCountryCode() {
    return authServiceInterface.getUserCountryCode();
  }

  String getLoginCountryCode() {
    return authServiceInterface.getLoginCountryCode();
  }

  String getUserPassword() {
    return authServiceInterface.getUserPassword();
  }

  bool isNotificationActive() {
    return authServiceInterface.isNotificationActive();
  }

  toggleNotificationSound() {
    authServiceInterface.toggleNotificationSound(!isNotificationActive());
    update();
  }

  Future<bool> clearUserCredential() async {
    return authServiceInterface.clearUserCredentials();
  }

  String getUserToken() {
    return authServiceInterface.getUserToken();
  }

  String getDeviceToken() {
    return authServiceInterface.getDeviceToken();
  }

  Future<void> setUserToken(String token) async {
    authServiceInterface.saveUserToken(token, getZoneId());
  }

  Future<void> updateZoneId(String zoneId) async {
    authServiceInterface.updateZone(zoneId);
  }

  String getZoneId() {
    return authServiceInterface.getZonId();
  }

  void saveRideCreatedTime() {
    authServiceInterface.saveRideCreatedTime(DateTime.now());
  }

  void remainingTime() async {
    String time = await authServiceInterface.remainingTime();
    if (time.isNotEmpty) {
      DateTime oldTime = DateTime.parse(time);
      DateTime newTime = DateTime.now();
      int diff = newTime.difference(oldTime).inSeconds;
      Get.find<OtpTimeCountController>().resumeCountingTime(diff);
    }
  }
}
