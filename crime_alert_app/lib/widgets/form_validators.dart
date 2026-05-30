class FormValidators {
  static String? validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }
    
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value)) {
      return 'Please enter a valid email';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? validateTitle(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Title is required';
    }
    if (value.length < 3) {
      return 'Title must be at least 3 characters';
    }
    if (value.length > 100) {
      return 'Title must be less than 100 characters';
    }
    return null;
  }

  static String? validateDescription(String? value) {
    if (value != null && value.length > 500) {
      return 'Description must be less than 500 characters';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    if (value == null || value.isEmpty) {
      return null; // Phone is optional
    }
    
    final phoneRegex = RegExp(r'^\+?[\d\s-]{10,}$');
    if (!phoneRegex.hasMatch(value)) {
      return 'Please enter a valid phone number';
    }
    return null;
  }

  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Name is required';
    }
    if (value.length < 2) {
      return 'Name must be at least 2 characters';
    }
    if (value.length > 50) {
      return 'Name must be less than 50 characters';
    }
    return null;
  }
}

class AppExceptions {
  static String handleError(dynamic error) {
    if (error == null) {
      return 'An unknown error occurred';
    }

    final errorStr = error.toString().toLowerCase();

    if (errorStr.contains('network')) {
      return 'Please check your internet connection';
    }
    if (errorStr.contains('timeout')) {
      return 'Request timed out. Please try again';
    }
    if (errorStr.contains('permission')) {
      return 'Permission denied';
    }
    if (errorStr.contains('auth') || errorStr.contains('unauthorized')) {
      return 'Authentication failed. Please login again';
    }

    return 'An error occurred. Please try again';
  }

  static String handleAuthError(dynamic error) {
    if (error == null) {
      return 'Authentication failed';
    }

    final errorStr = error.toString().toLowerCase();

    if (errorStr.contains('invalid')) {
      return 'Invalid email or password';
    }
    if (errorStr.contains('not found')) {
      return 'User not found';
    }
    if (errorStr.contains('email')) {
      return 'Email already in use';
    }

    return 'Authentication failed. Please try again';
  }
}