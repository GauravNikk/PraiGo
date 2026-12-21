import 'dart:typed_data';

import '../../../../core/utils/result.dart';
import '../entities/user_profile.dart';

class AuthFailure {
  const AuthFailure(this.message, {this.field});
  final String message;
  final String? field;

  @override
  String toString() => message;
}

class AvatarUpload {
  const AvatarUpload({required this.bytes, required this.extension});
  final Uint8List bytes;
  final String extension;
}

abstract interface class AuthRepository {
  Future<UserProfile?> restoreSession();

  Future<Result<UserProfile, AuthFailure>> signIn({
    required String email,
    required String password,
  });

  Future<Result<UserProfile, AuthFailure>> register({
    required String name,
    required String email,
    required String password,
    AvatarUpload? avatar,
  });

  Future<Result<UserProfile, AuthFailure>> updateProfile({
    required String name,
    AvatarUpload? avatar,
  });

  Future<void> signOut();
}
