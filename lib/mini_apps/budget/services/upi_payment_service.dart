import 'package:flutter/services.dart';

class UpiPaymentService {
  static const MethodChannel _channel = MethodChannel('app.superapp/upi');

  /// Generates a compliant NPCI UPI URI string.
  static String buildUpiUri({
    required String upiId,
    required String payeeName,
    required double amount,
    String? note,
  }) {
    final cleanUpi = upiId.trim();
    final cleanName = payeeName.trim().isEmpty ? cleanUpi.split('@').first : payeeName.trim();
    final formattedAmount = amount.toStringAsFixed(2);

    final queryParameters = <String, String>{
      'pa': cleanUpi,
      'pn': cleanName,
      'am': formattedAmount,
      'cu': 'INR',
    };

    if (note != null && note.trim().isNotEmpty) {
      queryParameters['tn'] = note.trim();
    }

    return Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: queryParameters,
    ).toString();
  }

  /// Directly launches CRED pay intent natively.
  static Future<bool> launchCredPay(String uri) async {
    try {
      final bool? success = await _channel.invokeMethod('launchCredPay', {
        'uri': uri,
      });
      return success ?? false;
    } on PlatformException catch (e) {
      throw e.message ?? 'Failed to open CRED app';
    }
  }
}
