class AlertModel {
  final String id;
  final String title;
  final String message;
  final String city;
  final double radius;
  final bool active;
  final DateTime createdAt;

  AlertModel({
    required this.id,
    required this.title,
    required this.message,
    required this.city,
    required this.radius,
    required this.active,
    required this.createdAt,
  });

  factory AlertModel.fromJson(Map<String, dynamic> json) {
    return AlertModel(
      id: json['id'],
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      city: json['city'] ?? '',
      radius: (json['radius_m'] ?? 200).toDouble(),
      active: json['active'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}
