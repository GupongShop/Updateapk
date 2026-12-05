import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Pengaturan aplikasi (API key AI Studio, model, status izin) — disimpan di folder privat aplikasi.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  static const defaultModel = 'gemini-flash-latest';

  String apiKey = '';
  String model = defaultModel;
  bool useShared = false; // proyek disimpan di /storage/emulated/0/CodeGlass
  bool permAsked = false;
  File? _f;

  bool get hasKey => apiKey.trim().isNotEmpty;

  Future<void> load() async {
    try {
      final d = await getApplicationSupportDirectory();
      _f = File(p.join(d.path, 'settings.json'));
      if (await _f!.exists()) {
        final m = jsonDecode(await _f!.readAsString()) as Map<String, dynamic>;
        apiKey = (m['apiKey'] ?? '').toString();
        model = (m['model'] ?? defaultModel).toString();
        useShared = m['useShared'] == true;
        permAsked = m['permAsked'] == true;
      }
    } catch (_) {}
  }

  Future<void> save() async {
    try {
      await _f?.writeAsString(jsonEncode({
        'apiKey': apiKey,
        'model': model,
        'useShared': useShared,
        'permAsked': permAsked,
      }));
    } catch (_) {}
    notifyListeners();
  }
}
