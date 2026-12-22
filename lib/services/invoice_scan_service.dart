import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/invoice_scan.dart';

class InvoiceScanException implements Exception {
  InvoiceScanException(this.message);

  final String message;

  @override
  String toString() => message;
}

class InvoiceScanService {
  InvoiceScanService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<InvoiceScanResult> scan({
    required List<int> bytes,
    required String mimeType,
  }) async {
    if (_client.auth.currentSession == null) {
      throw InvoiceScanException('Sign in before scanning an invoice.');
    }
    if (bytes.isEmpty) {
      throw InvoiceScanException('The invoice image is empty.');
    }

    try {
      final response = await _client.functions.invoke(
        'scan-invoice',
        body: {
          'imageBase64': base64Encode(bytes),
          'mimeType': mimeType,
        },
      );

      final data = response.data;
      if (data is Map && data['error'] is String) {
        throw InvoiceScanException(data['error'] as String);
      }
      if (data is! Map) {
        throw InvoiceScanException(
          'The invoice scan returned an unexpected response.',
        );
      }
      return InvoiceScanResult.fromJson(Map<String, dynamic>.from(data));
    } on InvoiceScanException {
      rethrow;
    } on FunctionException catch (error) {
      throw InvoiceScanException(_functionMessage(error));
    } catch (_) {
      throw InvoiceScanException(
        'Unable to scan the invoice. Check your connection and try again.',
      );
    }
  }

  String _functionMessage(FunctionException error) {
    final details = error.details;
    if (details is Map && details['error'] is String) {
      return details['error'] as String;
    }
    if (details is String && details.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(details);
        if (decoded is Map && decoded['error'] is String) {
          return decoded['error'] as String;
        }
      } catch (_) {}
    }
    if (error.status == 401) {
      return 'Sign in before scanning an invoice.';
    }
    if (error.status == 503 || error.status == 546 || error.status == 502) {
      return 'The invoice scanner is temporarily unavailable. Wait a moment and tap Retry.';
    }
    return 'The invoice could not be read. Try another image or enter it manually.';
  }
}

String mimeTypeForImage(String? mimeType, String fileName) {
  final mime = mimeType?.trim().toLowerCase();
  if (mime != null && mime.startsWith('image/')) {
    return mime == 'image/jpg' ? 'image/jpeg' : mime;
  }
  final name = fileName.toLowerCase();
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.webp')) return 'image/webp';
  if (name.endsWith('.heic')) return 'image/heic';
  if (name.endsWith('.heif')) return 'image/heif';
  return 'image/jpeg';
}
