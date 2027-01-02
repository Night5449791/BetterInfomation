import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../util.dart';
import '../widgets.dart';

/// All thermal zones sorted from hottest to coldest.
class TempsPage extends StatelessWidget {
  const TempsPage({super.key, required this.temps});

  final List<Map<String, dynamic>> temps;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    return MiuixScaffold(
      topBar: MiuixSmallTopAppBar(
        title: '温度传感器',
        subtitle: '${temps.length} 个',
        navigationIcon: MiuixIconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: MiuixIcon(icon: Icons.arrow_back_rounded, size: 24),
        ),
      ),
      content: (padding) => Padding(
        padding: padding,
        child: temps.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MiuixText(
                        '没有读取到温度传感器',
                        style: ts.body2,
                        color: colors.onSurfaceVariantSummary,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      MiuixText(
                        'Shizuku（shell）身份通常无法读取 thermal_zone，授予 Root 后可查看。',
                        style: ts.footnote1,
                        color: colors.onSurfaceVariantSummary,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                itemCount: temps.length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _TempCard(zone: temps[i]),
                ),
              ),
      ),
    );
  }
}

class _TempCard extends StatelessWidget {
  const _TempCard({required this.zone});

  final Map<String, dynamic> zone;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final name = sVal(zone['name']);
    final c = dVal(zone['temp_c']);
    final color = c >= 50
        ? colors.error
        : (c >= 42 ? const Color(0xFFFF8C1A) : colors.primary);
    final ratio = ((c + 10) / 90).clamp(0.0, 1.0).toDouble();
    return MiuixCard(
      insideMargin: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: MiuixText(
                  name.isEmpty ? '未知传感器' : name,
                  style: ts.body2,
                  fontWeight: FontWeight.w500,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              MiuixText(
                fmtTemp(c),
                style: ts.body1,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ProgressBar(value: ratio, color: color, height: 4),
        ],
      ),
    );
  }
}
