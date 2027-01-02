import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../shell.dart';
import '../util.dart';
import '../widgets.dart';
import 'temps_page.dart';

class HardwarePage extends StatelessWidget {
  const HardwarePage({
    super.key,
    required this.behavior,
    required this.controller,
  });

  final MiuixExitUntilCollapsedScrollBehavior behavior;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final rep = ShellScope.of(context).report;
    final cpu = rep.cpu;
    final gpu = rep.gpu;
    final mem = rep.memory;
    final battery = rep.battery;
    final display = rep.display;
    final storage = rep.storage;
    final temps = rep.temperatures;
    final cores = listOfMaps(cpu['core_list']);
    final clusters = listOfMaps(cpu['clusters']);

    // ---- CPU ----
    final soc = sVal(cpu['soc_model']);
    final socMan = sVal(cpu['soc_manufacturer']);
    final hardware = sVal(cpu['hardware']);
    final clusterSummary = clusters.map((c) {
      final n = iVal(c['core_count']);
      final mx = iVal(c['max_khz']);
      return '$n × ${fmtGhz(mx)}';
    }).join(' + ');
    final cpuRows = <Widget>[
      InfoRow('SoC 型号', soc.isEmpty ? '未知' : soc),
      if (socMan.isNotEmpty) InfoRow('SoC 厂商', socMan),
      if (hardware.isNotEmpty) InfoRow('硬件平台', hardware),
      if (iVal(cpu['cores']) > 0) InfoRow('CPU 核心', '${iVal(cpu['cores'])} 核'),
      if (clusterSummary.isNotEmpty) InfoRow('核心集群', clusterSummary),
      InfoRow(
        '平均负载',
        '${dVal(cpu['load1']).toStringAsFixed(2)} / '
            '${dVal(cpu['load5']).toStringAsFixed(2)} / '
            '${dVal(cpu['load15']).toStringAsFixed(2)}',
      ),
    ];

    // ---- GPU ----
    final gpuRenderer = sVal(gpu['renderer']);
    final gpuVendor = sVal(gpu['vendor']);
    final gpuVersion = sVal(gpu['version']);
    final eglDriver = sVal(gpu['egl_driver']);
    final vulkanDriver = sVal(gpu['vulkan_driver']);
    final gpuRows = <Widget>[
      if (gpuRenderer.isNotEmpty) InfoRow('GPU 渲染器', gpuRenderer),
      if (gpuVendor.isNotEmpty) InfoRow('GPU 厂商', gpuVendor),
      if (gpuVersion.isNotEmpty) InfoRow('图形 API', gpuVersion),
      if (eglDriver.isNotEmpty) InfoRow('EGL 驱动', eglDriver),
      if (vulkanDriver.isNotEmpty) InfoRow('Vulkan 驱动', vulkanDriver),
    ];

    // ---- Memory ----
    final memTotal = iVal(mem['total_kb']);
    final memUsed = iVal(mem['used_kb']);
    final memAvailable = iVal(mem['available_kb']);
    final memFree = iVal(mem['free_kb']);
    final memBuffers = iVal(mem['buffers_kb']);
    final memCached = iVal(mem['cached_kb']);
    final swapTotal = iVal(mem['swap_total_kb']);
    final swapUsed = iVal(mem['swap_used_kb']);
    final memRows = <Widget>[
      InfoRow('总容量', fmtKb(memTotal)),
      InfoRow('已使用', fmtKb(memUsed)),
      InfoRow('可用', fmtKb(memAvailable)),
      if (memFree > 0) InfoRow('空闲', fmtKb(memFree)),
      if (memBuffers > 0) InfoRow('缓冲区', fmtKb(memBuffers)),
      if (memCached > 0) InfoRow('缓存', fmtKb(memCached)),
      InfoRow(
        '交换空间',
        swapTotal > 0 ? '${fmtKb(swapUsed)} / ${fmtKb(swapTotal)}' : '未启用',
      ),
    ];

    // ---- Storage ----
    final storageFirst =
        storage.isNotEmpty ? storage.first : const <String, dynamic>{};
    final stoTotal = iVal(storageFirst['total_kb']);
    final stoUsed = iVal(storageFirst['used_kb']);
    final stoAvail = iVal(storageFirst['avail_kb']);

