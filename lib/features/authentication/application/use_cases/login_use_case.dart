import '../../domain/entities/login_result.dart';
import '../../domain/repositories/authentication_repository.dart';

class LoginUseCase {
  const LoginUseCase(this._repository);

  final AuthenticationRepository _repository;

  Future<LoginResult> call({
    required String identifier,
    required String password,
  }) {
    return _repository.login(identifier: identifier.trim(), password: password);
  }
}
