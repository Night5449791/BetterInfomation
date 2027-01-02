import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../shell.dart';
import '../util.dart';
import '../widgets.dart';

class DevicePage extends StatelessWidget {
  const DevicePage({super.key, required this.behavior, required this.controller});

  final MiuixExitUntilCollapsedScrollBehavior behavior;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final rep = ShellScope.of(context).report;
    final d = rep.device;

    final brand = sVal(d['brand']);
    final man = sVal(d['manufacturer']);
    final model = sVal(d['model']);
    final market = sVal(d['market_name']);
    final device = sVal(d['device']);
    final product = sVal(d['product']);
    final board = sVal(d['board']);
    final hardware = sVal(d['hardware']);
    final serial = sVal(d['serial']);

    final identityRows = <Widget>[
      InfoRow('品牌', brand),
      if (man.isNotEmpty && man.toLowerCase() != brand.toLowerCase())
        InfoRow('制造商', man),
      InfoRow('型号', model),
      if (market.isNotEmpty && market != model) InfoRow('市场名称', market),
      if (device.isNotEmpty) InfoRow('设备代号', device),
      if (product.isNotEmpty && product != device) InfoRow('产品名称', product),
      if (board.isNotEmpty) InfoRow('主板', board),
      if (hardware.isNotEmpty) InfoRow('平台硬件', hardware),
      if (serial.isNotEmpty) InfoRow('序列号', serial, mono: true),
    ];

    final android = sVal(d['android']);
    final sdk = sVal(d['sdk']);
    final oem = sVal(d['oem_name']);
    final buildId = sVal(d['build_id']);
    final displayId = sVal(d['display_id']);
    final incremental = sVal(d['incremental']);
    final buildUtc = iVal(d['build_date_utc']);
    final buildDate = sVal(d['build_date']);

    final systemRows = <Widget>[
      InfoRow('系统版本', android.isEmpty ? '' : 'Android $android'),
      if (oem.isNotEmpty) InfoRow('定制系统', oem),
      if (sdk.isNotEmpty) InfoRow('API 级别', sdk),
      InfoRow('安全补丁', sVal(d['security_patch'])),
      InfoRow('构建编号', buildId),
      if (displayId.isNotEmpty && displayId != buildId)
        InfoRow('显示版本', displayId),
      if (incremental.isNotEmpty) InfoRow('增量版本', incremental),
      if (sVal(d['build_type']).isNotEmpty)
        InfoRow('构建类型', sVal(d['build_type'])),
      if (sVal(d['build_tags']).isNotEmpty)
        InfoRow('构建标签', sVal(d['build_tags'])),
      if (buildUtc > 0)
        InfoRow('构建时间', fmtDateTime(buildUtc))
      else if (buildDate.isNotEmpty)
        InfoRow('构建时间', buildDate),
      if (sVal(d['fingerprint']).isNotEmpty)
        InfoRow('指纹', sVal(d['fingerprint']), mono: true),
      if (sVal(d['bootloader']).isNotEmpty)
        InfoRow('Bootloader', sVal(d['bootloader'])),
      if (sVal(d['baseband']).isNotEmpty)
        InfoRow('基带版本', sVal(d['baseband'])),
      if (sVal(d['locale']).isNotEmpty)
        InfoRow('语言 / 地区', sVal(d['locale'])),
      if (sVal(d['timezone']).isNotEmpty)
        InfoRow('时区', sVal(d['timezone'])),
    ];

    final kernelRelease = sVal(d['kernel_release']);
    final kernelVersion = sVal(d['kernel_version']);
    final kernelArch = sVal(d['kernel_arch']);
    final kernelFull = sVal(d['kernel_full']);
    final cryptoState = sVal(d['crypto_state']);
    final cryptoType = sVal(d['crypto_type']);
    final pageSize = iVal(d['page_size']);
    final abiList = sVal(d['abi_list']);

    final securityRows = <Widget>[
      if (kernelRelease.isNotEmpty)
        InfoRow('内核版本', kernelRelease, mono: true),
      if (kernelArch.isNotEmpty) InfoRow('内核架构', kernelArch),
      if (kernelVersion.isNotEmpty)
        InfoRow('内核编译', kernelVersion, mono: true),
      if (kernelFull.isNotEmpty) InfoRow('uname -a', kernelFull, mono: true),
      if (sVal(d['selinux']).isNotEmpty)
        InfoRow('SELinux', selinuxLabel(sVal(d['selinux']))),
      if (sVal(d['verified_boot']).isNotEmpty)
        InfoRow('启动验证', verifiedBootLabel(sVal(d['verified_boot']))),
      if (sVal(d['device_state']).isNotEmpty)
        InfoRow('Bootloader 状态', deviceStateLabel(sVal(d['device_state']))),
      if (sVal(d['treble']).isNotEmpty)
        InfoRow('Project Treble', bVal(d['treble']) ? '支持' : '不支持'),
      if (sVal(d['ab_update']).isNotEmpty)
        InfoRow('无缝更新（A/B）', bVal(d['ab_update']) ? '支持' : '不支持'),
      if (sVal(d['dynamic_partitions']).isNotEmpty)
        InfoRow('动态分区', bVal(d['dynamic_partitions']) ? '支持' : '不支持'),
      if (cryptoState.isNotEmpty || cryptoType.isNotEmpty)
        InfoRow(
          '磁盘加密',
          [cryptoState, cryptoType].where((e) => e.isNotEmpty).join(' · '),
        ),
      if (pageSize > 0) InfoRow('内存页大小', '$pageSize 字节'),
      if (sVal(d['debuggable']).isNotEmpty)
        InfoRow('可调试构建', bVal(d['debuggable']) ? '是' : '否'),
      if (iVal(d['uptime_seconds']) > 0)
        InfoRow('运行时间', fmtUptime(iVal(d['uptime_seconds']))),
      if (iVal(d['boot_time']) > 0)
        InfoRow('启动时间', fmtDateTime(iVal(d['boot_time']))),
      if (abiList.isNotEmpty)
        InfoRow('支持的 ABI', abiList.replaceAll(',', ' · ')),
    ];

    return PageScroll(
      behavior: behavior,
      controller: controller,
      children: [
        const SizedBox(height: 4),
        const SectionTitle('外观与身份'),
        InfoCard(children: identityRows),
        const SectionTitle('系统版本'),
        InfoCard(children: systemRows),
        const SectionTitle('内核与安全'),
        InfoCard(children: securityRows),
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
