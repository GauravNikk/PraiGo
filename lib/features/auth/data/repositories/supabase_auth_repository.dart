import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/result.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository(this._client);
  final SupabaseClient _client;

  static const _avatarsBucket = 'avatars';

  @override
  Future<UserProfile?> restoreSession() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _loadProfile(user);
  }

  @override
  Future<Result<UserProfile, AuthFailure>> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = res.user;
      if (user == null) {
        return const Failure(AuthFailure('Could not sign in. Try again.'));
      }
      return Success(await _loadProfile(user));
    } on AuthException catch (e) {
      return Failure(AuthFailure(e.message));
    } catch (_) {
      return const Failure(AuthFailure('Could not sign in right now.'));
    }
  }

  @override
  Future<Result<UserProfile, AuthFailure>> register({
    required String name,
    required String email,
    required String password,
    AvatarUpload? avatar,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim();

    try {
      final res = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: {'name': cleanName},
      );
      final user = res.user;
      if (user == null) {
        return const Failure(AuthFailure('Could not create account.'));
      }

      // If email confirmation is turned on in Supabase, there's no session yet
      // so RLS won't allow writing to Storage or profiles until they verify.
      if (res.session == null) {
        return const Failure(
          AuthFailure(
            'Account created! Verify your email, then log in.',
          ),
        );
      }

      String? avatarUrl;
      if (avatar != null) {
        avatarUrl = await _uploadAvatar(user.id, avatar);
        await _client.auth.updateUser(
          UserAttributes(data: {'name': cleanName, 'avatar_url': avatarUrl}),
        );
      }

      await _client.from('profiles').upsert({
        'id': user.id,
        'name': cleanName,
        'email': cleanEmail,
        'avatar_url': avatarUrl,
      });

      return Success(
        UserProfile(
          id: user.id,
          name: cleanName,
          email: cleanEmail,
          avatarUrl: avatarUrl,
        ),
      );
    } on AuthException catch (e) {
      return Failure(AuthFailure(e.message));
    } on StorageException catch (e) {
      return Failure(AuthFailure('Photo upload failed: ${e.message}'));
    } catch (_) {
      return const Failure(AuthFailure('Could not complete sign up.'));
    }
  }

  @override
  Future<Result<UserProfile, AuthFailure>> updateProfile({
    required String name,
    AvatarUpload? avatar,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      return const Failure(AuthFailure('Please log in again to edit profile.'));
    }

    final cleanName = name.trim();
    try {
      String? avatarUrl;
      if (avatar != null) {
        avatarUrl = await _uploadAvatar(user.id, avatar);
      } else {
        final existing = await _loadProfile(user);
        avatarUrl = existing.avatarUrl;
      }

      await _client.auth.updateUser(
        UserAttributes(
          data: {
            'name': cleanName,
            'avatar_url': ?avatarUrl,
          },
        ),
      );

      await _client.from('profiles').upsert({
        'id': user.id,
        'name': cleanName,
        'email': user.email ?? '',
        'avatar_url': avatarUrl,
      });

      return Success(
        UserProfile(
          id: user.id,
          name: cleanName,
          email: user.email ?? '',
          avatarUrl: avatarUrl,
        ),
      );
    } on AuthException catch (e) {
      return Failure(AuthFailure(e.message));
    } on StorageException catch (e) {
      return Failure(AuthFailure('Photo upload failed: ${e.message}'));
    } catch (_) {
      return const Failure(AuthFailure('Could not update profile right now.'));
    }
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  Future<String> _uploadAvatar(String userId, AvatarUpload avatar) async {
    final ext = avatar.extension.toLowerCase().replaceAll('.', '');
    final safeExt = switch (ext) {
      'png' => 'png',
      'webp' => 'webp',
      _ => 'jpg',
    };
    final contentType = switch (safeExt) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };

    final path = '$userId/avatar.$safeExt';
    await _client.storage
        .from(_avatarsBucket)
        .uploadBinary(
          path,
          avatar.bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    final url = _client.storage.from(_avatarsBucket).getPublicUrl(path);
    // Append timestamp so updated avatars bust image caches.
    return '$url?t=${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<UserProfile> _loadProfile(User user) async {
    final meta = user.userMetadata ?? const <String, dynamic>{};
    final metaName = meta['name'] is String ? (meta['name'] as String).trim() : '';
    final metaAvatar =
        meta['avatar_url'] is String ? meta['avatar_url'] as String : null;

    try {
      final row = await _client
          .from('profiles')
          .select('name, email, avatar_url')
          .eq('id', user.id)
          .maybeSingle();
      if (row != null) {
        return UserProfile(
          id: user.id,
          name: (row['name'] as String?)?.trim().isNotEmpty == true
              ? row['name'] as String
              : (metaName.isNotEmpty ? metaName : 'Student'),
          email: (row['email'] as String?) ?? user.email ?? '',
          avatarUrl: (row['avatar_url'] as String?) ?? metaAvatar,
        );
      }
    } catch (_) {
      // Fall back to auth user metadata if profiles table isn't ready yet.
    }

    return UserProfile(
      id: user.id,
      name: metaName.isNotEmpty
          ? metaName
          : (user.email?.split('@').first ?? 'Student'),
      email: user.email ?? '',
      avatarUrl: metaAvatar,
    );
  }
}

class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  static const _missingConfig = AuthFailure(
    'Supabase is not configured. Run with --dart-define-from-file=dart_defines.local.json',
  );

  @override
  Future<UserProfile?> restoreSession() async => null;

  @override
  Future<Result<UserProfile, AuthFailure>> signIn({
    required String email,
    required String password,
  }) async => const Failure(_missingConfig);

  @override
  Future<Result<UserProfile, AuthFailure>> register({
    required String name,
    required String email,
    required String password,
    AvatarUpload? avatar,
  }) async => const Failure(_missingConfig);

  @override
  Future<Result<UserProfile, AuthFailure>> updateProfile({
    required String name,
    AvatarUpload? avatar,
  }) async => const Failure(_missingConfig);

  @override
  Future<void> signOut() async {}
}
