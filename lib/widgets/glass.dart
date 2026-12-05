import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Latar belakang gradien dengan blob cahaya yang bergerak pelan (nuansa liquid).
class LiquidBackground extends StatefulWidget {
  final Widget child;
  const LiquidBackground({super.key, required this.child});

  @override
  State<LiquidBackground> createState() => _LiquidBackgroundState();
}

class _LiquidBackgroundState extends State<LiquidBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 22))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _blob(Alignment a, double size, Color c) => Align(
        alignment: a,
        child: IgnorePointer(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [c.withAlpha(170), c.withAlpha(0)]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B1020), Color(0xFF111A3A), Color(0xFF1B0F3A)],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value * 2 * math.pi;
                return Stack(
                  children: [
                    _blob(Alignment(math.sin(t) * 0.8, math.cos(t) * 0.6 - 0.4), 380, const Color(0xFF3D7BFF)),
                    _blob(Alignment(math.cos(t + 2) * 0.9, math.sin(t + 1) * 0.7 + 0.3), 420, const Color(0xFF9B5CFF)),
                    _blob(Alignment(math.sin(t + 4) * 0.7, math.cos(t + 3) * 0.8), 340, const Color(0xFF19D3C5)),
                  ],
                );
              },
            ),
          ),
        ),
        Positioned.fill(child: widget.child),
      ],
    );
  }
}

/// Nuansa kaca: light (putih bening), charcoal (hitam keabu-abuan), navy (biru gelap), accent (biru-ungu).
enum GlassTone { light, charcoal, navy, accent }

class _Spec {
  final List<Color> colors;
  final Color border;
  const _Spec(this.colors, this.border);
}

_Spec _spec(GlassTone t) {
  switch (t) {
    case GlassTone.light:
      return const _Spec([Color(0x38FFFFFF), Color(0x0EFFFFFF)], Color(0x40FFFFFF));
    case GlassTone.charcoal:
      return const _Spec([Color(0xB0383B42), Color(0xD80E0F12)], Color(0x33FFFFFF));
    case GlassTone.navy:
      return const _Spec([Color(0xCC252E5C), Color(0xE0121735)], Color(0x40FFFFFF));
    case GlassTone.accent:
      return const _Spec([Color(0xBB6C8CFF), Color(0x909B5CFF)], Color(0x66FFFFFF));
  }
}

/// Kartu kaca: blur + gradien tembus pandang + garis tepi + kilau di tepi atas.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final GlassTone tone;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.blur = 24,
    this.tone = GlassTone.light,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    final s = _spec(tone);
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null || onLongPress != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, onLongPress: onLongPress, child: content),
      );
    }
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: br,
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: s.colors),
                border: Border.all(color: s.border, width: 1),
              ),
              child: content,
            ),
            Positioned(
              top: 0,
              left: radius * 0.7,
              right: radius * 0.7,
              height: 1.2,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x7AFFFFFF), Color(0x00FFFFFF)]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kolom input bergaya kaca hitam keabu-abuan.
class GlassField extends StatelessWidget {
  final TextEditingController controller;
  final String? hint;
  final String? label;
  final IconData? icon;
  final Widget? suffix;
  final bool obscure;
  final bool autofocus;
  final bool mono;
  final int maxLines;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? action;

  const GlassField({
    super.key,
    required this.controller,
    this.hint,
    this.label,
    this.icon,
    this.suffix,
    this.obscure = false,
    this.autofocus = false,
    this.mono = false,
    this.maxLines = 1,
    this.onSubmitted,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final style = mono ? AppFonts.code(size: 13.5, height: 1.3) : AppFonts.ui(size: 15, weight: FontWeight.w600);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 6),
            child: Text(label!, style: AppFonts.ui(size: 12, weight: FontWeight.w700, color: AppColors.dim)),
          ),
        GlassCard(
          tone: GlassTone.charcoal,
          radius: 18,
          blur: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: Colors.white60), const SizedBox(width: 10)],
              Expanded(
                child: TextField(
                  controller: controller,
                  autofocus: autofocus,
                  obscureText: obscure,
                  maxLines: obscure ? 1 : maxLines,
                  textInputAction: action,
                  onSubmitted: onSubmitted,
                  autocorrect: false,
                  enableSuggestions: !obscure && !mono,
                  cursorColor: Colors.cyanAccent,
                  style: style,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    hintText: hint,
                    hintStyle: style.copyWith(color: Colors.white38),
                  ),
                ),
              ),
              if (suffix != null) suffix!,
            ],
          ),
        ),
      ],
    );
  }
}

/// Tombol kaca berbentuk pil. [filled] = gradien warna aksen, selain itu kaca bening.
class GlassButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool filled;
  final bool expand;
  final Color? color;
  final double height;

  const GlassButton({
    super.key,
    this.label,
    this.icon,
    required this.onPressed,
    this.filled = true,
    this.expand = false,
    this.color,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    final c1 = color ?? AppColors.accent;
    final c2 = color != null ? Color.lerp(color, Colors.black, 0.35)! : AppColors.accent2;
    final colors = filled
        ? [c1.withAlpha(235), c2.withAlpha(205)]
        : [Colors.white.withAlpha(34), Colors.white.withAlpha(10)];
    final fg = filled ? Colors.white : (color ?? Colors.white);
    final br = BorderRadius.circular(height / 2);
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            type: MaterialType.transparency,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: br,
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
                border: Border.all(color: Colors.white.withAlpha(filled ? 110 : 60), width: 1),
              ),
              child: InkWell(
                borderRadius: br,
                onTap: onPressed,
                child: SizedBox(
                  height: height,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: label == null ? 14 : 20),
                    child: Row(
                      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) Icon(icon, size: 20, color: fg),
                        if (icon != null && label != null) const SizedBox(width: 8),
                        if (label != null)
                          Flexible(
                            child: Text(
                              label!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.ui(size: 14.5, weight: FontWeight.w800, color: fg),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Baris menu di dalam sheet/dialog kaca.
class GlassTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? color;
  final VoidCallback onTap;

  const GlassTile({super.key, required this.icon, required this.title, this.subtitle, this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.withAlpha(34), shape: BoxShape.circle),
                child: Icon(icon, size: 21, color: c),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppFonts.ui(size: 15, weight: FontWeight.w700, color: c)),
                    if (subtitle != null)
                      Text(subtitle!, style: AppFonts.ui(size: 12, weight: FontWeight.w500, color: AppColors.dim)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet kaca (blur + gradien navy) untuk form seperti "Proyek Baru".
Future<T?> showGlassSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: Colors.black54,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, 10 + MediaQuery.of(ctx).viewInsets.bottom),
      child: GlassCard(
        tone: GlassTone.navy,
        radius: 32,
        blur: 34,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
                builder(ctx),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Dialog kaca (menggantikan AlertDialog biasa).
Future<T?> showGlassDialog<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black54,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: GlassCard(
        tone: GlassTone.navy,
        radius: 30,
        blur: 34,
        padding: const EdgeInsets.all(22),
        child: Material(type: MaterialType.transparency, child: builder(ctx)),
      ),
    ),
  );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}
