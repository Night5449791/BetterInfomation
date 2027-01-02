import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../bridge.dart';
import '../widgets.dart';

/// Shown when neither Root nor Shizuku access is available yet.
class SetupPage extends StatelessWidget {
  const SetupPage({
    super.key,
    required this.status,
    required this.behavior,
    required this.controller,
    required this.onRetry,
    required this.onRequestShizuku,
    required this.onOpenShizuku,
  });

  final PrivilegeStatus status;
  final MiuixExitUntilCollapsedScrollBehavior behavior;
  final ScrollController controller;
  final VoidCallback onRetry;
  final VoidCallback onRequestShizuku;
  final VoidCallback onOpenShizuku;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final ts = theme.textStyles;
    final colors = theme.colors;
    final shizuku = status.shizukuAvailable;
    final version = status.shizukuVersion > 0 ? ' v${status.shizukuVersion}' : '';

    return PageScroll(
      behavior: behavior,
      controller: controller,
      children: [
        const SizedBox(height: 6),
        MiuixCard(
          insideMargin: const EdgeInsets.fromLTRB(20, 24, 20, 22),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: MiuixIcon(
                    icon: Icons.admin_panel_settings_rounded,
                    size: 32,
                    tint: colors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              MiuixText(
                '需要 Root 或 Shizuku',
                style: ts.title3,
                fontWeight: FontWeight.w600,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              MiuixText(
                'BetterInfomation 不会以普通应用权限读取设备，只通过 KernelSU Root 或 Shizuku 的 shell 身份采集信息。',
                style: ts.body2,
                color: colors.onSurfaceVariantSummary,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SectionTitle('方式一 · Shizuku（免 Root）'),
        MiuixCard(
          insideMargin: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Step(number: '1', text: '安装并启动 Shizuku（无线调试或 Root 模式）'),
                    const _Step(number: '2', text: '点击下方“请求 Shizuku 授权”，在弹窗中允许'),
                    const _Step(number: '3', text: '授权完成后会自动开始读取设备信息'),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        MiuixIcon(
                          icon: shizuku
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 16,
                          tint: shizuku ? colors.primary : colors.onSurfaceVariantSummary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: MiuixText(
                            shizuku ? 'Shizuku 服务运行中$version' : '未检测到 Shizuku 服务',
                            style: ts.footnote1,
                            color: shizuku ? colors.primary : colors.onSurfaceVariantSummary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: MiuixHorizontalDivider(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: MiuixButton(
                        onPressed: (shizuku && !status.shizukuGranted) ? onRequestShizuku : null,
                        colors: MiuixButtonDefaults.buttonColorsPrimary(context),
                        child: MiuixText(
                          status.shizukuGranted ? '已授权' : '请求 Shizuku 授权',
                          style: ts.button,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    MiuixButton(
                      onPressed: onOpenShizuku,
                      child: MiuixText('打开 Shizuku', style: ts.button),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('方式二 · Root（KernelSU / Magisk / APatch）'),
        MiuixCard(
          insideMargin: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: MiuixText(
                  '在 Root 管理器中为 BetterInfomation 授予 Root 权限，然后点击重新检测。',
                  style: ts.body2,
                  color: colors.onSurfaceVariantSummary,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: MiuixHorizontalDivider(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: MiuixButton(
                    onPressed: onRetry,
                    child: MiuixText('重新检测', style: ts.button),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: MiuixText(
            '当前状态：${status.detail.isEmpty ? '未授权' : status.detail}',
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

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: MiuixText(
              number,
              style: ts.footnote2,
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: MiuixText(text, style: ts.body2)),
        ],
      ),
    );
  }
}
