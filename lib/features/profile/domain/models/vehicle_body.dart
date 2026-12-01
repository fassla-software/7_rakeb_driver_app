class VehicleBody {
  String? brandId;
  String? modelId;
  String? categoryId;
  String? licencePlateNumber;
  String? licenceExpireDate;
  String? vinNumber;
  String? transmission;
  String? fuelType;
  String? driverId;
  String? ownership;
  String? parcelCapacityWeight;
  bool? hasAc;
  int? bagCapacity;

  VehicleBody(
      {this.brandId,
      this.modelId,
      this.categoryId,
      this.licencePlateNumber,
      this.licenceExpireDate,
      this.vinNumber,
      this.transmission,
      this.fuelType,
      this.driverId,
      this.ownership,
      this.parcelCapacityWeight,
      this.hasAc,
      this.bagCapacity});

  VehicleBody.fromJson(Map<String, dynamic> json) {
    brandId = json['brand_id'];
    modelId = json['model_id'];
    categoryId = json['category_id'];
    licencePlateNumber = json['licence_plate_number'];
    licenceExpireDate = json['licence_expire_date'];
    vinNumber = json['vin_number'];
    transmission = json['transmission'];
    fuelType = json['fuel_type'];
    driverId = json['driver_id'];
    ownership = json['ownership'];
    parcelCapacityWeight = json['parcel_weight_capacity'];
    if (json['has_ac'] != null) {
      hasAc = json['has_ac'] == true || json['has_ac'] == 1 || json['has_ac'] == '1';
    }
    if (json['bag_capacity'] != null) {
      bagCapacity = int.tryParse(json['bag_capacity'].toString());
    }
  }

  Map<String, String> toJson() {
    final Map<String, String> data = <String, String>{};
    if (brandId != null) data['brand_id'] = brandId!;
    if (modelId != null) data['model_id'] = modelId!;
    if (categoryId != null) data['category_id'] = categoryId!;
    if (licencePlateNumber != null) data['licence_plate_number'] = licencePlateNumber!;
    if (licenceExpireDate != null) data['licence_expire_date'] = licenceExpireDate!;
    if (vinNumber != null) data['vin_number'] = vinNumber!;
    if (transmission != null) data['transmission'] = transmission!;
    if (fuelType != null) data['fuel_type'] = fuelType!;
    if (driverId != null && driverId!.isNotEmpty) data['driver_id'] = driverId!;
    if (ownership != null) data['ownership'] = ownership!;
    if (parcelCapacityWeight != null) data['parcel_weight_capacity'] = parcelCapacityWeight!;
    if (hasAc != null) data['has_ac'] = hasAc! ? '1' : '0';
    if (bagCapacity != null) data['bag_capacity'] = bagCapacity.toString();
    return data;
  }
}
