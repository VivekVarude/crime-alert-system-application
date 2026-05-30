import 'package:flutter/foundation.dart';
import '../models/crime_model.dart';
import '../services/supabase_service.dart';
import '../services/danger_zone_service.dart';

class CrimeProvider extends ChangeNotifier {
  List<CrimeModel> _crimes = [];
  List<CrimeModel> _pendingCrimes = [];
  final List<DangerZone> _dangerZones = [];
  bool _loading = false;
  String? _error;
  
  Map<String, int> _severityCounts = {};
  int _totalCrimes = 0;

  List<CrimeModel> get crimes => _crimes;
  List<CrimeModel> get pendingCrimes => _pendingCrimes;
  List<DangerZone> get dangerZones => _dangerZones;
  bool get loading => _loading;
  String? get error => _error;
  Map<String, int> get severityCounts => _severityCounts;
  int get totalCrimes => _totalCrimes;

  int get highSeverityCount => _severityCounts['critical'] ?? 0;
  int get mediumSeverityCount => _severityCounts['moderate'] ?? 0;
  int get lowSeverityCount => _severityCounts['minor'] ?? 0;

  Future<void> loadApprovedCrimes() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final crimeMaps = await SupabaseService.getApprovedCrimes();
      _crimes = crimeMaps.map((e) => CrimeModel.fromJson(e)).toList();
      _calculateStats();
    } catch (e) {
      _error = 'Failed to load crimes: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadPendingCrimes() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final crimeMaps = await SupabaseService.getPendingCrimes();
      _pendingCrimes = crimeMaps.map((e) => CrimeModel.fromJson(e)).toList();
    } catch (e) {
      _error = 'Failed to load pending crimes: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> approveCrime(String crimeId) async {
    try {
      await SupabaseService.approveCrime(crimeId);
      _pendingCrimes.removeWhere((c) => c.id == crimeId);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to approve: $e';
      notifyListeners();
    }
  }

  Future<void> rejectCrime(String crimeId) async {
    try {
      await SupabaseService.rejectCrime(crimeId);
      _pendingCrimes.removeWhere((c) => c.id == crimeId);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to reject: $e';
      notifyListeners();
    }
  }

  Future<void> reportCrime({
    required String reporterId,
    required String title,
    required String description,
    required String category,
    required String severity,
    required double lat,
    required double lon,
    String? city,
    String? address,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      await SupabaseService.reportCrime(
        reporterId: reporterId,
        title: title,
        description: description,
        category: category,
        severity: severity,
        lat: lat,
        lon: lon,
        city: city,
        address: address,
      );
    } catch (e) {
      _error = 'Failed to report crime: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void _calculateStats() {
    _severityCounts = {
      'critical': 0,
      'moderate': 0,
      'minor': 0,
    };

    for (var crime in _crimes) {
      switch (crime.severity) {
        case CrimeSeverity.critical:
          _severityCounts['critical'] = (_severityCounts['critical'] ?? 0) + 1;
          break;
        case CrimeSeverity.moderate:
          _severityCounts['moderate'] = (_severityCounts['moderate'] ?? 0) + 1;
          break;
        case CrimeSeverity.minor:
          _severityCounts['minor'] = (_severityCounts['minor'] ?? 0) + 1;
          break;
      }
    }

    _totalCrimes = _crimes.length;
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}