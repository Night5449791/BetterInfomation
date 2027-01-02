import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../bridge.dart';
import '../shell.dart';
import '../util.dart';
import '../widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.behavior, required this.controller});

  final MiuixExitUntilCollapsedScrollBehavior behavior;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final scope = ShellScope.of(context);
    final rep = scope.report;
    final d = rep.device;
    final b = rep.battery;
    final mem = rep.memory;
    final cpu = rep.cpu;
    final disp = rep.display;
    final storage = rep.storage.isNotEmpty
        ? rep.storage.first
        : const <String, dynamic>{};

    final level = iVal(b['level'], -1);
    final bStatus = sVal(b['status']);
    final charging = bStatus == 'Charging';
    final memTotal = iVal(mem['total_kb']);
    final memUsed = iVal(mem['used_kb']);
    final memPct = memTotal > 0 ? memUsed / memTotal : 0.0;
    final stoTotal = iVal(storage['total_kb']);
    final stoUsed = iVal(storage['used_kb']);
    final stoPct = stoTotal > 0 ? stoUsed / stoTotal : 0.0;
    final cores = iVal(cpu['cores']);
    var maxKhz = 0;
    for (final c in listOfMaps(cpu['clusters'])) {
      final m = iVal(c['max_khz']);
      if (m > maxKhz) maxKhz = m;
    }
    final refresh = dVal(disp['refresh_max']) > 0
        ? dVal(disp['refresh_max'])
        : dVal(disp['refresh_hz']);
    final width = iVal(disp['width']);
    final height = iVal(disp['height']);

    final android = sVal(d['android']);
    final oem = sVal(d['oem_name']);
    final osParts = <String>[];
    if (android.isNotEmpty) osParts.add('Android $android');
    if (oem.isNotEmpty) osParts.add(oem);
    final soc = firstNonEmpty([sVal(cpu['soc_model']), sVal(d['hardware'])]);
    final socMan = sVal(cpu['soc_manufacturer']);

    return PageScroll(
      behavior: behavior,
      controller: controller,
      children: [
        const SizedBox(height: 4),
        _HeroCard(status: scope.status, summary: rep.deviceName),
        const SectionTitle('实时状态'),
        Row(
          children: [
            Expanded(
              child: StatCard(
                icon: charging
                    ? Icons.battery_charging_full_rounded
                    : Icons.battery_5_bar_rounded,
                label: '电池',
                value: level >= 0 ? '$level%' : '—',
                detail: batteryStatusLabel(bStatus),
                progress: level >= 0 ? level / 100 : null,
                accent: charging ? const Color(0xFF34A853) : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                icon: Icons.memory_rounded,
                label: '运行内存',
                value: '${fmtKb(memUsed)} / ${fmtKb(memTotal)}',
                detail: memTotal > 0 ? '${(memPct * 100).round()}%' : null,
                progress: memTotal > 0 ? memPct : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: StatCard(
                icon: Icons.storage_rounded,
                label: '存储空间',
                value: '${fmtKb(stoUsed)} / ${fmtKb(stoTotal)}',
                detail: stoTotal > 0 ? '${(stoPct * 100).round()}%' : null,
                progress: stoTotal > 0 ? stoPct : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                icon: Icons.speed_rounded,
                label: '处理器',
                value: cores > 0 ? '$cores 核' : '—',
                detail: maxKhz > 0 ? '最高 ${fmtGhz(maxKhz)}' : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: StatCard(
                icon: Icons.aspect_ratio_rounded,
                label: '屏幕',
                value: width > 0 && height > 0 ? '$width×$height' : '—',
                detail: refresh > 0 ? '${fmtHz(refresh)} Hz' : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                icon: Icons.schedule_rounded,
                label: '运行时间',
                value: fmtUptime(iVal(d['uptime_seconds'])),
                detail: '已开机',
              ),
            ),
          ],
        ),
        const SectionTitle('设备概览'),
        InfoCard(
          children: [
            InfoRow('设备型号', rep.deviceName),
            if (osParts.isNotEmpty) InfoRow('系统版本', osParts.join(' · ')),
            if (sVal(d['security_patch']).isNotEmpty)
              InfoRow('安全补丁', sVal(d['security_patch'])),
            if (soc.isNotEmpty)
              InfoRow('处理器', socMan.isNotEmpty ? '$soc · $socMan' : soc),
            if (sVal(d['kernel_release']).isNotEmpty)
              InfoRow('内核版本', sVal(d['kernel_release']), mono: true),
            InfoRow(
              '设备标签',
              rep.label.isEmpty ? '未设置' : rep.label,
              copyValue: rep.label,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: MiuixText(
            '点按任意条目可复制其内容 · 右上角可重新读取',
            style: theme.textStyles.footnote1,
            color: theme.colors.onSurfaceVariantSummary,
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.status, required this.summary});

  final PrivilegeStatus status;
  final String summary;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final isRoot = status.mode == 'root';
    final isShizuku = status.mode == 'shizuku';
    final Color bg;
    final Color fg;
    if (isRoot) {
      bg = dark ? const Color(0xFF17351F) : const Color(0xFFDFFAE4);
      fg = dark ? const Color(0xFFB7F0C0) : const Color(0xFF14532D);
    } else if (isShizuku) {
      bg = dark ? const Color(0xFF14293D) : const Color(0xFFDFF0FF);
      fg = dark ? const Color(0xFFB8DCFF) : const Color(0xFF0C4A6E);
    } else {
      bg = dark ? const Color(0xFF3A1512) : const Color(0xFFFFE7E5);
      fg = dark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E);
    }
    final title = isRoot
        ? 'Root 权限已就绪'
        : isShizuku
            ? 'Shizuku 权限已就绪'
            : '尚未获得读取权限';
    final subtitle = isRoot
        ? '通过 KernelSU / root shell 读取 · uid 0'
        : isShizuku
            ? '通过 Shizuku shell 读取 · uid 2000'
            : '需要 Root 或 Shizuku 才能读取设备信息';
    final icon = isRoot
        ? Icons.verified_user_rounded
        : isShizuku
            ? Icons.terminal_rounded
            : Icons.gpp_maybe_rounded;
    return MiuixCard(
      insideMargin: EdgeInsets.zero,
      colors: MiuixCardColors(color: bg, contentColor: fg),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: fg.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: MiuixIcon(icon: icon, size: 24, tint: fg),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MiuixText(
                    title,
                    style: theme.textStyles.title4,
                    fontWeight: FontWeight.w600,
                    color: fg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  MiuixText(
                    subtitle,
                    style: theme.textStyles.footnote1,
                    color: fg.withValues(alpha: 0.82),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  MiuixText(
                    summary,
                    style: theme.textStyles.footnote2,
                    color: fg.withValues(alpha: 0.70),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
