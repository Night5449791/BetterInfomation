import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../util.dart';
import '../widgets.dart';

/// Driver-level hardware nodes collected from /proc and /sys.
/// Some nodes are readable with the plain shell identity (GPU utilization,
/// ZRAM, backlight, UFS capacity) while others (cpufreq, device tree, chip
/// id) only work as root.
class DriversPage extends StatelessWidget {
  const DriversPage({super.key, required this.drivers});

  final Map<String, dynamic> drivers;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final privileged = bVal(drivers['privileged']);

    final gpu = mapOf(drivers['gpu']);
    final dram = mapOf(drivers['dram']);
    final ufs = mapOf(drivers['ufs']);
    final zram = mapOf(drivers['zram']);
    final backlight = mapOf(drivers['backlight']);
    final cpu = mapOf(drivers['cpu']);
    final dt = mapOf(drivers['device_tree']);
    final inputs = drivers['input_devices'] is List
        ? (drivers['input_devices'] as List)
            .map((e) => sVal(e))
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    final missingHint = privileged ? '节点不可用' : '需要 Root 权限';

    String numText(dynamic v, String Function(num) fmt) {
      if (v is num) return fmt(v);
      return '';
    }

    // Value row that explains missing nodes instead of showing a bare dash.
    Widget row(String title, String value, {bool mono = false}) {
      final missing = value.isEmpty || value == '—';
      return InfoRow(
        title,
        missing ? missingHint : value,
        mono: mono,
        copyValue: missing ? '' : null,
        valueColor: missing ? colors.onSurfaceVariantSummary : null,
      );
    }

    // ---- Chip & kernel ----
    final ecid = sVal(drivers['ecid']);
    final modules = numText(drivers['modules_count'], (v) => '${v.toInt()} 个');
    final dtModel = sVal(dt['model']);
    final dtCompat = sVal(dt['compatible']);

    // ---- CPU cpufreq ----
    final governor = sVal(cpu['governor']);
    final governors = cpu['available_governors'] is List
        ? (cpu['available_governors'] as List)
            .map((e) => sVal(e))
            .where((e) => e.isNotEmpty)
            .join(' / ')
        : '';

    // ---- GPU ----
    final gpuActive = gpu['active'] is num
        ? (iVal(gpu['active']) != 0 ? '活跃' : '空闲')
        : '';
    final busy3d = numText(gpu['busy_3d'], (v) => '${v.toInt()}%');
    final busyTa = numText(gpu['busy_ta'], (v) => '${v.toInt()}%');
    final busyCompute = numText(gpu['busy_compute'], (v) => '${v.toInt()}%');
    final mfgPwr = numText(gpu['mfg_pwr'], (v) => '${v.toInt()}');
    final oppIdx = numText(gpu['opp_index'], (v) => '${v.toInt()}');
    final gpuFreq = numText(gpu['freq_khz'], (v) => fmtGhz(v));
    final workingCount =
        numText(gpu['working_opp_count'], (v) => '${v.toInt()} 个');
    final signedCount = numText(gpu['signed_opp_count'], (v) => '${v.toInt()}');
    final workingMax = numText(gpu['working_max_khz'], (v) => fmtGhz(v));
    final workingMin = numText(gpu['working_min_khz'], (v) => fmtGhz(v));
    final devCur = numText(gpu['devfreq_cur_hz'], (v) => fmtFreqHz(v));
    final devMin = numText(gpu['devfreq_min_hz'], (v) => fmtFreqHz(v));
    final devMax = numText(gpu['devfreq_max_hz'], (v) => fmtFreqHz(v));
    final memUsed = numText(gpu['memory_used_kb'], (v) => fmtKb(v));
    final memCtx = numText(gpu['memory_contexts'], (v) => '${v.toInt()} 个');

    // ---- DRAM ----
    final dramCur = numText(dram['cur_mhz'], (v) => '${v.toInt()} MHz');
    final dramMin = numText(dram['min_mhz'], (v) => '${v.toInt()} MHz');
    final dramMax = numText(dram['max_mhz'], (v) => '${v.toInt()} MHz');
    final dramFreqs = dram['freqs_mhz'] is List
        ? (dram['freqs_mhz'] as List)
            .map((e) => iVal(e))
            .where((e) => e > 0)
            .toList()
        : const <int>[];
    final dramFreqText =
        dramFreqs.isEmpty ? '' : '${dramFreqs.join(' / ')} MHz';

    // ---- UFS ----
    final ufsVendor = sVal(ufs['vendor']);
    final ufsModel = sVal(ufs['model']);
    final ufsRev = sVal(ufs['rev']);
    final ufsCapacity =
        numText(ufs['capacity_bytes'], (v) => fmtBytes(v));
    final gearTx = numText(ufs['gear_tx'], (v) => 'Gear ${v.toInt()}');
    final gearRx = numText(ufs['gear_rx'], (v) => 'Gear ${v.toInt()}');
    final laneTx = numText(ufs['lane_tx'], (v) => '${v.toInt()} 通道');
    final laneRx = numText(ufs['lane_rx'], (v) => '${v.toInt()} 通道');
    final ufsRate = numText(ufs['rate'], (v) => '${v.toInt()}');

    // ---- ZRAM ----
    final zramState = zram.containsKey('enabled')
        ? (bVal(zram['enabled']) ? '已启用' : '未启用')
        : '';
    final zramAlgo = sVal(zram['algorithm']);
    final zramDisk = numText(zram['disksize_bytes'], (v) => fmtBytes(v));
    final zramOrig = numText(zram['orig_bytes'], (v) => fmtBytes(v));
    final zramCompr = numText(zram['compr_bytes'], (v) => fmtBytes(v));
    final zramMemUsed = numText(zram['mem_used_bytes'], (v) => fmtBytes(v));
    final zramMemLimitRaw = zram['mem_limit_bytes'];
    final zramMemLimit = zramMemLimitRaw is num
        ? (zramMemLimitRaw <= 0 ? '无限制' : fmtBytes(zramMemLimitRaw))
        : '';
    final zramMemMax =
        numText(zram['mem_used_max_bytes'], (v) => fmtBytes(v));