    // ---- Battery ----
    final level = iVal(battery['level'], -1);
    final bStatusRaw = sVal(battery['status']);
    final bStatus = bStatusRaw.isEmpty ? 'Unknown' : bStatusRaw;
    final bHealth = sVal(battery['health']);
    final bTech = sVal(battery['technology']);
    final charging = bStatus == 'Charging';
    final voltage = iVal(battery['voltage_mv']);
    final temp = dVal(battery['temperature_c']);
    final cycles =
        battery['cycle_count'] == null ? null : iVal(battery['cycle_count']);
    final chargeFull = battery['charge_full_mah'] == null
        ? null
        : iVal(battery['charge_full_mah']);
    final chargeDesign = battery['charge_design_mah'] == null
        ? null
        : iVal(battery['charge_design_mah']);
    final chargeCounter = battery['charge_counter_mah'] == null
        ? null
        : iVal(battery['charge_counter_mah']);
    final current =
        battery['current_ma'] == null ? null : iVal(battery['current_ma']);
    final currentAvg =
        battery['current_avg_ma'] is num ? battery['current_avg_ma'] as num : null;
    final voltageOcv =
        battery['voltage_ocv_mv'] is num ? battery['voltage_ocv_mv'] as num : null;
    final chargeType = sVal(battery['charge_type']);
    final fgRawSoc =
        battery['fg_raw_soc'] is num ? battery['fg_raw_soc'] as num : null;
    final fgRawTrueSoc = battery['fg_raw_true_soc'] is num
        ? battery['fg_raw_true_soc'] as num
        : null;
    int? healthPct;
    if (chargeFull != null && chargeDesign != null && chargeDesign > 0) {
      healthPct = (chargeFull / chargeDesign * 100).round();
    }
    final powerSource = bVal(battery['ac_powered'])
        ? 'AC 充电器'
        : bVal(battery['usb_powered'])
            ? 'USB'
            : bVal(battery['wireless_powered'])
                ? '无线充电'
                : '电池供电';
    final batteryRows = <Widget>[
      InfoRow('充电状态', batteryStatusLabel(bStatus)),
      if (chargeType.isNotEmpty) InfoRow('充电类型', chargeType),
      if (bHealth.isNotEmpty) InfoRow('电池健康', batteryHealthLabel(bHealth)),
      InfoRow('电池温度', fmtTemp(temp)),
      InfoRow('电压', voltage > 0 ? '$voltage mV' : '—'),
      if (voltageOcv != null && voltageOcv > 0)
        InfoRow('开路电压', '${voltageOcv.round()} mV'),
      if (current != null) InfoRow('电流', '$current mA'),
      if (currentAvg != null) InfoRow('平均电流', fmtMa(currentAvg)),
      if (chargeCounter != null) InfoRow('剩余电量', '$chargeCounter mAh'),
      if (chargeFull != null) InfoRow('满电容量', '$chargeFull mAh'),
      if (chargeDesign != null) InfoRow('设计容量', '$chargeDesign mAh'),
      if (healthPct != null) InfoRow('健康度（估算）', '$healthPct%'),
      if (fgRawSoc != null) InfoRow('电量计原始电量', '${fgRawSoc.round()}%'),
      if (fgRawTrueSoc != null)
        InfoRow('电量计真实电量', '${fgRawTrueSoc.round()}%'),
      if (cycles != null) InfoRow('循环次数', '$cycles 次'),
      if (bTech.isNotEmpty) InfoRow('电池技术', bTech),
      InfoRow('供电方式', powerSource),
    ];

    // ---- Display ----
    final dispW = iVal(display['width']);
    final dispH = iVal(display['height']);
    final refreshHz = dVal(display['refresh_hz']);
    final refreshMax = iVal(display['refresh_max']);
    final supported = display['refresh_supported'] is List
        ? (display['refresh_supported'] as List).map((e) => iVal(e)).toList()
        : <int>[];
    final hdr = display['hdr_types'] is List
        ? (display['hdr_types'] as List).map((e) => iVal(e)).toList()
        : <int>[];
    final inches = dVal(display['size_inches']);
    final xdpi = dVal(display['xdpi']);
    final ydpi = dVal(display['ydpi']);
    final density = iVal(display['density_dpi']);
    final logicalDensity = iVal(display['logical_density_dpi']);
    final maxLum = dVal(display['hdr_max_luminance']);
    final brightness = iVal(display['brightness_setting'], -1);
    final brightnessPct = iVal(display['brightness_percent'], -1);
    final brightnessText = brightnessPct >= 0
        ? '$brightness / 255（$brightnessPct%）'
        : '$brightness / 255';
    final displayRows = <Widget>[
      if (dispW > 0 && dispH > 0) InfoRow('分辨率', '$dispW×$dispH'),
      if (refreshHz > 0) InfoRow('当前刷新率', '${fmtHz(refreshHz)} Hz'),
      if (refreshMax > 0) InfoRow('最高刷新率', '$refreshMax Hz'),
      if (supported.isNotEmpty)
        InfoRow('支持刷新率', '${supported.join(' / ')} Hz'),
      if (inches > 0) InfoRow('屏幕尺寸', '${inches.toStringAsFixed(2)} 英寸'),
      if (xdpi > 0 && ydpi > 0)
        InfoRow(
          '像素密度',
          '${xdpi.toStringAsFixed(0)} × ${ydpi.toStringAsFixed(0)} ppi',
        ),
      if (density > 0) InfoRow('物理密度', '$density dpi'),
      if (logicalDensity > 0 && logicalDensity != density)
        InfoRow('逻辑密度', '$logicalDensity dpi'),
      if (hdr.isNotEmpty) InfoRow('HDR', hdr.map(hdrTypeLabel).join(' · ')),
      if (maxLum > 0) InfoRow('峰值亮度', '${maxLum.toStringAsFixed(0)} 尼特'),
      if (brightness >= 0) InfoRow('亮度设置', brightnessText),
    ];

