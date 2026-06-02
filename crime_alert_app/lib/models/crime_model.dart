enum CrimeSeverity { minor, moderate, critical }

enum CrimeStatus { reported, verified, inProgress, resolved, dismissed }

class CrimeModel {
  final String id;
  final String reporterId;
  final String title;
  final String description;
  final String category;
  final CrimeSeverity severity;
  final CrimeStatus status;
  final String? city;
  final String? address;
  final double latitude;
  final double longitude;
  final DateTime incidentTime;
  final DateTime createdAt;
  final String? verifiedBy;

  CrimeModel({
    required this.id,
    required this.reporterId,
    required this.title,
    required this.description,
    required this.category,
    required this.severity,
    required this.status,
    this.city,
    this.address,
    required this.latitude,
    required this.longitude,
    required this.incidentTime,
    required this.createdAt,
    this.verifiedBy,
  });

  factory CrimeModel.fromJson(Map<String, dynamic> json) {
    double lat = 0, lon = 0;
    final loc = json['location'];
    if (loc is Map && loc['coordinates'] != null) {
      final coords = loc['coordinates'] as List;
      if (coords.length >= 2) {
        lon = (coords[0] as num).toDouble();
        lat = (coords[1] as num).toDouble();
      }
    } else if (loc is String) {
      final match = RegExp(r'POINT\(([-0-9.]+)\s+([-0-9.]+)\)').firstMatch(loc);
      if (match != null) {
        lon = double.parse(match.group(1)!);
        lat = double.parse(match.group(2)!);
      }
    }
    if (lat == 0 && json['latitude'] != null) {
      lat = (json['latitude'] as num).toDouble();
      lon = (json['longitude'] as num?)?.toDouble() ?? 0;
    }

    return CrimeModel(
      id: json['id'] ?? '',
      reporterId: json['reporter_id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      category: json['category'] ?? '',
      severity: _parseSeverity(json['severity']),
      status: _parseStatus(json['status']),
      city: json['city'],
      address: json['address'],
      latitude: lat,
      longitude: lon,
      incidentTime: json['incident_time'] != null
          ? DateTime.parse(json['incident_time'])
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      verifiedBy: json['verified_by'],
    );
  }

  static CrimeSeverity _parseSeverity(dynamic value) {
    final s = (value ?? 'minor').toString().toLowerCase();
    if (s == 'critical') return CrimeSeverity.critical;
    if (s == 'moderate') return CrimeSeverity.moderate;
    return CrimeSeverity.minor;
  }

  static CrimeStatus _parseStatus(dynamic value) {
    final s = (value ?? 'reported').toString().toLowerCase();
    if (s == 'verified') return CrimeStatus.verified;
    if (s == 'in_progress') return CrimeStatus.inProgress;
    if (s == 'resolved') return CrimeStatus.resolved;
    if (s == 'dismissed') return CrimeStatus.dismissed;
    return CrimeStatus.reported;
  }

  Map<String, dynamic> toJson() => {
        'reporter_id': reporterId,
        'title': title,
        'description': description,
        'category': category,
        'severity': severity.name,
        'status': _statusValue(status),
        'city': city,
        'address': address,
        'location': 'POINT($longitude $latitude)',
        'incident_time': incidentTime.toIso8601String(),
      };

  String get formattedDate {
    return '${incidentTime.day.toString().padLeft(2, '0')}/${incidentTime.month.toString().padLeft(2, '0')}/${incidentTime.year}';
  }

  String get formattedTime {
    final hour = incidentTime.hour;
    final minute = incidentTime.minute;
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  static String _statusValue(CrimeStatus status) {
    if (status == CrimeStatus.inProgress) return 'in_progress';
    return status.name;
  }
}
