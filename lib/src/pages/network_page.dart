import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../shell.dart';
import '../util.dart';
import '../widgets.dart';

class NetworkPage extends StatelessWidget {
  const NetworkPage({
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
    final net = rep.network;

    final enabled = bVal(net['wifi_enabled']);
    final connected = bVal(net['wifi_connected']);
    final ssid = sVal(net['wifi_ssid']);
    final bssid = sVal(net['wifi_bssid']);
    final mac = sVal(net['wifi_mac']);
    final rssi = net['wifi_rssi'] == null ? null : iVal(net['wifi_rssi']);
    final linkSpeed =
        net['wifi_link_speed'] == null ? null : iVal(net['wifi_link_speed']);
    final txSpeed =
        net['wifi_tx_speed'] == null ? null : iVal(net['wifi_tx_speed']);
    final rxSpeed =
        net['wifi_rx_speed'] == null ? null : iVal(net['wifi_rx_speed']);
    final freq = net['wifi_freq'] == null ? null : iVal(net['wifi_freq']);
    final standard = sVal(net['wifi_standard']);
    final security =
        net['wifi_security'] == null ? null : iVal(net['wifi_security']);
    final gateway = sVal(net['gateway']);

    final wifiRows = <Widget>[
      InfoRow(
        'Wi-Fi 状态',
        !enabled ? '已关闭' : (connected ? '已连接' : '已开启，未连接'),
      ),
      if (connected) ...[
        InfoRow('网络名称', ssid),
        if (bssid.isNotEmpty) InfoRow('BSSID', bssid, mono: true),
        if (mac.isNotEmpty) InfoRow('本机 MAC', mac, mono: true),
        if (gateway.isNotEmpty) InfoRow('默认网关', gateway, mono: true),
        if (rssi != null)
          InfoRow('信号强度', '$rssi dBm · ${rssiQuality(rssi)}'),
        if (freq != null)
          InfoRow(
            '频率与信道',
            '$freq MHz · ${wifiBand(freq)} · 信道 ${wifiChannel(freq)}',
          ),
        if (standard.isNotEmpty)
          InfoRow('Wi-Fi 标准', wifiStandardLabel(standard)),
        if (security != null)
          InfoRow('安全类型', wifiSecurityLabel(security)),
        if (linkSpeed != null) InfoRow('链接速度', '$linkSpeed Mbps'),
        if (txSpeed != null || rxSpeed != null)
          InfoRow(
            '收发速率',
            '${txSpeed ?? '—'} / ${rxSpeed ?? '—'} Mbps',
          ),
      ],
    ];

    final rawOperator = sVal(net['operator']);
    final simOp = sVal(net['sim_operator']);
    final op = rawOperator.isNotEmpty ? rawOperator : simOp;
    final simState = sVal(net['sim_state']);
    final netType = sVal(net['network_type']);
    final mobileRows = <Widget>[
      InfoRow('运营商', op),
      if (simOp.isNotEmpty && simOp != op) InfoRow('SIM 运营商', simOp),
      if (simState.isNotEmpty)
        InfoRow(
          'SIM 状态',
          simState == 'LOADED' ? '已加载（LOADED）' : simState,
        ),
      if (netType.isNotEmpty) InfoRow('网络类型', networkTypeLabel(netType)),
    ];

    final hostname = sVal(net['hostname']);
    final otherRows = <Widget>[
      if (hostname.isNotEmpty) InfoRow('主机名', hostname, mono: true),
      InfoRow('蓝牙', bVal(net['bluetooth_on']) ? '已开启' : '已关闭'),
      InfoRow('飞行模式', bVal(net['airplane_mode']) ? '已开启' : '已关闭'),
    ];

    final ifaces = listOfMaps(net['interfaces']);

    return PageScroll(
      behavior: behavior,
      controller: controller,
      children: [
        const SizedBox(height: 4),
        const SectionTitle('Wi-Fi'),
        InfoCard(children: wifiRows),
        const SectionTitle('移动网络'),
        InfoCard(children: mobileRows),
        if (ifaces.isNotEmpty) ...[
          const SectionTitle('网络接口'),
          MiuixCard(
            insideMargin: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: withDividers([
                for (final it in ifaces) _IfaceRow(iface: it),
              ]),
            ),
          ),
        ],
        const SectionTitle('其他'),
        InfoCard(children: otherRows),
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

class _IfaceRow extends StatelessWidget {
  const _IfaceRow({required this.iface});

  final Map<String, dynamic> iface;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final name = sVal(iface['name']);
    final mac = sVal(iface['mac']);
    final up = bVal(iface['up']);
    final addrs = iface['addrs'] is List
        ? (iface['addrs'] as List).map((e) => sVal(e)).toList()
        : <String>[];
    final showMac = mac.isNotEmpty && mac != '00:00:00:00:00:00';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: up ? const Color(0xFF34A853) : colors.outline,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              MiuixText(name, style: ts.body1, fontWeight: FontWeight.w600),
              const SizedBox(width: 8),
              MiuixText(
                up ? '已启用' : '未启用',
                style: ts.footnote2,
                color: colors.onSurfaceVariantSummary,
              ),
              const Spacer(),
              if (showMac)
                MiuixText(
                  mac,
                  style: ts.footnote2.copyWith(fontFamily: 'monospace'),
                  color: colors.onSurfaceVariantSummary,
                ),
            ],
          ),
          for (final a in addrs)
            Padding(
              padding: const EdgeInsets.only(top: 5, left: 16),
              child: MiuixText(
                a,
                style: ts.footnote1.copyWith(fontFamily: 'monospace'),
                color: colors.onSurface,
              ),
            ),
          if (addrs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5, left: 16),
              child: MiuixText(
                '没有可用地址',
                style: ts.footnote1,
                color: colors.onSurfaceVariantSummary,
              ),
            ),
        ],
      ),
    );
  }
}
