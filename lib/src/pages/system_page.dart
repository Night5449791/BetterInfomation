import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../shell.dart';
import '../util.dart';
import '../widgets.dart';
import 'drivers_page.dart';
import 'props_page.dart';
import 'sensors_page.dart';
import 'temps_page.dart';

const String kAppVersion = '0.2.0';
const String kAppBuild = '2';

class SystemPage extends StatelessWidget {
  const SystemPage({
    super.key,
    required this.behavior,
    required this.controller,
  });

  final MiuixExitUntilCollapsedScrollBehavior behavior;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final scope = ShellScope.of(context);
    final rep = scope.report;
    final status = scope.status;
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final props = rep.props;
    final counts = rep.counts;

    final modeLabel = status.mode == 'root'
        ? 'Root（Root 管理器授权）'
        : status.mode == 'shizuku'
            ? 'Shizuku（shell 身份）'
            : '未授权';
    final shizukuText = status.shizukuAvailable
        ? '运行中${status.shizukuVersion > 0 ? ' · v${status.shizukuVersion}' : ''}'
            '${status.shizukuGranted ? ' · 已授权' : ' · 未授权'}'
        : '未运行';

    return PageScroll(
      behavior: behavior,
      controller: controller,
      children: [
        const SizedBox(height: 4),
        const SectionTitle('访问权限'),
        InfoCard(
          children: [
            InfoRow('当前模式', modeLabel),
            InfoRow('执行身份', '${rep.privilegeUser}（uid ${rep.privilegeUid}）'),
            InfoRow('Root', status.root ? '已授权' : '未授权'),
            InfoRow('Shizuku', shizukuText),
          ],
        ),
        const SizedBox(height: 10),
        MiuixCard(
          insideMargin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                MiuixButton(
                  onPressed: () => scope.refresh(),
                  child: MiuixText('重新检测', style: ts.button),
                ),
                if (status.shizukuAvailable && !status.shizukuGranted)
                  MiuixButton(
                    onPressed: scope.requestShizuku,
                    colors: MiuixButtonDefaults.buttonColorsPrimary(context),
                    child: MiuixText('请求 Shizuku 授权', style: ts.button),
                  ),
                if (status.shizukuAvailable)
                  MiuixButton(
                    onPressed: scope.openShizuku,
                    child: MiuixText('打开 Shizuku', style: ts.button),
                  ),
              ],
            ),
          ),
        ),
        const SectionTitle('工具与数据'),
        MiuixCard(
          insideMargin: EdgeInsets.zero,
          child: Column(
            children: [
              MiuixArrowPreference(
                title: '系统属性',
                summary: '${props.length} 项 getprop 属性 · 可搜索与复制',
                onClick: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => PropsPage(props: props)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: MiuixHorizontalDivider(),
              ),
              MiuixArrowPreference(
                title: '传感器',
                summary: '${rep.sensors.length} 个传感器',
                onClick: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SensorsPage(sensors: rep.sensors),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: MiuixHorizontalDivider(),
              ),
              MiuixArrowPreference(
                title: '温度传感器',
                summary: '${rep.temperatures.length} 个温度区域',
                onClick: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TempsPage(temps: rep.temperatures),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: MiuixHorizontalDivider(),
              ),
              MiuixArrowPreference(
                title: '驱动信息',
                summary: rep.driversPrivileged
                    ? 'Mali 负载 / 调频 / UFS / ZRAM / 背光'
                    : 'Mali 负载 / 调频 / UFS / ZRAM / 背光 · 部分需要 Root',
                onClick: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DriversPage(drivers: rep.drivers),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('应用与功能'),
        InfoCard(
          children: [
            InfoRow('已安装应用', '${iVal(counts['packages_total'])} 个'),
            InfoRow('第三方应用', '${iVal(counts['packages_third_party'])} 个'),
            InfoRow('系统特性', '${iVal(counts['features_total'])} 项'),
          ],
        ),
        const SectionTitle('设备标签'),
        MiuixCard(
          insideMargin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _LabelEditor(initial: rep.label),
          ),
        ),
        const SectionTitle('关于'),
        InfoCard(
          children: [
            const InfoRow('应用名称', 'Better Information'),
            const InfoRow('应用 ID', 'com.night5449791.betterinfomation', mono: true),
            const InfoRow('版本', '$kAppVersion（build $kAppBuild）'),
            const InfoRow('采集核心', 'Rust · betterinfo（schema v3）'),
            const InfoRow('界面框架', 'Flutter · flutter_miuix'),
            const InfoRow(
              '源码',
              'github.com/Night5449791/BetterInfomation',
              mono: true,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: MiuixText(
            '所有信息仅在本机读取与展示，不联网、不上传。\n读取依赖 Root 或已授权的 Shizuku。',
            style: ts.footnote1,
            color: colors.onSurfaceVariantSummary,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _LabelEditor extends StatefulWidget {
  const _LabelEditor({required this.initial});

  final String initial;

  @override
  State<_LabelEditor> createState() => _LabelEditorState();
}

class _LabelEditorState extends State<_LabelEditor> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final scope = ShellScope.of(context);
    final text = _controller.text.trim();
    setState(() => _saving = true);
    try {
      await scope.bridge.setLabel(text);
      await scope.refresh();
      if (!mounted) return;
      scope.snackbar.showSnackbar(text.isEmpty ? '标签已清空' : '标签已保存');
    } catch (e) {
      if (!mounted) return;
      final s = e.toString();
      scope.snackbar.showSnackbar(
        '保存失败：${s.startsWith('Exception: ') ? s.substring(11) : s}',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MiuixText(
          '写入 /data/local/tmp/betterinfo_label，以当前 Root / Shizuku 身份保存，并显示在首页。',
          style: ts.footnote1,
          color: colors.onSurfaceVariantSummary,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MiuixTextField(
                controller: _controller,
                label: '设备标签',
                useLabelAsPlaceholder: true,
                singleLine: true,
                insideMargin: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(width: 10),
            MiuixButton(
              onPressed: _saving ? null : _save,
              colors: MiuixButtonDefaults.buttonColorsPrimary(context),
              minWidth: 76,
              child: MiuixText(_saving ? '保存中…' : '保存', style: ts.button),
            ),
          ],
        ),
      ],
    );
  }
}
