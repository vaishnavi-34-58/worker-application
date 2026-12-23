import 'dart:convert';

/// Utility functions for Indian mobile number validation, phone number normalization,
/// and error message sanitization across authentication and onboarding workflows.
abstract final class PhoneNumberUtils {
  /// Validates whether a mobile number is a valid 10-digit Indian mobile number
  /// starting with 6, 7, 8, or 9.
  static bool isValidIndianMobile(String? mobile) {
    if (mobile == null) return false;
    final cleaned = mobile.replaceAll(RegExp(r'\D'), '');
    return RegExp(r'^[6-9]\d{9}$').hasMatch(cleaned);
  }

  /// Normalizes a phone number by stripping all non-digit characters and
  /// trimming country-code prefixes (such as +91, 91, or leading 0) down to the 10-digit number.
  static String normalize(String? phone) {
    if (phone == null) return '';
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      digits = digits.substring(digits.length - 10);
    }
    return digits;
  }

  /// Checks if two phone numbers match after normalization.
  static bool areSame(String? phone1, String? phone2) {
    final n1 = normalize(phone1);
    final n2 = normalize(phone2);
    if (n1.isEmpty || n2.isEmpty) return false;
    return n1 == n2;
  }

  /// Formats any raw Indian mobile string (`+91...`, `91...`, or 10 digits) as
  /// `+91 XXXXXXXXXX` without ever duplicating `+91`.
  static String formatIndianDisplay(String? phone) {
    if (phone == null || phone.trim().isEmpty) return '';
    final digits = normalize(phone);
    if (isValidIndianMobile(digits) || digits.length == 10) {
      return '+91 $digits';
    }
    final trimmed = phone.trim();
    if (trimmed.startsWith('+91')) return trimmed;
    return '+91 $trimmed';
  }

  /// Ensures raw backend validation exceptions, technical JSON, or failure object strings
  /// are converted into clean, human-readable user messages.
  static String sanitizeErrorMessage(
    String? raw, {
    String defaultMessage = 'Something went wrong. Please try again.',
  }) {
    if (raw == null || raw.trim().isEmpty) return defaultMessage;
    var text = raw.trim();

    // Check if raw text is JSON or contains JSON
    if (text.startsWith('{') && text.endsWith('}')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          final rawMsg =
              decoded['message'] ??
              decoded['detail'] ??
              decoded['title'] ??
              decoded['error'];
          String? msg;
          if (rawMsg is List && rawMsg.isNotEmpty) {
            msg = rawMsg.first.toString();
          } else if (rawMsg != null) {
            msg = rawMsg.toString();
          }
          if (msg != null && msg.isNotEmpty) {
            final lowerMsg = msg.trim().toLowerCase();
            if (lowerMsg == 'internal server error' ||
                lowerMsg == 'bad request' ||
                lowerMsg == 'unauthorized' ||
                lowerMsg == 'forbidden' ||
                lowerMsg == 'not found' ||
                lowerMsg == 'conflict' ||
                lowerMsg == 'unprocessable entity' ||
                lowerMsg == 'service unavailable') {
              return defaultMessage;
            }
            return sanitizeErrorMessage(msg, defaultMessage: defaultMessage);
          }
        }
      } catch (_) {}
      return defaultMessage;
    }

    final lower = text.toLowerCase();
    if (lower.contains('time windows must not overlap') ||
        lower.contains('these time slots overlap') ||
        lower.contains('selected shifts overlap')) {
      return 'Your selected shifts overlap. Please choose different time slots.';
    }

    if (lower.contains('invalid otp') ||
        lower.contains('otp is invalid') ||
        lower.contains('incorrect otp')) {
      return 'The OTP you entered is incorrect. Please try again.';
    }

    if (lower.contains('categoryid') && lower.contains('uuid')) {
      return 'Please select at least one standard service category. Custom services will be reviewed by our team.';
    }

    // Extract structured backend validation messages cleanly (case-insensitive):
    // e.g. "Request validation failed: [{field: check, messages: [The check cannot be submitted yet]}]"
    final bracketMsgsMatch = RegExp(
      r'messages:\s*\[([^\]]+)\]',
      caseSensitive: false,
    ).firstMatch(text);
    if (bracketMsgsMatch != null) {
      final extracted = bracketMsgsMatch.group(1)?.trim();
      if (extracted != null &&
          extracted.isNotEmpty &&
          !extracted.contains('{') &&
          !extracted.toLowerCase().contains('field:')) {
        return sanitizeErrorMessage(extracted, defaultMessage: defaultMessage);
      }
    }

    // Strip any trailing/embedded raw field-error brackets like ":[{field: check..."
    if (RegExp(r'\[?\{field:', caseSensitive: false).hasMatch(text)) {
      final beforeRaw = text
          .split(RegExp(r'\s*:?\s*\[?\{field:', caseSensitive: false))
          .first
          .trim()
          .replaceFirst(RegExp(r'^Exception:\s*', caseSensitive: false), '')
          .trim();
      if (beforeRaw.isNotEmpty &&
          !beforeRaw.toLowerCase().startsWith('request validation failed') &&
          !beforeRaw.contains('Failure(') &&
          !beforeRaw.contains('{')) {
        return sanitizeErrorMessage(beforeRaw, defaultMessage: defaultMessage);
      }
      return defaultMessage;
    }

    // Check for Failure(message: ...) or Exception strings
    if (text.contains('Failure(')) {
      final withoutCode = text.replaceFirst(
        RegExp(
          r',\s*code:\s*[^,)]*(?:,\s*statusCode:\s*[^,)]*)?(?:,\s*fieldErrors:\s*\{[^}]*\})?\)\s*$',
        ),
        '',
      );
      final msgStart = withoutCode.indexOf('message:');
      if (msgStart != -1) {
        final inner = withoutCode.substring(msgStart + 8).trim();
        if (inner.isNotEmpty &&
            !inner.startsWith('{') &&
            !inner.toLowerCase().contains('field:') &&
            !inner.contains('[{')) {
          return sanitizeErrorMessage(inner, defaultMessage: defaultMessage);
        }
      }
      return defaultMessage;
    }

    if (text.contains('[{field:') ||
        text.contains('{field:') ||
        text.contains('Request validation failed:')) {
      return defaultMessage;
    }

    if (text.startsWith('Exception:')) {
      text = text.replaceFirst('Exception:', '').trim();
    }

    // Filter out common low-level technical socket/HTTP/stack-trace artifacts
    if (text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('NetworkException') ||
        text.contains('TimeoutException') ||
        text.contains('HandshakeException') ||
        text.contains('TlsException') ||
        text.contains('FormatException') ||
        text.contains('HttpException') ||
        text.contains('RangeError') ||
        text.contains('TypeError') ||
        text.contains('StateError') ||
        text.contains('#0 ') ||
        text.contains('package:') ||
        text.contains('dart:')) {
      if (text.contains('SocketException') ||
          text.contains('ClientException') ||
          text.contains('NetworkException') ||
          text.contains('TimeoutException') ||
          text.contains('HandshakeException')) {
        return 'Network connection issue. Please check your internet and try again.';
      }
      return defaultMessage;
    }

    // Strip embedded JSON objects or raw HTTP status dumps
    if (text.contains('{') && text.contains('}')) {
      return defaultMessage;
    }
    if (RegExp(
      r'\b422\s+Unprocessable\s+Entity\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Some of the information provided is invalid. Please review your details.';
    }
    text = text
        .replaceFirst(
          RegExp(r'^HTTP\s+\d{3}\s*[-:]?\s*', caseSensitive: false),
          '',
        )
        .trim();
    if (text.isEmpty ||
        RegExp(
          r'^An error occurred \(\d{3}\)$',
          caseSensitive: false,
        ).hasMatch(text)) {
      return defaultMessage;
    }

    return text;
  }
}
