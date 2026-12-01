import 'dart:convert';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ride_sharing_user_app/data/api_client.dart';
import 'package:ride_sharing_user_app/features/profile/domain/repositories/profile_repository_interface.dart';
import 'package:ride_sharing_user_app/util/app_constants.dart';
import 'package:ride_sharing_user_app/features/profile/domain/models/vehicle_body.dart';

class ProfileRepository implements ProfileRepositoryInterface {
  ApiClient apiClient;
  ProfileRepository({required this.apiClient});

  @override
  Future<Response?> profileOnlineOffline() async {
    return await apiClient.postData(AppConstants.onlineOfflineStatus, {});
  }

  @override
  Future<Response?> getProfileInfo() async {
    return await apiClient.getData(AppConstants.profileInfo);
  }

  @override
  Future<Response?> dailyLog() async {
    return await apiClient.getData(AppConstants.trackDriverLog);
  }

  @override
  Future<Response?> getVehicleModelList(int offset) async {
    return await apiClient.getData('${AppConstants.vehicleModelList}$offset');
  }

  @override
  Future<Response?> getVehicleBrandList(int offset) async {
    return await apiClient.getData('${AppConstants.vehicleBrandList}$offset');
  }

  @override
  Future<Response?> getCategoryList(int offset) async {
    return await apiClient
        .getData('${AppConstants.vehicleMainCategory}$offset');
  }

  @override
  Future<Response?> addNewVehicle(
      VehicleBody vehicleBody, List<MultipartDocument> file) async {
    return await apiClient.postMultipartData(
        AppConstants.addNewVehicle, vehicleBody.toJson(), [], null, file);
  }

  @override
  Future<Response?> updateVehicle(
      VehicleBody vehicleBody, String driverId) async {
    return await apiClient.postData(
      AppConstants.updateVehicle + driverId,
      vehicleBody.toJson(),
    );
  }

  @override
  Future<Response?> updateProfileInfo(
      String firstName,
      String lastname,
      String email,
      String identityType,
      String identityNumber,
      XFile? profile,
      List<MultipartBody>? identityImage,
      List<String> services,
      {String? identityExpireDate,
      XFile? criminalRecord,
      XFile? drugTest}) async {
    Map<String, String> fields = {};

    fields.addAll(<String, String>{
      '_method': 'put',
      'first_name': firstName,
      'last_name': lastname,
      'identification_type': identityType,
      'identification_number': identityNumber,
      'email': email,
      'service': jsonEncode(services)
    });
    if (identityExpireDate != null && identityExpireDate.isNotEmpty) {
      fields['identity_expire_date'] = identityExpireDate;
    }
    final List<MultipartBody> files = [...(identityImage ?? [])];
    if (criminalRecord != null) {
      files.add(MultipartBody('criminal_record', criminalRecord));
    }
    if (drugTest != null) {
      files.add(MultipartBody('drug_test', drugTest));
    }
    return await apiClient.postMultipartData(AppConstants.updateProfileInfo,
        fields, files, MultipartBody('profile_image', profile), []);
  }

  @override
  Future<Response> getProfileLevelInfo() async {
    return apiClient.getData(AppConstants.getProfileLevel);
  }

  @override
  Future<Response?> setDestinationMode(
      {required bool enabled,
      double? lat,
      double? lng,
      String? address}) async {
    final Map<String, dynamic> body = {
      'enabled': enabled ? 1 : 0,
    };
    if (enabled) {
      body['destination_lat'] = lat;
      body['destination_lng'] = lng;
      if (address != null && address.isNotEmpty) {
        body['destination_address'] = address;
      }
    }
    return await apiClient.postData(AppConstants.destinationMode, body);
  }

  @override
  Future add(value) {
    // TODO: implement add
    throw UnimplementedError();
  }

  @override
  Future delete(int id) {
    // TODO: implement delete
    throw UnimplementedError();
  }

  @override
  Future get(String id) {
    // TODO: implement get
    throw UnimplementedError();
  }

  @override
  Future getList({int? offset = 1}) {
    // TODO: implement getList
    throw UnimplementedError();
  }

  @override
  Future update(Map<String, dynamic> body, int id) {
    // TODO: implement update
    throw UnimplementedError();
  }
}
