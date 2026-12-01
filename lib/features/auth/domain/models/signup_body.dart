import 'dart:convert';
import 'package:ride_sharing_user_app/features/profile/domain/models/vehicle_body.dart';

class SignUpBody {
  String? fName;
  String? lName;
  String? phone;
  String? email;
  String? password;
  String? confirmPassword;
  String? address;
  String? identificationType;
  String? identityNumber;
  String? identityExpireDate;
  String? deviceToken;
  String? referralCode;
  List<String>? services;
  String? fcmToken;
  String? gender;
  VehicleBody? vehicleBody;

  SignUpBody(
      {this.fName,
      this.lName,
      this.phone,
      this.email,
      this.password,
      this.confirmPassword,
      this.address,
      this.identificationType,
      this.identityNumber,
      this.identityExpireDate,
      this.deviceToken,
      this.services,
      this.referralCode,
      this.fcmToken,
      this.gender,
      this.vehicleBody});

  SignUpBody.fromJson(Map<String, dynamic> json) {
    fName = json['first_name'];
    lName = json['last_name'];
    phone = json['phone'];
    password = json['password'];
    confirmPassword = json['confirm_password'];
    email = json['email'];
    address = json['address'];
    identificationType = json['identification_type'];
    identityNumber = json['identification_number'];
    identityExpireDate = json['identity_expire_date'];
    deviceToken = json['fcm_token'];
    referralCode = json['referral_code'];
    fcmToken = json['fcm_token'];
    gender = json['gender'];
  }

  Map<String, String> toJson() {
    final Map<String, String> data = <String, String>{};
    data['first_name'] = fName!;
    data['last_name'] = lName!;
    data['phone'] = phone!;
    data['password'] = password!;
    data['confirm_password'] = confirmPassword!;
    data['email'] = email!;
    data['address'] = address!;
    data['identification_type'] = identificationType!;
    data['identification_number'] = identityNumber ?? '';
    if (identityExpireDate != null && identityExpireDate!.isNotEmpty) {
      data['identity_expire_date'] = identityExpireDate!;
    }
    data['fcm_token'] = deviceToken ?? '';
    data['service'] = jsonEncode(services);
    data['referral_code'] = referralCode ?? '';
    data['fcm_token'] = fcmToken ?? '';
    data['gender'] = gender ?? '';
    if (vehicleBody != null) {
      data.addAll(vehicleBody!.toJson());
    }
    return data;
  }
}
