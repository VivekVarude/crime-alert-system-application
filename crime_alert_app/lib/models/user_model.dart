class UserModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String? fcmToken;
  final DateTime? locationUpdatedAt;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.fcmToken,
    this.locationUpdatedAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'],
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      fcmToken: json['fcm_token'],
      locationUpdatedAt: json['location_updated_at'] != null
          ? DateTime.parse(json['location_updated_at'])
          : null,
    );
  }
}
