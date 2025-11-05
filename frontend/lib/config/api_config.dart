class ApiConfig {
  // static const String baseUrl = 'http://localhost:5001/api';
  static const String baseUrl = 'http://13.233.40.245/api';

  
  // Auth endpoints
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String checkUnlock = '/auth/check-unlock';
  static const String me = '/auth/me';
  
  // User endpoints
  static const String users = '/users';
  
  // Submission endpoints
  static const String submissions = '/submissions';
  
  // AI endpoints
  static const String aiSuggestions = '/ai/suggestions';
  static const String aiGenerate = '/ai/generate';
  static const String aiConfig = '/ai/config';
  
  // Winners endpoints
  static const String winners = '/winners';
  static const String winnersToday = '/winners/today';
  static const String checkMatches = '/winners/check-matches';
  
  // Reports endpoints
  static const String revenue = '/reports/revenue';
  static const String revenueByType = '/reports/revenue-by-type';
  static const String topUsers = '/reports/top-users';
  static const String topNumbers = '/reports/top-numbers';
  static const String aiAccuracy = '/reports/ai-accuracy';
  static const String overview = '/reports/overview';
}

