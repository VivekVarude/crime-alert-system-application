import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../models/crime_model.dart';
import 'notification_service.dart';
import 'supabase_service.dart';

enum AreaType { village, city }

class DangerZoneThresholds {
  static const int villageThreshold = 3;
  static const int cityThreshold = 10;
  static const double zoneRadiusMeters = 1000;
}

class DangerZone {
  final String id;
  final double centerLat;
  final double centerLon;
  final double radiusMeters;
  final int crimeCount;
  final int highSeverityCount;
  final int mediumSeverityCount;
  final int lowSeverityCount;

  int get criticalCount => highSeverityCount;
  int get moderateCount => mediumSeverityCount;
  int get minorCount => lowSeverityCount;
  final AreaType areaType;
  final bool isActive;
  final DateTime detectedAt;

  DangerZone({
    required this.id,
    required this.centerLat,
    required this.centerLon,
    required this.radiusMeters,
    required this.crimeCount,
    required this.highSeverityCount,
    required this.mediumSeverityCount,
    required this.lowSeverityCount,
    required this.areaType,
    required this.isActive,
    required this.detectedAt,
  });

  int get threshold =>
      areaType == AreaType.city
          ? DangerZoneThresholds.cityThreshold
          : DangerZoneThresholds.villageThreshold;

  bool get isExceeded => crimeCount >= threshold;

  String get severityLevel {
    if (highSeverityCount > threshold ~/ 2) return 'HIGH';
    if (mediumSeverityCount > threshold ~/ 2) return 'MEDIUM';
    return 'LOW';
  }
}

class DangerZoneService {
  static Timer? _monitoringTimer;
  static final Set<String> _notifiedZoneIds = {};

  static Future<List<DangerZone>> detectDangerZones({
    required double userLat,
    required double userLon,
    required AreaType areaType,
    double searchRadiusMeters = 10000,
  }) async {
    final crimes = await SupabaseService.getApprovedCrimes().timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw TimeoutException('Crime data fetch timed out'),
    );
    final crimeModels = crimes.map((e) => CrimeModel.fromJson(e)).toList();

    final clusters = _clusterCrimes(
      crimeModels: crimeModels,
      centerLat: userLat,
      centerLon: userLon,
      searchRadiusMeters: searchRadiusMeters,
      clusterRadiusMeters: DangerZoneThresholds.zoneRadiusMeters,
    );

    final zones = <DangerZone>[];
    for (var i = 0; i < clusters.length; i++) {
      final cluster = clusters[i];
      final crimesInCluster = cluster['crimes'] as List<CrimeModel>;

      final highCount = crimesInCluster.where((c) => c.severity == CrimeSeverity.critical).length;
      final mediumCount = crimesInCluster.where((c) => c.severity == CrimeSeverity.moderate).length;
      final lowCount = crimesInCluster.where((c) => c.severity == CrimeSeverity.minor).length;
      final totalCount = crimesInCluster.length;

      final threshold = areaType == AreaType.city
          ? DangerZoneThresholds.cityThreshold
          : DangerZoneThresholds.villageThreshold;

      if (totalCount >= threshold) {
        zones.add(
          DangerZone(
            id: 'zone_$i',
            centerLat: cluster['lat'] as double,
            centerLon: cluster['lon'] as double,
            radiusMeters: DangerZoneThresholds.zoneRadiusMeters,
            crimeCount: totalCount,
            highSeverityCount: highCount,
            mediumSeverityCount: mediumCount,
            lowSeverityCount: lowCount,
            areaType: areaType,
            isActive: true,
            detectedAt: DateTime.now(),
          ),
        );
      }
    }

    return zones;
  }

  static List<Map<String, dynamic>> _clusterCrimes({
    required List<CrimeModel> crimeModels,
    required double centerLat,
    required double centerLon,
    required double searchRadiusMeters,
    required double clusterRadiusMeters,
  }) {
    final clusters = <Map<String, dynamic>>[];
    final processed = <String>{};

    for (final crime in crimeModels) {
      if (processed.contains(crime.id)) continue;

      final distance = Geolocator.distanceBetween(
        centerLat,
        centerLon,
        crime.latitude,
        crime.longitude,
      );

      if (distance > searchRadiusMeters) continue;

      final clusterCrimes = <CrimeModel>[crime];
      processed.add(crime.id);

      for (final other in crimeModels) {
        if (processed.contains(other.id)) continue;

        final distBetween = Geolocator.distanceBetween(
          crime.latitude,
          crime.longitude,
          other.latitude,
          other.longitude,
        );

        if (distBetween <= clusterRadiusMeters) {
          clusterCrimes.add(other);
          processed.add(other.id);
        }
      }

      if (clusterCrimes.isNotEmpty) {
        final avgLat = clusterCrimes.map((c) => c.latitude).reduce((a, b) => a + b) / clusterCrimes.length;
        final avgLon = clusterCrimes.map((c) => c.longitude).reduce((a, b) => a + b) / clusterCrimes.length;

        clusters.add({
          'lat': avgLat,
          'lon': avgLon,
          'crimes': clusterCrimes,
        });
      }
    }

    return clusters;
  }

  static Future<void> checkAndNotify({
    required double userLat,
    required double userLon,
    required AreaType areaType,
  }) async {
    final zones = await detectDangerZones(
      userLat: userLat,
      userLon: userLon,
      areaType: areaType,
    );

    for (final zone in zones) {
      if (zone.isExceeded && !_notifiedZoneIds.contains(zone.id)) {
        _notifiedZoneIds.add(zone.id);

        NotificationService.showDangerAlert(
          title: '⚠️ DANGER ZONE ALERT',
          body:
              '${zone.crimeCount} crimes detected in this area. ${zone.highSeverityCount} high severity.',
          latitude: zone.centerLat,
          longitude: zone.centerLon,
        );
      }
    }
  }

  static void startMonitoring({
    required AreaType areaType,
    Duration interval = const Duration(seconds: 30),
  }) {
    _monitoringTimer?.cancel();
    _monitoringTimer = Timer.periodic(interval, (_) async {
      try {
        final permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          return;
        }

        final position = await Geolocator.getCurrentPosition();
        await checkAndNotify(
          userLat: position.latitude,
          userLon: position.longitude,
          areaType: areaType,
        );
      } catch (_) {}
    });
  }

  static void stopMonitoring() {
    _monitoringTimer?.cancel();
    _monitoringTimer = null;
  }

  static void clearNotificationHistory() {
    _notifiedZoneIds.clear();
  }
}
