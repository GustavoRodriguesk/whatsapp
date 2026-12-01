class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.details = const {},
  });

  final String message;
  final int? statusCode;
  final Map<String, dynamic> details;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;

  @override
  String toString() => message;
}
