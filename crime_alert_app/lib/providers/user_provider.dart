import 'package:flutter/foundation.dart';
import '../services/supabase_service.dart';
import '../services/notification_service.dart';

enum AuthStatus { initial, authenticated, unauthenticated, loading }

class UserProvider extends ChangeNotifier {
  Map<String, dynamic>? _currentUser;
  AuthStatus _status = AuthStatus.initial;
  String? _error;
  String? get _fcmToken => NotificationService.token;

  Map<String, dynamic>? get currentUser => _currentUser;
  AuthStatus get status => _status;
  String? get error => _error;
  
  bool get isAdmin => (_currentUser?['role'] ?? '').toString().toLowerCase() == 'admin';
  bool get isPolice => (_currentUser?['role'] ?? '').toString().toLowerCase() == 'police';
  bool get isLoggedIn => _status == AuthStatus.authenticated;
  String get userName => _currentUser?['name'] ?? 'User';
  String get userRole => _currentUser?['role'] ?? 'user';

  Future<bool> login(String email, String password) async {
    _status = AuthStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final user = await SupabaseService.login(email: email, password: password);
      
      if (user != null) {
        _currentUser = user;
        _status = AuthStatus.authenticated;
        
        // Save FCM token
        final fcmToken = _fcmToken;
        if (fcmToken != null && user['id'] != null) {
          await SupabaseService.saveFCMToken(user['id'], fcmToken);
        }
        
        notifyListeners();
        return true;
      } else {
        _error = 'Invalid email or password';
        _status = AuthStatus.unauthenticated;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = 'Login failed: $e';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    _status = AuthStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final user = await SupabaseService.register(
        name: name,
        phone: phone,
        email: email,
        password: password,
      );

      if (user != null) {
        _currentUser = user;
        _status = AuthStatus.authenticated;
        notifyListeners();
        return true;
      } else {
        _error = 'Registration failed';
        _status = AuthStatus.unauthenticated;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = 'Registration failed: $e';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await SupabaseService.logout();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}