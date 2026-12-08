import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/verification/data/models/verification_status_model.dart';

class CachedWorkerSessionSnapshot {
  const CachedWorkerSessionSnapshot({
    this.profile,
    this.verificationStatus,
    this.photoUrl,
    this.savedAt,
  });

  final WorkerProfileModel? profile;
  final VerificationStatusModel? verificationStatus;
  final String? photoUrl;
  final DateTime? savedAt;
}

/// Persists the last server-verified worker profile & verification status locally
/// scoped by worker ID so temporary offline cold starts do not force verified
/// workers back into onboarding. Cleared on logout and 401 session expiry.
abstract interface class WorkerSessionCache {
  Future<void> saveSnapshot({
    WorkerProfileModel? profile,
    VerificationStatusModel? verificationStatus,
    String? photoUrl,
  });

  Future<CachedWorkerSessionSnapshot?> loadSnapshot();

  Future<void> clearSnapshot();
}

class SharedPreferencesWorkerSessionCache implements WorkerSessionCache {
  SharedPreferencesWorkerSessionCache({this.tokenStorage});

  final TokenStorage? tokenStorage;
  static const String _keyPrefix = 'sevanest_verified_worker_snapshot';
  final Map<String, String> _memoryFallback = <String, String>{};

  Future<SharedPreferences?> _tryPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<String> _storageKey() async {
    try {
      final workerId = await tokenStorage?.getWorkerId();
      if (workerId != null && workerId.trim().isNotEmpty) {
        return '${_keyPrefix}_${workerId.trim()}';
      }
    } catch (_) {}
    return _keyPrefix;
  }

  @override
  Future<void> saveSnapshot({
    WorkerProfileModel? profile,
    VerificationStatusModel? verificationStatus,
    String? photoUrl,
  }) async {
    if (profile == null && verificationStatus == null) return;
    try {
      final key = await _storageKey();
      final payload = <String, dynamic>{
        if (profile != null) 'profile': profile.toJson(),
        if (verificationStatus != null)
          'verificationStatus': verificationStatus.toJson(),
        if (photoUrl != null && photoUrl.trim().isNotEmpty)
          'photoUrl': photoUrl.trim(),
        'savedAt': DateTime.now().toUtc().toIso8601String(),
      };
      final encoded = jsonEncode(payload);
      _memoryFallback[key] = encoded;
      final prefs = await _tryPrefs();
      if (prefs != null) {
        await prefs.setString(key, encoded);
        if (key != _keyPrefix) {
          await prefs.remove(_keyPrefix);
        }
      }
    } catch (e) {
      debugPrint('[SESSION_CACHE] Could not save snapshot: $e');
    }
  }

  @override
  Future<CachedWorkerSessionSnapshot?> loadSnapshot() async {
    try {
      final key = await _storageKey();
      final prefs = await _tryPrefs();
      var raw = prefs?.getString(key) ?? _memoryFallback[key];
      if (raw == null && key != _keyPrefix) {
        raw = prefs?.getString(_keyPrefix) ?? _memoryFallback[_keyPrefix];
      }
      if (raw == null || raw.trim().isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);

      WorkerProfileModel? profile;
      if (map['profile'] is Map) {
        profile = WorkerProfileModel.fromJson(
          Map<String, dynamic>.from(map['profile'] as Map),
        );
      }

      VerificationStatusModel? status;
      if (map['verificationStatus'] is Map) {
        status = VerificationStatusModel.fromJson(
          Map<String, dynamic>.from(map['verificationStatus'] as Map),
        );
      }

      final photoUrl = map['photoUrl']?.toString();
      final savedAt = map['savedAt'] != null
          ? DateTime.tryParse(map['savedAt'].toString())
          : null;

      if (profile == null && status == null) return null;

      return CachedWorkerSessionSnapshot(
        profile: profile,
        verificationStatus: status,
        photoUrl: photoUrl,
        savedAt: savedAt,
      );
    } catch (e) {
      debugPrint('[SESSION_CACHE] Could not load snapshot: $e');
      return null;
    }
  }

  @override
  Future<void> clearSnapshot() async {
    try {
      final key = await _storageKey();
      _memoryFallback.remove(key);
      _memoryFallback.remove(_keyPrefix);
      final prefs = await _tryPrefs();
      if (prefs != null) {
        if (key != _keyPrefix) {
          await prefs.remove(key);
        }
        await prefs.remove(_keyPrefix);
      }
    } catch (e) {
      debugPrint('[SESSION_CACHE] Could not clear snapshot: $e');
    }
  }
}
