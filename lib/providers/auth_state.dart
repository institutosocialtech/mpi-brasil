sealed class AuthState {
  const AuthState();
}

class Authenticated extends AuthState {
  final String token;
  final String userId;
  final String refreshToken;
  final DateTime expirationDate;
  final int authEpoch;

  const Authenticated({
    required this.token,
    required this.userId,
    required this.refreshToken,
    required this.expirationDate,
    this.authEpoch = 0,
  });
}

class Unauthenticated extends AuthState {
  const Unauthenticated();
}
