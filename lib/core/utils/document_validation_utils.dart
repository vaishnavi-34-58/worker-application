import 'dart:io';
import 'dart:typed_data';

class DocumentValidationResult {
  final bool isValid;
  final String? errorMessage;
  final String? contentType;

  const DocumentValidationResult.success({this.contentType})
    : isValid = true,
      errorMessage = null;

  const DocumentValidationResult.failure(this.errorMessage)
    : isValid = false,
      contentType = null;
}

class DocumentValidationUtils {
  DocumentValidationUtils._();

  static const int maxFileSize10Mb = 10 * 1024 * 1024; // 10,485,760 bytes
  static const int maxFileSize5Mb = 5 * 1024 * 1024; // 5,242,880 bytes

  static const String photoSizeExceededMessage =
      'Image size exceeds the 10MB limit. Please select a smaller image.';

  static const String invalidPdfFormatMessage =
      'Only PDF files are accepted for Aadhaar verification. Please select a PDF document.';
  static const String invalidPdfContentMessage =
      'Please select a valid PDF document.';
  static const String unsupportedFileFormatMessage =
      'Unsupported file format. Please select a PDF, JPG, or PNG file.';
  static const String invalidFileContentMessage =
      'Selected file is invalid or corrupted. Please choose a valid PDF, JPG, or PNG file.';
  static const String fileReadErrorMessage =
      'Unable to read this document. Please select another file.';
  static const String unchangedRejectedDocumentMessage =
      'This file matches the previously rejected submission. Please select or capture a new, clear replacement document.';

