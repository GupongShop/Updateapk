import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../app_state.dart';
import '../services/gemini.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/liquid_tab_bar.dart';

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key});

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final TextEditingController _in = TextEditingController();
  final ScrollController _sc = ScrollController();
  final AppState app = AppState.instance;
  final AppSettings s = AppSettings.instance;

  static const _suggestions = [
    'Buatkan website portofolio modern',
    'Bikin kalkulator website yang keren',
    'Game tebak angka pakai JavaScript',
    'Script Python to-do list sederhana',
  ];

  @override
  void dispose() {
    _in.dispose();
    _sc.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_sc.hasClients) {
        _sc.animateTo(_sc.position.maxScrollExtent, duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _in.text).trim();
    if (text.isEmpty || app.aiBusy) return;
    if (!s.hasKey) {
      toast(context, 'Masukkan API key AI Studio dulu');
      _settings();
      return;
    }
    _in.clear();
    app.flushProject?.call();
    app.chat.add(ChatMsg.user(text));
    app.aiBusy = true;
    app.changed();
    _scrollDown();

    final proj = app.openProject;
    try {
      final r = await Gemini.chat(apiKey: s.apiKey, model: s.model, history: List.of(app.chat), project: proj);
      String? path;
      var written = <String>[];
      var updated = false;
      if (r.files.isNotEmpty && r.action != 'none') {
        if (r.action == 'update' && proj != null) {
          written = await ProjectStore.writeFiles(proj, r.files);
          path = proj.path;
          updated = true;
        } else {
          final res = await ProjectStore.createWithFiles(r.projectName ?? 'proyek-ai', r.files);
          path = res.$1.path;
          written = res.$2;
        }
        app.touchFs();
      }
      final reply = r.reply.isEmpty ? (path != null ? 'Selesai!' : '…') : r.reply;
      app.chat.add(ChatMsg.ai(reply, files: written, projectPath: written.isEmpty ? null : path, updated: updated));
    } on GeminiException catch (e) {
      app.chat.add(ChatMsg.error(e.message));
    } catch (e) {
      app.chat.add(ChatMsg.error('Terjadi kesalahan: $e'));
    }
    app.aiBusy = false;
    app.changed();
    _scrollDown();
  }

  void _settings() {
    showGlassSheet<void>(context, builder: (_) => const _AiSettingsBody());
  }

  @override
  Widget build(BuildContext context) {
    final nav = NavInset.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app, s]),
      builder: (context, _) {
        final proj = app.openProject;
        final chat = app.chat;
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
                  child: Row(
                    children: [
                      _avatar(46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Asisten AI', style: AppFonts.ui(size: 22, weight: FontWeight.w800)),
                            Text(
                              proj != null ? 'Terhubung ke proyek: ${p.basename(proj.path)}' : 'Model: ${s.model}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.ui(size: 11.5, color: proj != null ? AppColors.ok : AppColors.dim),
                            ),
                          ],
                        ),
                      ),
                      if (chat.isNotEmpty)
                        IconButton(
                          tooltip: 'Hapus percakapan',
                          icon: const Icon(Icons.delete_sweep_rounded),
                          onPressed: app.aiBusy
                              ? null
                              : () {
                                  app.chat.clear();
                                  app.changed();
                                },
                        ),
                      IconButton(tooltip: 'Pengaturan AI', icon: const Icon(Icons.tune_rounded), onPressed: _settings),
                    ],
                  ),
                ),
                Expanded(
                  child: chat.isEmpty && !app.aiBusy
                      ? _empty()
                      : ListView.builder(
                          controller: _sc,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          itemCount: chat.length + (app.aiBusy ? 1 : 0),
                          itemBuilder: (_, i) => i < chat.length ? _bubble(chat[i]) : _typing(),
                        ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(14, 6, 14, nav + 8),
                  child: _inputBar(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _avatar(double size) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.accent, AppColors.accent2]),
        ),
        child: Icon(Icons.smart_toy_rounded, size: size * 0.54),
      );

  Widget _empty() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      children: [
        if (!s.hasKey)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: GlassCard(
              tone: GlassTone.accent,
              radius: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hubungkan Google AI Studio', style: AppFonts.ui(size: 16, weight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Buat API key gratis di aistudio.google.com/apikey lalu tempel di pengaturan.',
                      style: AppFonts.ui(size: 13, height: 1.45)),
                  const SizedBox(height: 12),
                  GlassButton(label: 'Masukkan API key', icon: Icons.key_rounded, filled: false, onPressed: _settings),
                ],
              ),
            ),
          ),
        Center(child: _avatar(76)),
        const SizedBox(height: 16),
        Text('Mau bikin apa hari ini?',
            textAlign: TextAlign.center, style: AppFonts.ui(size: 22, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Jelaskan proyekmu, AI akan membuat semua file-nya.',
            textAlign: TextAlign.center, style: AppFonts.ui(size: 13.5, color: AppColors.dim)),
        const SizedBox(height: 20),
        for (final t in _suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              onTap: () => _send(t),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.cyan),
                  const SizedBox(width: 12),
                  Expanded(child: Text(t, style: AppFonts.ui(size: 14, weight: FontWeight.w700))),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _typing() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          tone: GlassTone.navy,
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Text('Asisten sedang menulis kode…', style: AppFonts.ui(size: 13.5, color: Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubble(ChatMsg m) {
    final tone = m.user ? GlassTone.accent : (m.error ? GlassTone.charcoal : GlassTone.navy);
    final w = MediaQuery.of(context).size.width;
    return Align(
      alignment: m.user ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: w * 0.84),
          child: GlassCard(
            tone: tone,
            radius: 22,
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (m.error)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.danger),
                      const SizedBox(width: 6),
                      Text('Gagal', style: AppFonts.ui(size: 12, weight: FontWeight.w800, color: AppColors.danger)),
                    ]),
                  ),
                SelectableText(m.text, style: AppFonts.ui(size: 14.5, height: 1.45, weight: FontWeight.w500)),
                if (m.projectPath != null) _projectCard(m),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _projectCard(ChatMsg m) {
    final name = p.basename(m.projectPath!);
    final shown = m.files.take(7).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withAlpha(70),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withAlpha(30)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.folder_rounded, size: 18, color: AppColors.warn),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('$name · ${m.updated ? 'diubah' : 'dibuat'} ${m.files.length} file',
                        overflow: TextOverflow.ellipsis, style: AppFonts.ui(size: 13, weight: FontWeight.w800)),
                  ),
                ]),
                const SizedBox(height: 8),
                for (final f in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text('• $f', style: AppFonts.code(size: 11.5, height: 1.4, color: Colors.white70)),
                  ),
                if (m.files.length > shown.length)
                  Text('+${m.files.length - shown.length} file lain', style: AppFonts.ui(size: 11.5, color: AppColors.dim)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GlassButton(
            label: 'Buka proyek',
            icon: Icons.folder_open_rounded,
            height: 44,
            onPressed: () => app.open(Directory(m.projectPath!)),
          ),
        ],
      ),
    );
  }

  Widget _inputBar() {
    return GlassCard(
      tone: GlassTone.charcoal,
      radius: 28,
      blur: 22,
      padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _in,
              minLines: 1,
              maxLines: 5,
              enabled: !app.aiBusy,
              textInputAction: TextInputAction.newline,
              cursorColor: Colors.cyanAccent,
              style: AppFonts.ui(size: 15, weight: FontWeight.w600),
              decoration: InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                hintText: app.openProject != null ? 'Minta ubah proyek ini…' : 'Deskripsikan proyek yang kamu mau…',
                hintStyle: AppFonts.ui(size: 15, weight: FontWeight.w600, color: Colors.white38),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: GestureDetector(
              onTap: app.aiBusy ? null : _send,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [AppColors.accent, AppColors.accent2]),
                  boxShadow: [BoxShadow(color: AppColors.accent.withAlpha(app.aiBusy ? 0 : 90), blurRadius: 14)],
                ),
                child: app.aiBusy
                    ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                    : const Icon(Icons.arrow_upward_rounded),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiSettingsBody extends StatefulWidget {
  const _AiSettingsBody();

  @override
  State<_AiSettingsBody> createState() => _AiSettingsBodyState();
}

class _AiSettingsBodyState extends State<_AiSettingsBody> {
  final AppSettings s = AppSettings.instance;
  late final TextEditingController _key = TextEditingController(text: s.apiKey);
  late final TextEditingController _model = TextEditingController(text: s.model);
  bool _show = false;

  static const _models = ['gemini-flash-latest', 'gemini-pro-latest', 'gemini-2.5-flash', 'gemini-2.5-pro'];

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData('text/plain');
    final t = d?.text?.trim();
    if (t != null && t.isNotEmpty) setState(() => _key.text = t);
  }

  Future<void> _save() async {
    s.apiKey = _key.text.trim();
    final m = _model.text.trim();
    s.model = m.isEmpty ? AppSettings.defaultModel : m;
    await s.save();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _clear() async {
    s.apiKey = '';
    await s.save();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pengaturan Asisten AI', style: AppFonts.ui(size: 22, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Memakai Google AI Studio (Gemini). Buat API key gratis lalu tempel di bawah.',
            style: AppFonts.ui(size: 13, color: AppColors.dim, height: 1.45)),
        const SizedBox(height: 14),
        GlassCard(
          tone: GlassTone.charcoal,
          radius: 18,
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
          child: Row(
            children: [
              const Icon(Icons.link_rounded, size: 18, color: AppColors.cyan),
              const SizedBox(width: 10),
              Expanded(child: Text('aistudio.google.com/apikey', style: AppFonts.code(size: 12.5, height: 1.2))),
              TextButton(
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: 'https://aistudio.google.com/apikey'));
                  toast(context, 'Link disalin — buka di browser');
                },
                child: Text('Salin', style: AppFonts.ui(size: 13, weight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassField(
          controller: _key,
          label: 'API key',
          hint: 'AIza…',
          icon: Icons.key_rounded,
          obscure: !_show,
          mono: true,
          suffix: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20),
              onPressed: () => setState(() => _show = !_show),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.content_paste_rounded, size: 20),
              onPressed: _paste,
            ),
          ]),
        ),
        const SizedBox(height: 12),
        GlassField(controller: _model, label: 'Model', hint: AppSettings.defaultModel, icon: Icons.memory_rounded, mono: true),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in _models)
              GestureDetector(
                onTap: () => setState(() => _model.text = m),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(_model.text == m ? 60 : 22),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withAlpha(50)),
                  ),
                  child: Text(m, style: AppFonts.code(size: 11.5, height: 1.2, weight: FontWeight.w600)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            if (s.hasKey) ...[
              GlassButton(label: 'Hapus key', filled: false, color: AppColors.danger, onPressed: _clear),
              const SizedBox(width: 10),
            ],
            Expanded(child: GlassButton(label: 'Simpan', icon: Icons.check_rounded, expand: true, onPressed: _save)),
          ],
        ),
      ],
    );
  }
}
