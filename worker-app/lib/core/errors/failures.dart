/// Domain-level failure hierarchy returned across repository boundaries.
sealed class AppFailure {
  const AppFailure(this.message);

  final String message;
}

/// Failure representing backend, network, or API errors.
final class ServerFailure extends AppFailure {
  const ServerFailure(super.message);
}

/// Failure representing local persistence or cache errors.
final class CacheFailure extends AppFailure {
  const CacheFailure(super.message);
}

/// Failure representing GPS or location permission/service errors.
final class LocationFailure extends AppFailure {
  const LocationFailure(super.message);
}

/// Fallback failure for unexpected runtime errors.
final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure([super.message = 'An unexpected error occurred.']);
}
