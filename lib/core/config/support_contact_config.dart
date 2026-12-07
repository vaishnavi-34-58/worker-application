import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';

class SupportContactConfig {
  final String? phone;
  final String? email;

  const SupportContactConfig({this.phone, this.email});

  bool get hasPhone => phone != null && phone!.trim().isNotEmpty;

  String? get sanitizedPhone {
    if (phone == null) return null;
    final trimmed = phone!.trim();
    if (trimmed.isEmpty) return null;
    final cleaned = trimmed.replaceAll(RegExp(r'[^\d+]'), '');
    if (!RegExp(r'^\+?\d{3,15}$').hasMatch(cleaned)) return null;
    return cleaned;
  }

  factory SupportContactConfig.fromAppConfigJson(Map<String, dynamic> json) {
    final support = json['support'];
    if (support is Map<String, dynamic>) {
      final rawPhone =
          support['phone'] ??
          support['phoneNumber'] ??
          support['helpline'] ??
          json['supportPhone'] ??
          json['helplinePhone'];
      return SupportContactConfig(
        phone: rawPhone?.toString(),
        email: (support['email'] ?? json['supportEmail'])?.toString(),
      );
    }
    final topPhone = json['supportPhone'] ?? json['helplinePhone'];
    final topEmail = json['supportEmail'];
    if (topPhone != null || topEmail != null) {
      return SupportContactConfig(
        phone: topPhone?.toString(),
        email: topEmail?.toString(),
      );
    }
    return const SupportContactConfig();
  }
}

abstract class SupportContactRepository {
  Future<SupportContactConfig> getSupportContact();
}

class SupportContactRepositoryImpl implements SupportContactRepository {
  SupportContactRepositoryImpl(this._ref);

  final Ref _ref;
  SupportContactConfig? _cached;

  @override
  Future<SupportContactConfig> getSupportContact() async {
    if (_cached != null) return _cached!;
    try {
      final apiClient = _ref.read(apiClientProvider);
      final res = await apiClient.get(
        '/api/v1/app-config',
        requiresAuth: false,
      );
      if (res is Map<String, dynamic>) {
        final data = res['data'] is Map<String, dynamic>
            ? res['data'] as Map<String, dynamic>
            : res;
        final parsed = SupportContactConfig.fromAppConfigJson(data);
        if (parsed.sanitizedPhone != null) {
          _cached = parsed;
        }
        return parsed;
      }
    } catch (_) {
      // Missing/unreachable config must never fabricate a support phone number
    }
    return const SupportContactConfig();
  }
}

final supportContactRepositoryProvider = Provider<SupportContactRepository>((
  ref,
) {
  return SupportContactRepositoryImpl(ref);
});

final supportContactProvider = FutureProvider<SupportContactConfig>((ref) {
  return ref.watch(supportContactRepositoryProvider).getSupportContact();
});

typedef PhoneCallLauncher = Future<bool> Function(Uri telUri);

final phoneCallLauncherProvider = Provider<PhoneCallLauncher>((ref) {
  return (Uri telUri) async {
    try {
      if (await canLaunchUrl(telUri)) {
        return await launchUrl(telUri, mode: LaunchMode.externalApplication);
      }
      // On Android 11+, package-visibility queries can occasionally cause
      // canLaunchUrl to return false even when a dialer handles tel: intents.
      return await launchUrl(telUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  };
});
