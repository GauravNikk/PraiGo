import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/utils/result.dart';
import '../../data/repositories/supabase_auth_repository.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (AppEnv.hasValidSupabaseConfig) {
    return SupabaseAuthRepository(Supabase.instance.client);
  }
  return const UnconfiguredAuthRepository();
});

class AuthController extends AsyncNotifier<UserProfile?> {
  @override
  Future<UserProfile?> build() => ref.read(authRepositoryProvider).restoreSession();

  Future<Result<UserProfile, AuthFailure>> signIn({
    required String email,
    required String password,
  }) async {
    final res = await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    if (res case Success(:final value)) {
      state = AsyncData(value);
    }
    return res;
  }

  Future<Result<UserProfile, AuthFailure>> register({
    required String name,
    required String email,
    required String password,
    AvatarUpload? avatar,
  }) async {
    final res = await ref
        .read(authRepositoryProvider)
        .register(
          name: name,
          email: email,
          password: password,
          avatar: avatar,
        );
    if (res case Success(:final value)) {
      state = AsyncData(value);
    }
    return res;
  }

  Future<Result<UserProfile, AuthFailure>> updateProfile({
    required String name,
    AvatarUpload? avatar,
  }) async {
    final res = await ref
        .read(authRepositoryProvider)
        .updateProfile(name: name, avatar: avatar);
    if (res case Success(:final value)) {
      state = AsyncData(value);
    }
    return res;
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const AsyncData(null);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, UserProfile?>(AuthController.new);
