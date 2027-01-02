import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';

/// Makes a snackbar host available to descendants (used for copy toasts).
class AppToastScope extends InheritedWidget {
  const AppToastScope({super.key, required this.snackbar, required super.child});

  final MiuixSnackbarHostState snackbar;

  static AppToastScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppToastScope>();

  @override
  bool updateShouldNotify(AppToastScope oldWidget) => snackbar != oldWidget.snackbar;
}

Future<void> copyWithToast(BuildContext context, String value) async {
  if (value.isEmpty) return;
  await Clipboard.setData(ClipboardData(text: value));
  HapticFeedback.selectionClick();
  AppToastScope.maybeOf(context)?.snackbar.showSnackbar('已复制');
}

/// Inserts horizontal dividers between rows.
List<Widget> withDividers(List<Widget> rows) {
  final out = <Widget>[];
  for (var i = 0; i < rows.length; i++) {
    if (i > 0) {
      out.add(
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: MiuixHorizontalDivider(),
        ),
      );
    }
    out.add(rows[i]);
  }
  return out;
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return MiuixSmallTitle(
      text,
      insideMargin: const EdgeInsets.fromLTRB(16, 18, 16, 8),
    );
  }
}

class InfoCard extends StatelessWidget {
  const InfoCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return MiuixCard(
      insideMargin: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: withDividers(children),
      ),
    );
  }
}

/// A label/value row: label on the left, right-aligned value on the right.
/// Tapping copies the raw value to the clipboard.
class InfoRow extends StatelessWidget {
  const InfoRow(
    this.title,
    this.value, {
    super.key,
    this.mono = false,
    this.copyValue,
    this.valueColor,
  });

  final String title;
  final String value;
  final bool mono;
  final String? copyValue;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final raw = copyValue ?? value;
    final canCopy = raw.isNotEmpty && raw != '—';
    final text = value.isEmpty ? '—' : value;
    final valueStyle = mono
        ? ts.footnote1.copyWith(fontFamily: 'monospace', height: 1.45)
        : ts.body2;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: canCopy ? () => copyWithToast(context, raw) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: MiuixText(
                title,
                style: ts.body2,
                color: colors.onSurfaceVariantSummary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 6,
              child: MiuixText(
                text,
                style: valueStyle,
                color: valueColor ?? colors.onSurface,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 6,
  });

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = MiuixTheme.of(context).colors;
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0).toDouble();
    final c = color ?? colors.primary;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
        return Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(height),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: w * v,
              height: height,
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Usage summary card: big headline + progress bar + info rows.
class UsageCard extends StatelessWidget {
  const UsageCard({
    super.key,
    required this.headline,
    this.trailing,
    required this.progress,
    this.rows = const <Widget>[],
    this.accent,
  });

  final String headline;
  final String? trailing;
  final double progress;
  final List<Widget> rows;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    return MiuixCard(
      insideMargin: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: MiuixText(
                        headline,
                        style: ts.title2,
                        fontWeight: FontWeight.w600,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (trailing != null && trailing!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, bottom: 3),
                        child: MiuixText(
                          trailing!,
                          style: ts.footnote1,
                          fontWeight: FontWeight.w600,
                          color: accent ?? colors.primary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                ProgressBar(value: progress, color: accent, height: 6),
              ],
            ),
          ),
          if (rows.isNotEmpty) ...[
            const MiuixHorizontalDivider(),
            ...withDividers(rows),
          ],
        ],
      ),
    );
  }
}

/// Compact stat tile used in the 2-column grid on the home tab.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    this.progress,
    this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final double? progress;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final color = accent ?? colors.primary;
    return SizedBox(
      height: 118,
      child: MiuixCard(
        insideMargin: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                MiuixIcon(icon: icon, size: 18, tint: color),
                const Spacer(),
                if (detail != null && detail!.isNotEmpty)
                  Flexible(
                    child: MiuixText(
                      detail!,
                      style: ts.footnote2,
                      color: colors.onSurfaceVariantSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                    ),
                  ),
              ],
            ),
            const Spacer(),
            MiuixText(
              value,
              style: ts.title4,
              fontWeight: FontWeight.w600,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 1),
            MiuixText(
              label,
              style: ts.footnote1,
              color: colors.onSurfaceVariantSummary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (progress != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: ProgressBar(value: progress!, color: color, height: 4),
              ),
          ],
        ),
      ),
    );
  }
}

/// Standard scrollable page body wired to a collapsing top app bar.
class PageScroll extends StatelessWidget {
  const PageScroll({
    super.key,
    required this.behavior,
    required this.controller,
    required this.children,
  });

  final MiuixExitUntilCollapsedScrollBehavior behavior;
  final ScrollController controller;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return MiuixScrollBehaviorListener(
      behavior: behavior,
      child: ListView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
        children: children,
      ),
    );
  }
}
