import 'dart:convert';
import 'package:flutter/services.dart';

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

  /// Validates and normalizes an Indian mobile input string (10 digits, `+91...`, or `91...`).
  ///
  /// Rejects invalid country-code prefixes, leading-zero numbers, short numbers,
  /// and numbers longer than the accepted format without silently truncating into
  /// a different subscriber's number.
  static IndianMobileValidationResult parseAndValidateIndianMobile(
    String? input, {
    String emptyMessage = 'Please enter your mobile number',
    String invalidMessage = 'Please enter a valid Indian mobile number.',
  }) {
    final trimmed = (input ?? '').trim();
    if (trimmed.isEmpty) {
      return IndianMobileValidationResult(errorMessage: emptyMessage);
    }

    final hasPlus = trimmed.startsWith('+');
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return IndianMobileValidationResult(errorMessage: invalidMessage);
    }

    if (hasPlus) {
      if (!digits.startsWith('91')) {
        return const IndianMobileValidationResult(
          errorMessage:
              'Invalid country code. Please enter a 10-digit Indian mobile number (+91).',
        );
      }
      final national = digits.substring(2);
      if (national.startsWith('0')) {
        return const IndianMobileValidationResult(
          errorMessage:
              'Please enter a 10-digit Indian mobile number without a leading 0, starting with 6, 7, 8, or 9.',
        );
      }
      if (national.length < 10) {
        return IndianMobileValidationResult(errorMessage: invalidMessage);
      }
      if (national.length > 10) {
        return const IndianMobileValidationResult(
          errorMessage:
              'Mobile number is too long. Please enter a valid 10-digit Indian mobile number.',
        );
      }
      if (!RegExp(r'^[6-9]\d{9}$').hasMatch(national)) {
        return IndianMobileValidationResult(errorMessage: invalidMessage);
      }
      return IndianMobileValidationResult(normalizedNumber: national);
    }

    if (digits.startsWith('0')) {
      return const IndianMobileValidationResult(
        errorMessage:
            'Please enter a 10-digit Indian mobile number without a leading 0, starting with 6, 7, 8, or 9.',
      );
    }

    if (digits.length == 12 && digits.startsWith('91')) {
      final national = digits.substring(2);
      if (!RegExp(r'^[6-9]\d{9}$').hasMatch(national)) {
        return IndianMobileValidationResult(errorMessage: invalidMessage);
      }
      return IndianMobileValidationResult(normalizedNumber: national);
    }

    if (digits.length < 10) {
      return IndianMobileValidationResult(errorMessage: invalidMessage);
    }

    if (digits.length > 10) {
      return const IndianMobileValidationResult(
        errorMessage:
            'Mobile number is too long. Please enter a valid 10-digit Indian mobile number.',
      );
    }

    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
      return IndianMobileValidationResult(errorMessage: invalidMessage);
    }

    return IndianMobileValidationResult(normalizedNumber: digits);
  }
}

/// Result of validating and normalizing an Indian mobile number.
class IndianMobileValidationResult {
  const IndianMobileValidationResult({
    this.normalizedNumber,
    this.errorMessage,
  });

  final String? normalizedNumber;
  final String? errorMessage;

  bool get isValid => normalizedNumber != null && errorMessage == null;
}

/// Formats Indian mobile input while preserving `+91` / `91` country-code prefixes
/// until normalized to 10 digits, without silently truncating a prefixed number
/// into a different 10-digit number.
class IndianMobileInputFormatter extends TextInputFormatter {
  const IndianMobileInputFormatter({this.maxRawDigits = 15});

  final int maxRawDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final trimmedLeft = newValue.text.trimLeft();
    final hasLeadingPlus = trimmedLeft.startsWith('+');
    var digits = trimmedLeft.replaceAll(RegExp(r'\D'), '');

    if (digits.length > maxRawDigits) {
      digits = digits.substring(0, maxRawDigits);
    }

    String formatted;
    if (hasLeadingPlus) {
      if (digits.startsWith('91') &&
          digits.length == 12 &&
          RegExp(r'^[6-9]\d{9}$').hasMatch(digits.substring(2))) {
        formatted = digits.substring(2);
      } else {
        formatted = '+$digits';
      }
    } else if (digits.length == 12 &&
        digits.startsWith('91') &&
        RegExp(r'^[6-9]\d{9}$').hasMatch(digits.substring(2))) {
      formatted = digits.substring(2);
    } else {
      formatted = digits;
    }

    // Preserve cursor position cleanly when editing or normalizing.
    int cursorOffset;
    if (formatted != newValue.text) {
      if (newValue.selection.baseOffset >= newValue.text.length) {
        cursorOffset = formatted.length;
      } else {
        final rawBeforeCursor = newValue.text.substring(
          0,
          newValue.selection.baseOffset.clamp(0, newValue.text.length),
        );
        final keptBefore = rawBeforeCursor
            .replaceAll(RegExp(r'[^\d+]'), '')
            .length;
        cursorOffset = keptBefore.clamp(0, formatted.length);
      }
    } else {
      cursorOffset = newValue.selection.baseOffset.clamp(0, formatted.length);
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
  }
}