  /// Extracts a clean filename across platform separators.
  static String safeFileName(String path, {String fallback = 'document'}) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return fallback;
    final parts = trimmed
        .split(RegExp(r'[/\\]'))
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.isNotEmpty ? parts.last : fallback;
  }

  /// Returns true if the file name or extension represents a PDF file.
  static bool isPdf(String? fileNameOrPath) {
    if (fileNameOrPath == null || fileNameOrPath.trim().isEmpty) return false;
    final lower = fileNameOrPath.trim().toLowerCase();
    return lower.endsWith('.pdf');
  }

  /// Returns true if file size in bytes is valid (> 0 and <= maxBytes).
  static bool isFileSizeValid(
    int? sizeBytes, {
    int maxBytes = maxFileSize10Mb,
  }) {
    if (sizeBytes == null || sizeBytes <= 0) return false;
    return sizeBytes <= maxBytes;
  }

  /// Checks whether raw file bytes contain the standard PDF header signature (%PDF).
  /// ISO 32000-1 allows preceding characters up to the first 1024 bytes.
  static bool hasPdfSignature(List<int>? bytes) {
    if (bytes == null || bytes.isEmpty) return false;
    final limit = bytes.length < 1024 ? bytes.length : 1024;
    for (int i = 0; i <= limit - 4; i++) {
      if (bytes[i] == 0x25 && // %
          bytes[i + 1] == 0x50 && // P
          bytes[i + 2] == 0x44 && // D
          bytes[i + 3] == 0x46) {
        // F
        return true;
      }
    }
    return false;
  }

  static bool hasJpegSignature(List<int>? bytes) {
    if (bytes == null || bytes.length < 3) return false;
    return bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
  }

  static bool hasPngSignature(List<int>? bytes) {
    if (bytes == null || bytes.length < 4) return false;
    return bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
  }

  /// Validates extension, magic bytes/MIME type, and size for backend document upload.
  static DocumentValidationResult validateDocumentFile({
    required String? fileName,
    required List<int>? bytes,
    bool pdfOnly = false,
    String? pdfOnlyErrorMessage,
    int maxBytes = maxFileSize10Mb,
  }) {
    if (fileName == null || fileName.trim().isEmpty) {
      return DocumentValidationResult.failure(
        pdfOnly
            ? (pdfOnlyErrorMessage ?? invalidPdfFormatMessage)
            : unsupportedFileFormatMessage,
      );
    }

    final lower = fileName.trim().toLowerCase();
    final isPdfExt = lower.endsWith('.pdf');
    final isJpgExt = lower.endsWith('.jpg') || lower.endsWith('.jpeg');
    final isPngExt = lower.endsWith('.png');

    if (pdfOnly && !isPdfExt) {
      return DocumentValidationResult.failure(
        pdfOnlyErrorMessage ?? invalidPdfFormatMessage,
      );
    }
    if (!isPdfExt && !isJpgExt && !isPngExt) {
      return const DocumentValidationResult.failure(
        unsupportedFileFormatMessage,
      );
    }

    if (bytes == null || bytes.isEmpty) {
      return DocumentValidationResult.failure(
        pdfOnly ? invalidPdfContentMessage : invalidFileContentMessage,
      );
    }

    if (bytes.length > maxBytes) {
      return DocumentValidationResult.failure(
        'File size exceeds ${maxBytes ~/ (1024 * 1024)}MB limit. Please choose a smaller document.',
      );
    }

    String? detectedMime;
    if (hasPdfSignature(bytes)) {
      detectedMime = 'application/pdf';
    } else if (hasPngSignature(bytes)) {
      detectedMime = 'image/png';
    } else if (hasJpegSignature(bytes)) {
      detectedMime = 'image/jpeg';
    }

    if (detectedMime == null) {
      return DocumentValidationResult.failure(
        pdfOnly ? invalidPdfContentMessage : invalidFileContentMessage,
      );
    }

    if (pdfOnly && detectedMime != 'application/pdf') {
      return const DocumentValidationResult.failure(invalidPdfContentMessage);
    }

    // Reject spoofed extension vs content mismatch (e.g. JPEG saved as .pdf or PDF saved as .jpg)
    if ((isPdfExt && detectedMime != 'application/pdf') ||
        (isJpgExt && detectedMime != 'image/jpeg') ||
        (isPngExt && detectedMime != 'image/png')) {
      return const DocumentValidationResult.failure(invalidFileContentMessage);
    }

    return DocumentValidationResult.success(contentType: detectedMime);
  }

  /// Validates that an Aadhaar document is a valid, readable, non-empty PDF file.
  static DocumentValidationResult validateAadhaarPdf({
    required String? fileName,
    required List<int>? bytes,
    int? maxBytes = maxFileSize5Mb,
  }) {
    if (fileName == null || fileName.trim().isEmpty || !isPdf(fileName)) {
      return const DocumentValidationResult.failure(invalidPdfFormatMessage);
    }
    if (bytes == null || bytes.isEmpty) {
      return const DocumentValidationResult.failure(invalidPdfContentMessage);
    }
    if (!hasPdfSignature(bytes)) {
      return const DocumentValidationResult.failure(invalidPdfContentMessage);
    }
    if (maxBytes != null && bytes.length > maxBytes) {
      return DocumentValidationResult.failure(
        'File size exceeds ${maxBytes ~/ (1024 * 1024)}MB limit. Please select a smaller document.',
      );
    }
    return const DocumentValidationResult.success();
  }

  /// Formats file size in bytes to MB with 1 decimal place (e.g. "4.8 MB", "12.5 MB").
  static String formatBytesToMb(int bytes) {
    if (bytes <= 0) return '0.0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  /// Human-friendly file size formatter showing B / KB for small files (< 1 MB)
  /// and MB with 1 decimal place for files >= 1 MB.
  static String formatFileSize(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).round()} KB';
    }
    return formatBytesToMb(bytes);
  }

  /// Computes a deterministic SHA-256 hex digest of raw document bytes.
  static String computeContentDigest(List<int> bytes) {
    const k = <int>[
      0x428a2f98,
      0x71374491,
      0xb5c0fbcf,
      0xe9b5dba5,
      0x3956c25b,
      0x59f111f1,
      0x923f82a4,
      0xab1c5ed5,
      0xd807aa98,
      0x12835b01,
      0x243185be,
      0x550c7dc3,
      0x72be5d74,
      0x80deb1fe,
      0x9bdc06a7,
      0xc19bf174,
      0xe49b69c1,
      0xefbe4786,
      0x0fc19dc6,
      0x240ca1cc,
      0x2de92c6f,
      0x4a7484aa,
      0x5cb0a9dc,
      0x76f988da,
      0x983e5152,
      0xa831c66d,
      0xb00327c8,
      0xbf597fc7,
      0xc6e00bf3,
      0xd5a79147,
      0x06ca6351,
      0x14292967,
      0x27b70a85,
      0x2e1b2138,
      0x4d2c6dfc,
      0x53380d13,
      0x650a7354,
      0x766a0abb,
      0x81c2c92e,
      0x92722c85,
      0xa2bfe8a1,
      0xa81a664b,
      0xc24b8b70,
      0xc76c51a3,
      0xd192e819,
      0xd6990624,
      0xf40e3585,
      0x106aa070,
      0x19a4c116,
      0x1e376c08,
      0x2748774c,
      0x34b0bcb5,
      0x391c0cb3,
      0x4ed8aa4a,
      0x5b9cca4f,
      0x682e6ff3,
      0x748f82ee,
      0x78a5636f,
      0x84c87814,
      0x8cc70208,
      0x90befffa,
      0xa4506ceb,
      0xbef9a3f7,
      0xc67178f2,
    ];
    final h = <int>[
      0x6a09e667,
      0xbb67ae85,
      0x3c6ef372,
      0xa54ff53a,
      0x510e527f,
      0x9b05688c,
      0x1f83d9ab,
      0x5be0cd19,
    ];
    const mask32 = 0xFFFFFFFF;
    int rotr(int x, int n) => ((x & mask32) >> n) | ((x << (32 - n)) & mask32);

    final bitLen = bytes.length * 8;
    final padLen = ((bytes.length + 9 + 63) ~/ 64) * 64;
    final padded = Uint8List(padLen);
    padded.setRange(0, bytes.length, bytes);
    padded[bytes.length] = 0x80;
    for (var i = 0; i < 8; i++) {
      padded[padLen - 1 - i] = (bitLen >> (8 * i)) & 0xFF;
    }

    final w = Uint32List(64);
    for (var offset = 0; offset < padded.length; offset += 64) {
      for (var i = 0; i < 16; i++) {
        final j = offset + i * 4;
        w[i] =
            (padded[j] << 24) |
            (padded[j + 1] << 16) |
            (padded[j + 2] << 8) |
            padded[j + 3];
      }
      for (var i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & mask32;
      }

      var a = h[0], b = h[1], c = h[2], d = h[3];
      var e = h[4], f = h[5], g = h[6], hh = h[7];

      for (var i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e & mask32) & g);
        final temp1 = (hh + s1 + ch + k[i] + w[i]) & mask32;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & mask32;

        hh = g;
        g = f;
        f = e;
        e = (d + temp1) & mask32;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & mask32;
      }

      h[0] = (h[0] + a) & mask32;
      h[1] = (h[1] + b) & mask32;
      h[2] = (h[2] + c) & mask32;
      h[3] = (h[3] + d) & mask32;
      h[4] = (h[4] + e) & mask32;
      h[5] = (h[5] + f) & mask32;
      h[6] = (h[6] + g) & mask32;
      h[7] = (h[7] + hh) & mask32;
    }

    return h.map((v) => v.toRadixString(16).padLeft(8, '0')).join();
  }

  /// Detects when a user re-selects the exact previously rejected document so
  /// unchanged files cannot be silently resubmitted without replacement.
  static bool isUnchangedRejectedDocument({
    required String? selectedFileName,
    required List<int> selectedBytes,
    String? rejectedFileName,
    int? rejectedSizeBytes,
    String? rejectedContentDigest,
    String? rejectedLocalFilePath,
  }) {
    if (selectedBytes.isEmpty) return false;
    final selectedDigest = computeContentDigest(selectedBytes);

    if (rejectedContentDigest != null &&
        rejectedContentDigest.trim().isNotEmpty &&
        selectedDigest == rejectedContentDigest.trim()) {
      return true;
    }

    if (rejectedLocalFilePath != null &&
        rejectedLocalFilePath.trim().isNotEmpty) {
      try {
        final prevFile = File(rejectedLocalFilePath.trim());
        if (prevFile.existsSync() &&
            prevFile.lengthSync() == selectedBytes.length) {
          final prevDigest = computeContentDigest(prevFile.readAsBytesSync());
          if (prevDigest == selectedDigest) return true;
        }
      } catch (_) {}
    }

    final normSelected = selectedFileName != null
        ? safeFileName(selectedFileName, fallback: '').toLowerCase()
        : '';
    final normRejected = rejectedFileName != null
        ? safeFileName(rejectedFileName, fallback: '').toLowerCase()
        : '';
    if (normSelected.isNotEmpty &&
        normRejected.isNotEmpty &&
        normSelected == normRejected &&
        rejectedSizeBytes != null &&
        rejectedSizeBytes > 0 &&
        selectedBytes.length == rejectedSizeBytes) {
      return true;
    }

    return false;
  }
}
