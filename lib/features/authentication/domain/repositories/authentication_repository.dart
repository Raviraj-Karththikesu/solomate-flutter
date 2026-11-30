import '../entities/login_result.dart';

abstract interface class AuthenticationRepository {
  Future<LoginResult> login({
    required String identifier,
    required String password,
  });
}
