import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../util.dart';

class SensorsPage extends StatelessWidget {
  const SensorsPage({super.key, required this.sensors});

  final List<Map<String, dynamic>> sensors;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    return MiuixScaffold(
      topBar: MiuixSmallTopAppBar(
        title: '传感器',
        subtitle: '${sensors.length} 个',
        navigationIcon: MiuixIconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: MiuixIcon(icon: Icons.arrow_back_rounded, size: 24),
        ),
      ),
      content: (padding) => Padding(
        padding: padding,
        child: sensors.isEmpty
            ? Center(
                child: MiuixText(
                  '没有读取到传感器',
                  style: ts.body2,
                  color: colors.onSurfaceVariantSummary,
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                itemCount: sensors.length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SensorCard(sensor: sensors[i]),
                ),
              ),
      ),
    );
  }
}

class _SensorCard extends StatelessWidget {
  const _SensorCard({required this.sensor});

  final Map<String, dynamic> sensor;

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final type = sVal(sensor['type']);
    final name = sVal(sensor['name']);
    final vendor = sVal(sensor['vendor']);
    final version = sVal(sensor['version']);
    final wakeup = bVal(sensor['wakeup']);
    final rate = dVal(sensor['max_rate_hz']);
    final rateText = rate > 0
        ? '${rate >= 100 ? rate.toStringAsFixed(0) : rate.toStringAsFixed(1)} Hz'
        : '—';
    return MiuixCard(
      insideMargin: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: MiuixIcon(
                icon: _sensorIcon(type),
                size: 18,
                tint: colors.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: MiuixText(
                        sensorLabel(type),
                        style: ts.body1,
                        fontWeight: FontWeight.w500,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (wakeup)
                      Container(
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: MiuixText(
                          'WakeUp',
                          style: ts.footnote2,
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                MiuixText(name, style: ts.footnote1, color: colors.onSurface),
                const SizedBox(height: 2),
                MiuixText(
                  type.isEmpty ? '—' : type,
                  style: ts.footnote2.copyWith(fontFamily: 'monospace'),
                  color: colors.onSurfaceVariantSummary,
                ),
                const SizedBox(height: 4),
                MiuixText(
                  '${vendor.isEmpty ? '未知厂商' : vendor}'
                  '${version.isNotEmpty ? ' · v$version' : ''} · 最高 $rateText',
                  style: ts.footnote1,
                  color: colors.onSurfaceVariantSummary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _sensorIcon(String type) {
  var key = type;
  const prefix = 'android.sensor.';
  if (key.startsWith(prefix)) key = key.substring(prefix.length);
  switch (key) {
    case 'light':
    case 'rgbc':
      return Icons.light_mode_rounded;
    case 'proximity':
      return Icons.sensors_rounded;
    case 'accelerometer':
    case 'gravity':
    case 'linear_acceleration':
      return Icons.vibration_rounded;
    case 'gyroscope':
    case 'rotation_vector':
    case 'game_rotation_vector':
    case 'geomagnetic_rotation_vector':
      return Icons.threesixty;
    case 'magnetic_field':
    case 'orientation':
    case 'heading':
      return Icons.explore_rounded;
    case 'pressure':
      return Icons.compress_rounded;
    case 'step_counter':
    case 'step_detector':
    case 'significant_motion':
      return Icons.directions_walk_rounded;
    case 'heart_rate':
      return Icons.favorite_rounded;
    case 'ambient_temperature':
    case 'relative_humidity':
      return Icons.thermostat_rounded;
    default:
      return Icons.track_changes_rounded;
  }
}
