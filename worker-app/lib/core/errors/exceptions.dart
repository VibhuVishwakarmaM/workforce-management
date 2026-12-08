/// Base exception for data-layer failures before mapping to domain failures.
class AppException implements Exception {
  const AppException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() =>
      code == null ? 'AppException($message)' : 'AppException($code: $message)';
}

/// Exception thrown when remote API or backend operations fail.
class ServerException extends AppException {
  const ServerException(super.message, {super.code});
}

/// Exception thrown when local storage or cache operations fail.
class CacheException extends AppException {
  const CacheException(super.message, {super.code});
}
