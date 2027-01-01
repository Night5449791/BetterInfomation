import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'bridge.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.bridge});

  final Bridge bridge;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  PrivilegeStatus _status = PrivilegeStatus.empty;
  Map<String, dynamic> _info = const {};
  String _error = '';
  bool _loading = true;
  bool _busy = false;
  final _labelCtrl = TextEditingController();
  String _label = '';

  @override
  void initState() {
    super.initState();
    widget.bridge.setPrivilegeListener((s) {
      if (!mounted) return;
      setState(() => _status = s);
      _load(refresh: true);
    });
    _load(refresh: true);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final status = await widget.bridge.status(refresh: refresh);
      if (!mounted) return;
      setState(() => _status = status);
      if (!status.hasPrivilege) {
        setState(() {
          _info = const {};
          _loading = false;
        });
        return;
      }
      final raw = await widget.bridge.readJson();
      final info = decodeInfo(raw);
      if (!mounted) return;
      setState(() {
        _info = info;
        _label = (info['label'] as String?) ?? '';
        _labelCtrl.text = _label;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _requestShizuku() async {
    setState(() => _busy = true);
    final ok = await widget.bridge.requestShizuku();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      setState(() => _error = 'Shizuku service is not running');
    }
  }

  Future<void> _openShizuku() async {
    final ok = await widget.bridge.openShizuku();
    if (!mounted) return;
    if (!ok) setState(() => _error = 'Shizuku app is not installed');
  }

  Future<void> _saveLabel() async {
    final label = _labelCtrl.text;
    setState(() => _busy = true);
    try {
      await widget.bridge.setLabel(label);
      if (!mounted) return;
      setState(() {
        _label = label;
        _error = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PrismScaffold(
      bar: _buildBar(context),
      body: _status.hasPrivilege ? _buildInfo(context) : _buildRefused(context),
    );
  }

  PreferredSizeWidget _buildBar(BuildContext context) {
    return _Bar(
      child: AppBar(
        title: const Text('Better Information'),
        actions: [
          if (_status.hasPrivilege)
            AppBarActionButton(
              data: IconButtonData(
                glyph: Glyphs.more,
                tooltip: '刷新',
                onPressed: _loading ? null : () => _load(refresh: true),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRefused(BuildContext context) {
    final colors = context.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 64, 16, 32),
      children: [
        Text(
          '拒绝运行',
          style: AppTextStyle.title1.of(context).copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: 8),
        Text(
          '普通 app 用户不允许读取设备信息。需要 KernelSU / root，或 Shizuku 授权。',
          style: AppTextStyle.body.of(context).copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Surface(
          color: colors.errorContainer,
          shape: AppShape.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _status.detail.isEmpty ? 'No privilege detected' : _status.detail,
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: colors.onErrorContainer),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_status.shizukuAvailable) ...[
          FilledButton(
            onPressed: _busy ? null : _requestShizuku,
            child: const Text('请求 Shizuku 授权'),
          ),
          const SizedBox(height: 8),
        ] else ...[
          OutlinedButton(
            onPressed: _openShizuku,
            child: const Text('打开 Shizuku'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _requestShizuku,
            child: const Text('重新检测 Shizuku'),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          onPressed: _busy ? null : () => _load(refresh: true),
          child: const Text('重新检测权限'),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            _error,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colors.error),
          ),
        ],
      ],
    );
  }

  Widget _buildInfo(BuildContext context) {
    final colors = context.colorScheme;
    if (_loading && _info.isEmpty) {
      return const Center(child: ActivityIndicator());
    }
    final privilege = _asMap(_info['privilege']);
    final device = _asMap(_info['device']);
    final cpu = _asMap(_info['cpu']);
    final memory = _asMap(_info['memory']);
    final display = _asMap(_info['display']);
    final battery = _asMap(_info['battery']);
    final network = _asMap(_info['network']);
    final storage = _asList(_info['storage']);
    final interfaces = _asList(network['interfaces']);

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 56, 0, 32),
      children: [
        ListHeader(title: '权限', caption: _status.detail),
        generateGroup([
          DecorationListItem(
            title: const Text('运行模式'),
            subtitle: Text('${privilege['user'] ?? _status.mode} (uid ${privilege['uid'] ?? _status.uid})'),
          ),
        ]),
        ListHeader(title: '标签', caption: '少数可修改项'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _labelCtrl,
                decoration: const InputDecoration(hintText: '输入设备标签'),
                maxLength: 64,
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _busy ? null : _saveLabel,
                child: const Text('保存标签'),
              ),
              const SizedBox(height: 4),
              Text(
                _label.isEmpty ? '当前标签: (空)' : '当前标签: $_label',
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        _section('设备', device),
        _section('CPU', cpu),
        _section('内存', memory),
        _section('显示', display),
        _section('电池', battery),
        _section('网络', _networkMap(network, interfaces)),
        if (storage.isNotEmpty) ...[
          ListHeader(title: '存储'),
          generateGroup([
            for (final item in storage)
              DecorationListItem(
                title: Text('${_asMap(item)['mount'] ?? ''}'),
                subtitle: Text(
                  '${_formatKb(_intOf(_asMap(item)['used_kb']))} / ${_formatKb(_intOf(_asMap(item)['total_kb']))} (${_asMap(item)['percent'] ?? 0}%)',
                ),
              ),
          ]),
        ],
        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _error,
              style: AppTextStyle.footnote.of(context).copyWith(color: colors.error),
            ),
          ),
      ],
    );
  }

  Map<String, dynamic> _networkMap(
    Map<String, dynamic> network,
    List<dynamic> interfaces,
  ) {
    final out = Map<String, dynamic>.from(network);
    out['interfaces'] = interfaces
        .map((e) {
          final m = _asMap(e);
          return '${m['iface'] ?? ''} ${m['family'] ?? ''} ${m['address'] ?? ''}';
        })
        .join('\n');
    return out;
  }

  Widget _section(String title, Map<String, dynamic> map) {
    final rows = <Widget>[];
    map.forEach((key, value) {
      if (value is List || value is Map) return;
      final text = value == null ? '' : '$value';
      if (text.isEmpty) return;
      rows.add(
        DecorationListItem(
          title: Text(key),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(
              text,
              textAlign: TextAlign.right,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
    });
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListHeader(title: title),
        generateGroup(rows),
      ],
    );
  }
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((k, v) => MapEntry('$k', v));
  }
  return const <String, dynamic>{};
}

List<dynamic> _asList(Object? value) => value is List ? value : const [];

int _intOf(Object? value) => value is num ? value.toInt() : 0;

String _formatKb(int kb) {
  if (kb >= 1024 * 1024) return '${(kb / 1024 / 1024).toStringAsFixed(1)} GB';
  if (kb >= 1024) return '${(kb / 1024).toStringAsFixed(1)} MB';
  return '$kb KB';
}

class _Bar extends StatelessWidget implements PreferredSizeWidget {
  const _Bar({required this.child});

  final Widget child;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) => child;
}
