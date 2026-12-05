import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../app_state.dart';

class AiReply {
  final String reply;
  final String action; // none | create | update
  final String? projectName;
  final Map<String, String> files;
  const AiReply(this.reply, this.action, this.projectName, this.files);
}

class GeminiException implements Exception {
  final String message;
  GeminiException(this.message);
  @override
  String toString() => message;
}

/// Klien Google AI Studio (Gemini API) lewat REST, tanpa paket tambahan.
class Gemini {
  static const _base = 'https://generativelanguage.googleapis.com/v1beta/models/';

  static const _system = '''
Kamu adalah "Asisten CodeGlass", asisten pemrograman di dalam aplikasi editor kode Android.
Kamu membantu pengguna MEMBUAT dan MENGUBAH proyek: Website (HTML/CSS/JS), JavaScript / Node.js (hanya mesin JS browser: console, process, require util/events; tanpa fs/http) dan Python (Pyodide; tanpa input()).

Balas HANYA dengan JSON sesuai skema. Aturan:
- "reply": jawaban singkat dan ramah dalam bahasa pengguna (default Bahasa Indonesia). Jelaskan apa yang kamu buat/ubah dalam 1-4 kalimat. JANGAN menaruh kode di "reply".
- "action": "none" bila hanya mengobrol/menjelaskan; "create" untuk proyek BARU; "update" untuk mengubah proyek yang sedang terbuka.
- "project_name": nama proyek pendek (tanpa spasi aneh) untuk "create"; kosongkan bila bukan create.
- "files": daftar {path, content}. Isi "content" harus file LENGKAP yang siap jalan (bukan potongan/diff). Path relatif, tanpa awalan "/", tanpa "..". Untuk "none", kirim daftar kosong.
- Website: sertakan index.html, css/style.css, js/app.js (pisahkan file). Tampilan modern, responsif, rapi, bagus; tanpa CDN/dependensi luar agar jalan offline, kecuali diminta.
- Node.js: sertakan index.js dan package.json. Python: main.py. JavaScript: main.js.
- Untuk "update": kirim hanya file yang berubah/baru, dengan isi lengkap.
- Pastikan tidak ada error syntax. Jangan menulis komentar berlebihan.
''';

