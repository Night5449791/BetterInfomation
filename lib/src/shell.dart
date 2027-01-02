import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';

import 'bridge.dart';
import 'pages/device_page.dart';
import 'pages/hardware_page.dart';
import 'pages/home_page.dart';
import 'pages/network_page.dart';
import 'pages/setup_page.dart';
import 'pages/system_page.dart';
import 'report.dart';
import 'util.dart';
import 'widgets.dart';

/// Exposes the current report / privilege state to the tab pages inside the shell.
class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.report,
    required this.status,
    required this.bridge,
    required this.snackbar,
    required this.refresh,
    required this.requestShizuku,
    required this.openShizuku,
    required super.child,
  });

  final Report report;
  final PrivilegeStatus status;
  final Bridge bridge;
  final MiuixSnackbarHostState snackbar;
  final Future<void> Function() refresh;
  final Future<void> Function() requestShizuku;
  final Future<void> Function() openShizuku;

  static ShellScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ShellScope>();
    assert(scope != null, 'ShellScope not found in context');
    return scope!;
  }

  @override
  bool updateShouldNotify(ShellScope oldWidget) =>
      report != oldWidget.report || status != oldWidget.status;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.bridge});

  final Bridge bridge;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _snackbar = MiuixSnackbarHostState();
  final Map<int, MiuixExitUntilCollapsedScrollBehavior> _behaviors = {};
  final Map<int, ScrollController> _controllers = {};

  PrivilegeStatus _status = PrivilegeStatus.empty;
  Report? _report;
  String? _error;
  bool _busy = false;
  bool _statusChecked = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.bridge.setPrivilegeListener(_onPrivilegeChanged);
    _load(refresh: true);
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _snackbar.dispose();
    super.dispose();
  }

  MiuixExitUntilCollapsedScrollBehavior _behavior(int tab) =>
      _behaviors.putIfAbsent(tab, () => MiuixExitUntilCollapsedScrollBehavior());

  ScrollController _controller(int tab) =>
      _controllers.putIfAbsent(tab, () => ScrollController());

  void _onPrivilegeChanged(PrivilegeStatus status) {
    if (!mounted) return;
    setState(() => _status = status);
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final status = await widget.bridge.status(refresh: refresh);
      if (!mounted) return;
      setState(() {
        _status = status;
        _statusChecked = true;
        if (!status.hasPrivilege) {
          _report = null;
          _tab = 0;
        }
      });
      if (!status.hasPrivilege) {
        setState(() => _busy = false);
        return;
      }
      final raw = await widget.bridge.readJson();
      final decoded = decodeInfo(raw);
      if (decoded.isEmpty || decoded.containsKey('error')) {
        throw Exception(decoded['error']?.toString() ?? '读取结果无效');
      }
      if (!mounted) return;
      setState(() {
        _report = Report(decoded);
        _error = null;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      final message = _describeError(e);
      if (_report != null) {
        _snackbar.showSnackbar('刷新失败：$message');
        setState(() => _busy = false);
      } else {
        setState(() {
          _error = message;
          _busy = false;
          _statusChecked = true;
        });
      }
    }
  }

  String _describeError(Object e) {
    if (e is PlatformException) {
      final m = e.message?.trim() ?? '';
      return m.isNotEmpty ? m : e.code;
    }
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.substring(11) : s;
  }

  Future<void> _requestShizuku() async {
    try {
      final ok = await widget.bridge.requestShizuku();
      if (!mounted) return;
      if (!ok) _snackbar.showSnackbar('Shizuku 服务未运行，请先启动 Shizuku');
    } catch (_) {
      if (mounted) _snackbar.showSnackbar('请求 Shizuku 授权失败');
    }
  }

  Future<void> _openShizuku() async {
    try {
      final ok = await widget.bridge.openShizuku();
      if (!mounted) return;
      if (!ok) _snackbar.showSnackbar('未找到 Shizuku 应用');
    } catch (_) {
      if (mounted) _snackbar.showSnackbar('无法打开 Shizuku');
    }
  }

  String _deviceSummary() {
    final rep = _report;
    if (rep == null) return '设备信息读取器';
    final d = rep.device;
    final parts = <String>[];
    final name = firstNonEmpty([sVal(d['market_name']), sVal(d['model'])]);
    if (name.isNotEmpty) parts.add(name);
    final oem = sVal(d['oem_name']);
    if (oem.isNotEmpty) parts.add(oem);
    final android = sVal(d['android']);
    if (android.isNotEmpty) parts.add('Android $android');
    if (parts.isEmpty) parts.add('设备信息');
    return parts.join(' · ');
  }

  Widget _buildTopBar(BuildContext context) {
    final tabs = <({String title, String subtitle})>[
      (title: 'Better Information', subtitle: _deviceSummary()),
      (title: '设备', subtitle: '型号、系统构建与内核'),
      (title: '硬件', subtitle: '处理器、内存、存储、电池与屏幕'),
      (title: '网络', subtitle: 'Wi-Fi、移动网络与接口'),
      (title: '系统', subtitle: '权限、系统属性与关于'),
    ];
    final t = tabs[_tab.clamp(0, tabs.length - 1).toInt()];
    return MiuixTopAppBar(
      key: ValueKey('topbar-$_tab'),
      title: t.title,
      largeTitle: t.title,
      subtitle: t.subtitle,
      scrollBehavior: _behavior(_tab),
      actions: [
        if (_busy)
          const SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: MiuixCircularProgressIndicator(size: 18, strokeWidth: 2),
            ),
          )
        else
          MiuixIconButton(
            onPressed: () => _load(refresh: true),
            child: MiuixIcon(icon: Icons.refresh_rounded, size: 22),
          ),
      ],
    );
  }

  Widget _buildNavBar(BuildContext context) {
    const items = <({IconData icon, String label})>[
      (icon: Icons.home_rounded, label: '首页'),
      (icon: Icons.smartphone_rounded, label: '设备'),
      (icon: Icons.memory_rounded, label: '硬件'),
      (icon: Icons.wifi_rounded, label: '网络'),
      (icon: Icons.settings_rounded, label: '系统'),
    ];
    return MiuixNavigationBar(
      children: [
        for (var i = 0; i < items.length; i++)
          MiuixNavigationBarItem(
            selected: _tab == i,
            onPressed: () {
              if (_tab == i) {
                final c = _controller(i);
                if (c.hasClients) {
                  c.animateTo(
                    0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                  );
                }
              } else {
                setState(() => _tab = i);
              }
            },
            icon: MiuixIcon(icon: items[i].icon, size: 24),
            label: items[i].label,
          ),
      ],
    );
  }

  Widget _pageForTab() {
    switch (_tab) {
      case 1:
        return DevicePage(behavior: _behavior(1), controller: _controller(1));
      case 2:
        return HardwarePage(behavior: _behavior(2), controller: _controller(2));
      case 3:
        return NetworkPage(behavior: _behavior(3), controller: _controller(3));
      case 4:
        return SystemPage(behavior: _behavior(4), controller: _controller(4));
      default:
        return HomePage(behavior: _behavior(0), controller: _controller(0));
    }
  }

  Widget _buildBody() {
    if (!_statusChecked) {
      return const _LoadingView(text: '正在检测访问权限…');
    }
    if (!_status.hasPrivilege) {
      return SetupPage(
        status: _status,
        behavior: _behavior(0),
        controller: _controller(0),
        onRetry: () => _load(refresh: true),
        onRequestShizuku: _requestShizuku,
        onOpenShizuku: _openShizuku,
      );
    }
    final report = _report;
    if (report == null) {
      if (_busy) {
        return _LoadingView(
          text: _status.mode == 'root' ? '正在通过 Root 读取设备信息…' : '正在通过 Shizuku 读取设备信息…',
        );
      }
      return _ErrorView(
        message: _error ?? '读取失败',
        behavior: _behavior(0),
        controller: _controller(0),
        onRetry: () => _load(refresh: true),
      );
    }
    return ShellScope(
      report: report,
      status: _status,
      bridge: widget.bridge,
      snackbar: _snackbar,
      refresh: () => _load(refresh: true),
      requestShizuku: _requestShizuku,
      openShizuku: _openShizuku,
      child: _pageForTab(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasReport = _status.hasPrivilege && _report != null;
    return AppToastScope(
      snackbar: _snackbar,
      child: MiuixScaffold(
        topBar: _buildTopBar(context),
        bottomBar: hasReport ? _buildNavBar(context) : null,
        snackbarHost: MiuixSnackbarHost(state: _snackbar, blurSigma: 30),
        content: (padding) => Material(
          type: MaterialType.transparency,
          child: Padding(padding: padding, child: _buildBody()),
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiuixCircularProgressIndicator(size: 28, strokeWidth: 3),
          const SizedBox(height: 16),
          MiuixText(
            text,
            style: theme.textStyles.body2,
            color: theme.colors.onSurfaceVariantSummary,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.behavior,
    required this.controller,
    required this.onRetry,
  });

  final String message;
  final MiuixExitUntilCollapsedScrollBehavior behavior;
  final ScrollController controller;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final ts = theme.textStyles;
    final colors = theme.colors;
    return PageScroll(
      behavior: behavior,
      controller: controller,
      children: [
        const SizedBox(height: 24),
        MiuixCard(
          insideMargin: const EdgeInsets.all(20),
          child: Column(
            children: [
              MiuixIcon(icon: Icons.error_outline_rounded, size: 40, tint: colors.error),
              const SizedBox(height: 12),
              MiuixText('读取设备信息失败', style: ts.title4, fontWeight: FontWeight.w600),
              const SizedBox(height: 8),
              MiuixText(
                message,
                style: ts.body2,
                color: colors.onSurfaceVariantSummary,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              MiuixButton(
                onPressed: onRetry,
                colors: MiuixButtonDefaults.buttonColorsPrimary(context),
                child: MiuixText('重试', style: ts.button),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
