// ignore_for_file: deprecated_member_use_from_packages, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'package:flutter/foundation.dart' show debugPrint;

Future<String?> fetchWebEnvText() async {
  try {
    final origin = html.window.location.origin;
    final uri = '$origin/env?t=${DateTime.now().millisecondsSinceEpoch}';
    final req = await html.HttpRequest.request(uri, method: 'GET');

    if (req.status != 200) {
      debugPrint('ENV FETCH: status ${req.status}');
      return null;
    }

    final text = req.responseText ?? '';

    // Guard: kalau server kembalikan HTML (Firebase rewrite) → tolak
    if (text.trimLeft().startsWith('<')) {
      debugPrint('ENV FETCH: respons HTML, tolak');
      return null;
    }

    return text;
  } catch (e) {
    debugPrint('ENV FETCH ERROR: $e');
    return null;
  }
}
