import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../services/settings.dart';
import '../services/storage_access.dart';
import '../widgets/glass.dart';
import '../widgets/liquid_tab_bar.dart';
import 'assistant.dart';
import 'home.dart';
import 'projects.dart';

/// Kerangka utama: halaman tab + tab bar liquid glass melayang di bawah.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  final AppState app = AppState.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _boot() async {
    final s = AppSettings.instance;
    if (!Platform.isAndroid || s.permAsked || s.useShared || !mounted) return;
    await StorageAccess.promptAndRequest(context);
    app.touchFs();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && Platform.isAndroid) {
      StorageAccess.refresh().then((_) => app.touchFs());
    }
  }

  void _onSelect(int i) {
    if (i == 3) {
      app.closeProject();
      if (mounted) toast(context, 'Proyek ditutup');
      return;
    }
    app.setTab(i);
  }

  void _back() {
    if (app.projectBack?.call() == true) return;
    if (app.tab == 1 && app.openProject != null) {
      app.closeProject();
      return;
    }
    if (app.tab != 0) {
      app.setTab(0);
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom > 0;
    final bottomGap = math.max(mq.padding.bottom, 10.0);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: LiquidBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          resizeToAvoidBottomInset: true,
          body: ListenableBuilder(
            listenable: Listenable.merge([app, app.navHidden]),
            builder: (context, _) {
              final hasProject = app.openProject != null;
              final hidden = keyboard || app.navHidden.value;
              final space = hidden ? 0.0 : bottomGap + LiquidTabBar.height + 10;
              final items = <TabItem>[
                const TabItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
                const TabItem(Icons.folder_outlined, Icons.folder_rounded, 'Proyek'),
                const TabItem(Icons.smart_toy_outlined, Icons.smart_toy_rounded, 'Asisten AI'),
                if (hasProject)
                  const TabItem(Icons.logout_rounded, Icons.logout_rounded, 'Keluar', action: true, color: Color(0xFFFF8A8A)),
              ];
              return Stack(
                children: [
                  Positioned.fill(
                    child: NavInset(
                      bottom: space,
                      child: IndexedStack(
                        index: app.tab,
                        children: const [HomePage(), ProjectsTab(), AssistantPage()],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: bottomGap,
                    child: IgnorePointer(
                      ignoring: hidden,
                      child: AnimatedSlide(
                        offset: hidden ? const Offset(0, 1.6) : Offset.zero,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        child: AnimatedOpacity(
                          opacity: hidden ? 0 : 1,
                          duration: const Duration(milliseconds: 220),
                          child: LiquidTabBar(items: items, selected: app.tab, onSelect: _onSelect),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