    // ---- Backlight ----
    final blBrightness = backlight['brightness'];
    final blMax = backlight['max_brightness'];
    final blPct = backlight['percent'];
    String backlightText = '';
    if (blBrightness is num && blMax is num) {
      backlightText = '${blBrightness.toInt()} / ${blMax.toInt()}';
      if (blPct is num) backlightText += '（${blPct.toInt()}%）';
    }

    return MiuixScaffold(
      topBar: MiuixSmallTopAppBar(
        title: '驱动信息',
        subtitle: privileged ? 'Root 节点' : 'Shizuku（shell）· 部分受限',
        navigationIcon: MiuixIconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: MiuixIcon(icon: Icons.arrow_back_rounded, size: 24),
        ),
      ),
      content: (padding) => Padding(
        padding: padding,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          children: [
            if (!privileged) ...[
              const _DriversNotice(),
              const SizedBox(height: 4),
            ],
            const SectionTitle('芯片与内核'),
            InfoCard(
              children: [
                row('芯片唯一编号', ecid, mono: true),
                row('内核模块数量', modules),
                row('设备树型号', dtModel),
                row('设备树兼容', dtCompat, mono: true),
              ],
            ),
            const SectionTitle('处理器调频'),
            InfoCard(
              children: [
                row('当前调速器', governor),
                row('可用调速器', governors),
              ],
            ),
            SectionTitle('输入设备（${inputs.length}）'),
            if (inputs.isEmpty)
              InfoCard(children: [row('输入设备', '')])
            else
              MiuixCard(
                insideMargin: EdgeInsets.zero,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: withDividers([
                    for (final n in inputs) _InputDeviceRow(name: n),
                  ]),
                ),
              ),
            const SectionTitle('图形处理器（Mali）'),
            InfoCard(
              children: [
                row('GPU 活跃状态', gpuActive),
                row('3D 负载', busy3d),
                row('TA 负载', busyTa),
                row('计算负载', busyCompute),
                row('当前频点索引', oppIdx),
                row('当前频率', gpuFreq),
                row('可用频点数量', workingCount),
                row('已签核频点数量', signedCount),
                row('最高频点', workingMax),
                row('最低频点', workingMin),
                row('devfreq 当前频率', devCur),
                row('devfreq 最低频率', devMin),
                row('devfreq 最高频率', devMax),
                row('显存占用', memUsed),
                row('显存上下文数量', memCtx),
                row('GPU 电源域（MFG_PWR）', mfgPwr),
              ],
            ),
            const SectionTitle('内存频率'),
            InfoCard(
              children: [
                row('当前频率', dramCur),
                row('最低频率', dramMin),
                row('最高频率', dramMax),
                row('可用频率', dramFreqText),
              ],
            ),
            const SectionTitle('存储（UFS）'),
            InfoCard(
              children: [
                row('厂商', ufsVendor),
                row('型号', ufsModel),
                row('版本', ufsRev),
                row('容量', ufsCapacity),
                row('发送档位', gearTx),
                row('接收档位', gearRx),
                row('发送通道', laneTx),
                row('接收通道', laneRx),
                row('链路速率（原始值）', ufsRate),
              ],
            ),
            const SectionTitle('ZRAM'),
            InfoCard(
              children: [
                row('状态', zramState),
                row('压缩算法', zramAlgo),
                row('磁盘大小', zramDisk),
                row('原始数据', zramOrig),
                row('压缩后数据', zramCompr),
                row('已用内存', zramMemUsed),
                row('内存上限', zramMemLimit),
                row('历史峰值内存', zramMemMax),
              ],
            ),
            const SectionTitle('背光'),
            InfoCard(
              children: [
                row('背光亮度', backlightText),
                row('最大亮度', numText(blMax, (v) => '${v.toInt()}')),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: MiuixText(
                '点按任意条目可复制其内容',
                style: ts.footnote1,
                color: colors.onSurfaceVariantSummary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DriversNotice extends StatelessWidget {
  const _DriversNotice();

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF3A2E12) : const Color(0xFFFFF4D6);
    final fg = dark ? const Color(0xFFFFD98A) : const Color(0xFF7A4B00);
    return MiuixCard(
      insideMargin: EdgeInsets.zero,
      colors: MiuixCardColors(color: bg, contentColor: fg),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MiuixIcon(icon: Icons.lock_outline_rounded, size: 20, tint: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MiuixText(
                    '部分驱动节点需要 Root 权限',
                    style: theme.textStyles.body2,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                  const SizedBox(height: 4),
                  MiuixText(
                    '当前以 Shizuku（shell 身份）读取，部分驱动节点受系统权限限制无法读取，页面内会标记为「需要 Root 权限」；'
                    '不同机型上 GPU 利用率、ZRAM、背光等节点可能仍可读取。切换到 Root 模式可获得完整数据。',
                    style: theme.textStyles.footnote1,
                    color: fg.withValues(alpha: 0.85),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InputDeviceRow extends StatelessWidget {
  const _InputDeviceRow({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final ts = MiuixTheme.of(context).textStyles;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: MiuixText(
              name,
              style: ts.body2,
              textAlign: TextAlign.start,
            ),
          ),
        ],
      ),
    );
  }
}
