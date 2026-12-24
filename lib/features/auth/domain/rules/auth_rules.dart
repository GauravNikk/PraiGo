import '../../../../core/utils/result.dart';
import '../repositories/auth_repository.dart';

class AuthRules {
  AuthRules._();

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static const minPasswordLength = 4;
  static const maxPasswordLength = 8;
  static const minNameLength = 2;

  static Result<void, AuthFailure> validateName(String name) {
    final clean = name.trim();
    if (clean.isEmpty) {
      return const Failure(AuthFailure('Enter your name.', field: 'name'));
    }
    if (clean.length < minNameLength) {
      return const Failure(
        AuthFailure('Name must be at least 2 characters.', field: 'name'),
      );
    }
    return const Success(null);
  }

  static Result<void, AuthFailure> validateEmail(String email) {
    final clean = email.trim();
    if (clean.isEmpty) {
      return const Failure(AuthFailure('Enter your email.', field: 'email'));
    }
    if (!_emailPattern.hasMatch(clean)) {
      return const Failure(
        AuthFailure('Enter a valid email address.', field: 'email'),
      );
    }
    return const Success(null);
  }

  static Result<void, AuthFailure> validatePassword(String password) {
    if (password.isEmpty) {
      return const Failure(
        AuthFailure('Enter your password.', field: 'password'),
      );
    }
    if (password.length < minPasswordLength) {
      return const Failure(
        AuthFailure(
          'Password must be at least $minPasswordLength characters.',
          field: 'password',
        ),
      );
    }
    if (password.length > maxPasswordLength) {
      return const Failure(
        AuthFailure(
          'Password must be at most $maxPasswordLength characters.',
          field: 'password',
        ),
      );
    }
    return const Success(null);
  }
}