    return PageScroll(
      behavior: behavior,
      controller: controller,
      children: [
        const SizedBox(height: 4),
        const SectionTitle('处理器'),
        InfoCard(children: cpuRows),
        if (cores.isNotEmpty) ...[
          const SectionTitle('CPU 核心频率'),
          MiuixCard(
            insideMargin: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: withDividers([
                for (final c in cores) _CoreFreqRow(core: c),
              ]),
            ),
          ),
        ],
        if (temps.isNotEmpty) ...[
          const SectionTitle('温度'),
          InfoCard(
            children: [
              for (final t in temps.take(4))
                InfoRow(
                  sVal(t['name']),
                  fmtTemp(dVal(t['temp_c'])),
                  valueColor: _tempColor(context, dVal(t['temp_c'])),
                ),
            ],
          ),
          if (temps.length > 4) ...[
            const SizedBox(height: 10),
            MiuixCard(
              insideMargin: EdgeInsets.zero,
              child: MiuixArrowPreference(
                title: '全部温度传感器',
                summary: '${temps.length} 个传感器 · 按温度从高到低',
                onClick: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => TempsPage(temps: temps)),
                ),
              ),
            ),
          ],
        ],
        if (gpuRows.isNotEmpty) ...[
          const SectionTitle('图形处理器'),
          InfoCard(children: gpuRows),
        ],
        const SectionTitle('内存'),
        UsageCard(
          headline: '${fmtKb(memUsed)} / ${fmtKb(memTotal)}',
          trailing: memTotal > 0
              ? '${(memUsed / memTotal * 100).round()}%'
              : null,
          progress: memTotal > 0 ? memUsed / memTotal : 0,
          rows: memRows,
        ),
        const SectionTitle('存储'),
        if (stoTotal > 0)
          UsageCard(
            headline: '${fmtKb(stoUsed)} / ${fmtKb(stoTotal)}',
            trailing: '${iVal(storageFirst['percent'])}%',
            progress: stoTotal > 0 ? stoUsed / stoTotal : 0,
            rows: [
              InfoRow('可用空间', fmtKb(stoAvail)),
              if (sVal(storageFirst['filesystem']).isNotEmpty)
                InfoRow(
                  '文件系统',
                  sVal(storageFirst['filesystem']),
                  mono: true,
                ),
              InfoRow(
                '挂载点',
                sVal(storageFirst['mount']).isEmpty
                    ? '/data'
                    : sVal(storageFirst['mount']),
                mono: true,
              ),
            ],
          ),
        if (storage.length > 1) ...[
          const SizedBox(height: 10),
          InfoCard(
            children: [
              for (final e in storage.skip(1))
                InfoRow(
                  sVal(e['mount']),
                  '${fmtKb(iVal(e['used_kb']))} / ${fmtKb(iVal(e['total_kb']))}',
                ),
            ],
          ),
        ],
        const SectionTitle('电池'),
        UsageCard(
          headline: level >= 0 ? '$level%' : '—',
          trailing: batteryStatusLabel(bStatus),
          progress: level >= 0 ? level / 100 : 0,
          accent: charging ? const Color(0xFF34A853) : null,
          rows: batteryRows,
        ),
        const SectionTitle('屏幕'),
        InfoCard(children: displayRows),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: MiuixText(
            '点按任意条目可复制其内容',
            style: theme.textStyles.footnote1,
            color: theme.colors.onSurfaceVariantSummary,
          ),
        ),
      ],
    );
  }
}

Color? _tempColor(BuildContext context, double c) {
  if (c >= 50) return MiuixTheme.of(context).colors.error;
  if (c >= 42) return const Color(0xFFFF8C1A);
  return null;
}

class _CoreFreqRow extends StatelessWidget {
  const _CoreFreqRow({required this.core});

  final Map<String, dynamic> core;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final id = iVal(core['id']);
    final online = core.containsKey('online') ? bVal(core['online']) : true;
    final cur = iVal(core['cur_khz']);
    final max = iVal(core['max_khz']);
    final ratio = max > 0 ? (cur / max).clamp(0.0, 1.0).toDouble() : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            child: MiuixText('CPU $id', style: ts.body2),
          ),
          Expanded(child: ProgressBar(value: ratio, height: 5)),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MiuixText(
                  online ? fmtGhz(cur) : '离线',
                  style: ts.footnote1,
                  fontWeight: FontWeight.w600,
                  color: online ? colors.onSurface : colors.onSurfaceVariantSummary,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                ),
                MiuixText(
                  '最高 ${fmtGhz(max)}',
                  style: ts.footnote2,
                  color: colors.onSurfaceVariantSummary,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