  static Map<String, dynamic> get _schema => {
        'type': 'OBJECT',
        'properties': {
          'reply': {'type': 'STRING'},
          'action': {
            'type': 'STRING',
            'format': 'enum',
            'enum': ['none', 'create', 'update'],
          },
          'project_name': {'type': 'STRING'},
          'files': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'path': {'type': 'STRING'},
                'content': {'type': 'STRING'},
              },
              'required': ['path', 'content'],
            },
          },
        },
        'propertyOrdering': ['reply', 'action', 'project_name', 'files'],
        'required': ['reply', 'action', 'files'],
      };

  static String _projectContext(Directory dir) {
    final b = StringBuffer('\n\nPROYEK YANG SEDANG TERBUKA: "${p.basename(dir.path)}".\n');
    final files = <File>[];
    try {
      for (final e in dir.listSync(recursive: true)) {
        if (e is! File) continue;
        final rel = p.relative(e.path, from: dir.path).replaceAll('\\', '/');
        if (rel.startsWith('.git/') || rel.contains('node_modules/')) continue;
        files.add(e);
      }
    } catch (_) {}
    b.writeln('Daftar file:');
    for (final f in files) {
      b.writeln('- ${p.relative(f.path, from: dir.path).replaceAll('\\', '/')}');
    }
    var budget = 60000;
    b.writeln('\nIsi file teks:');
    for (final f in files) {
      if (budget <= 0) break;
      try {
        if (f.lengthSync() > 40000) continue;
        final t = f.readAsStringSync();
        budget -= t.length;
        b.writeln('\n=== ${p.relative(f.path, from: dir.path).replaceAll('\\', '/')} ===\n$t');
      } catch (_) {}
    }
    b.writeln('\nBila pengguna meminta perubahan, pakai action "update" dan path yang sama.');
    return b.toString();
  }

  static List<Map<String, dynamic>> _contents(List<ChatMsg> history) {
    final out = <Map<String, dynamic>>[];
    final recent = history.length > 14 ? history.sublist(history.length - 14) : history;
    for (final m in recent) {
      if (m.error) continue;
      final role = m.user ? 'user' : 'model';
      var text = m.text;
      if (!m.user && m.files.isNotEmpty) {
        text += '\n[Kamu ${m.updated ? 'mengubah' : 'membuat'} ${m.files.length} file: ${m.files.join(', ')}]';
      }
      if (out.isNotEmpty && out.last['role'] == role) {
        final part = (out.last['parts'] as List).first as Map;
        part['text'] = '${part['text']}\n\n$text';
      } else {
        out.add(<String, dynamic>{
          'role': role,
          'parts': [
            <String, dynamic>{'text': text}
          ],
        });
      }
    }
    while (out.isNotEmpty && out.first['role'] != 'user') {
      out.removeAt(0);
    }
    return out;
  }

  static Future<AiReply> chat({
    required String apiKey,
    required String model,
    required List<ChatMsg> history,
    Directory? project,
  }) async {
    final contents = _contents(history);
    if (contents.isEmpty) throw GeminiException('Pesan kosong.');
    var m = model.trim();
    if (m.startsWith('models/')) m = m.substring(7);
    if (m.isEmpty) m = 'gemini-flash-latest';

    final body = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': _system + (project != null ? _projectContext(project) : '')}
        ],
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.7,
        'maxOutputTokens': 32768,
        'responseMimeType': 'application/json',
        'responseSchema': _schema,
      },
    };

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    String text;
    int status;
    try {
      final req = await client.postUrl(Uri.parse('$_base$m:generateContent'));
      req.headers.set('content-type', 'application/json; charset=utf-8');
      req.headers.set('x-goog-api-key', apiKey.trim());
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(seconds: 180));
      status = res.statusCode;
      text = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 180));
    } on SocketException {
      throw GeminiException('Tidak ada koneksi internet. Periksa jaringan lalu coba lagi.');
    } on TimeoutException {
      throw GeminiException('Waktu habis menunggu AI. Coba lagi atau minta proyek yang lebih sederhana.');
    } on HandshakeException {
      throw GeminiException('Koneksi aman ke server Google gagal.');
    } finally {
      client.close(force: true);
    }

    Map<String, dynamic> j;
    try {
      j = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw GeminiException('Respons server tidak dikenali (kode $status).');
    }
    if (status != 200) throw GeminiException(_httpError(status, j));

    final cands = j['candidates'];
    if (cands is! List || cands.isEmpty) {
      final block = j['promptFeedback']?['blockReason'];
      throw GeminiException(block != null ? 'Permintaan diblokir AI ($block). Ubah kalimatmu.' : 'AI tidak memberi jawaban.');
    }
    final cand = cands.first as Map;
    final parts = cand['content']?['parts'];
    final sb = StringBuffer();
    if (parts is List) {
      for (final part in parts) {
        if (part is Map && part['thought'] != true && part['text'] is String) sb.write(part['text']);
      }
    }
    final raw = sb.toString();
    final finish = (cand['finishReason'] ?? '').toString();
    final o = _tryJson(raw);
    if (o == null) {
      if (finish == 'MAX_TOKENS') {
        throw GeminiException('Jawaban AI terpotong karena terlalu panjang. Minta proyek yang lebih sederhana atau bagi per bagian.');
      }
      if (raw.trim().isEmpty) throw GeminiException('AI mengembalikan jawaban kosong. Coba kirim ulang.');
      return AiReply(raw.trim(), 'none', null, {});
    }

    final files = <String, String>{};
    final fl = o['files'];
    if (fl is List) {
      for (final f in fl) {
        if (f is Map && f['path'] is String && f['content'] is String) {
          files[f['path'] as String] = f['content'] as String;
        }
      }
    }
    var action = (o['action'] ?? 'none').toString();
    if (files.isEmpty) action = 'none';
    final pn = (o['project_name'] ?? '').toString().trim();
    return AiReply((o['reply'] ?? '').toString().trim(), action, pn.isEmpty ? null : pn, files);
  }

  static Map<String, dynamic>? _tryJson(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    try {
      final v = jsonDecode(t);
      if (v is Map<String, dynamic>) return v;
    } catch (_) {}
    final a = t.indexOf('{');
    final b = t.lastIndexOf('}');
    if (a >= 0 && b > a) {
      try {
        final v = jsonDecode(t.substring(a, b + 1));
        if (v is Map<String, dynamic>) return v;
      } catch (_) {}
    }
    return null;
  }

  static String _httpError(int code, Map<String, dynamic> j) {
    final msg = (j['error']?['message'] ?? '').toString();
    switch (code) {
      case 400:
        if (msg.toLowerCase().contains('api key')) return 'API key tidak valid. Periksa lagi di Pengaturan Asisten AI.';
        return 'Permintaan ditolak (400): $msg';
      case 401:
      case 403:
        return 'API key ditolak / tidak punya akses ke model ini. Buat key baru di aistudio.google.com/apikey.';
      case 404:
        return 'Model tidak ditemukan. Ganti nama model di Pengaturan Asisten AI.';
      case 429:
        return 'Kuota AI Studio habis / terlalu sering. Tunggu sebentar lalu coba lagi.';
      case 500:
      case 503:
      case 504:
        return 'Server AI sedang sibuk. Coba lagi sebentar lagi.';
      default:
        return 'Gagal ($code): $msg';
    }
  }
}
