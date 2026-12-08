final class AuthCredentialsException implements Exception {
  const new([this.message = 'SIAPkerja credentials were rejected.']);

  final String message;

  @override
  String toString() => 'AuthCredentialsException: $message';
}

final class SsoFlowException implements Exception {
  const new({required this.step, required this.message});

  final int step;
  final String message;

  @override
  String toString() => 'SsoFlowException(step $step): $message';
}

final class MagangHubApiException implements Exception {
  const new({required this.message, this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'MagangHubApiException($statusCode): $message';
}
