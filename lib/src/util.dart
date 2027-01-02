String sVal(dynamic v) {
  if (v == null) return '';
  if (v is String) return v;
  if (v is bool) return v ? 'true' : 'false';
  return v.toString();
}

int iVal(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

double dVal(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

bool bVal(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return false;
}

Map<String, dynamic> mapOf(dynamic v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry(k.toString(), val));
  }
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> listOfMaps(dynamic v) {
  if (v is List) {
    return v
        .whereType<Map>()
        .map((e) => e.map((k, val) => MapEntry(k.toString(), val)))
        .toList();
  }
  return const <Map<String, dynamic>>[];
}

String firstNonEmpty(List<String> values) {
  for (final v in values) {
    if (v.isNotEmpty) return v;
  }
  return '';
}

String fmtKb(num? kb) {
  if (kb == null || kb <= 0) return '—';
  final v = kb.toDouble();
  if (v >= 1024 * 1024) return '${(v / 1024 / 1024).toStringAsFixed(1)} GB';
  if (v >= 1024) return '${(v / 1024).toStringAsFixed(0)} MB';
  return '${v.toStringAsFixed(0)} KB';
}

String fmtGhz(num khz) {
  if (khz <= 0) return '—';
  if (khz >= 1000000) return '${(khz / 1000000).toStringAsFixed(2)} GHz';
  return '${(khz / 1000).toStringAsFixed(0)} MHz';
}

String fmtBytes(num? bytes) {
  if (bytes == null || bytes <= 0) return '—';
  final v = bytes.toDouble();
  if (v >= 1024 * 1024 * 1024) {
    return '${(v / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }
  if (v >= 1024 * 1024) return '${(v / 1024 / 1024).toStringAsFixed(1)} MB';
  if (v >= 1024) return '${(v / 1024).toStringAsFixed(1)} KB';
  return '${v.toStringAsFixed(0)} B';
}

String fmtFreqHz(num? hz) {
  if (hz == null || hz <= 0) return '—';
  final v = hz.toDouble();
  if (v >= 1e9) return '${(v / 1e9).toStringAsFixed(2)} GHz';
  if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(0)} MHz';
  if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(0)} kHz';
  return '${v.toStringAsFixed(0)} Hz';
}

String fmtMa(num v) {
  if (v == v.roundToDouble()) return '${v.round()} mA';
  return '${v.toStringAsFixed(1)} mA';
}

String fmtUptime(int seconds) {
  if (seconds <= 0) return '—';
  final d = seconds ~/ 86400;
  final h = (seconds % 86400) ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (d > 0) return '$d 天 $h 小时';
  if (h > 0) return '$h 小时 $m 分';
  return '$m 分钟';
}

String fmtTemp(num c) => '${c.toStringAsFixed(1)} °C';

String fmtDateTime(int seconds) {
  if (seconds <= 0) return '—';
  final dt = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
}

String fmtHz(num hz) {
  if (hz <= 0) return '—';
  if ((hz - hz.round()).abs() < 0.05) return hz.round().toString();
  return hz.toStringAsFixed(1);
}

String batteryStatusLabel(String status) {
  switch (status.toLowerCase()) {
    case 'charging':
      return '充电中';
    case 'discharging':
      return '放电中';
    case 'full':
      return '已充满';
    case 'not charging':
      return '未充电';
    case 'unknown':
      return '未知';
    default:
      return status.isEmpty ? '—' : status;
  }
}

String batteryHealthLabel(String health) {
  switch (health.toLowerCase()) {
    case 'good':
      return '良好';
    case 'overheat':
      return '过热';
    case 'dead':
      return '损坏';
    case 'over voltage':
      return '过压';
    case 'failure':
      return '故障';
    case 'cold':
      return '过冷';
    case 'unknown':
      return '未知';
    default:
      return health.isEmpty ? '—' : health;
  }
}

String selinuxLabel(String v) {
  switch (v.toLowerCase()) {
    case 'enforcing':
      return '强制模式（Enforcing）';
    case 'permissive':
      return '宽容模式（Permissive）';
    case 'disabled':
      return '已禁用（Disabled）';
    default:
      return v.isEmpty ? '—' : v;
  }
}

String verifiedBootLabel(String v) {
  switch (v.toLowerCase()) {
    case 'green':
      return 'Green · 验证通过';
    case 'orange':
      return 'Orange · 已解锁 / 自定义';
    case 'yellow':
      return 'Yellow · 已锁定并自定义';
    case 'red':
      return 'Red · 验证失败';
    default:
      return v.isEmpty ? '—' : v;
  }
}

String deviceStateLabel(String v) {
  switch (v.toLowerCase()) {
    case 'locked':
      return 'locked · 已锁定';
    case 'unlocked':
      return 'unlocked · 已解锁';
    case '1':
      return 'locked · 已锁定';
    case '0':
      return 'unlocked · 已解锁';
    default:
      return v.isEmpty ? '—' : v;
  }
}

String wifiStandardLabel(String v) {
  switch (v.toLowerCase()) {
    case '11be':
      return 'Wi-Fi 7（802.11be）';
    case '11ax':
      return 'Wi-Fi 6（802.11ax）';
    case '11ac':
      return 'Wi-Fi 5（802.11ac）';
    case '11n':
      return 'Wi-Fi 4（802.11n）';
    case '11a':
      return '802.11a';
    case '11b':
      return '802.11b';
    case '11g':
      return '802.11g';
    default:
      return v.isEmpty ? '—' : v;
  }
}

String wifiSecurityLabel(int type) {
  switch (type) {
    case 0:
      return '开放网络（Open）';
    case 1:
      return 'WEP';
    case 2:
      return 'WPA / WPA2（PSK）';
    case 3:
      return 'WPA / WPA2（EAP）';
    case 4:
      return 'WPA3（SAE）';
    case 5:
      return 'WPA3（OWE）';
    case 6:
      return 'WPA3（EAP）';
    case 7:
      return 'WPA3（SAE，过渡模式）';
    case 8:
      return 'WPA3（OWE，过渡模式）';
    default:
      return '类型 $type';
  }
}

String wifiBand(int freqMhz) {
  if (freqMhz < 3000) return '2.4 GHz';
  if (freqMhz < 5925) return '5 GHz';
  return '6 GHz';
}

int wifiChannel(int freqMhz) {
  if (freqMhz >= 2412 && freqMhz <= 2484) {
    return freqMhz == 2484 ? 14 : (freqMhz - 2407) ~/ 5;
  }
  if (freqMhz >= 4900 && freqMhz < 5925) return (freqMhz - 5000) ~/ 5;
  if (freqMhz >= 5925) return (freqMhz - 5950) ~/ 5;
  return 0;
}

String rssiQuality(int rssi) {
  if (rssi >= -50) return '极佳';
  if (rssi >= -60) return '很好';
  if (rssi >= -70) return '良好';
  if (rssi >= -80) return '一般';
  return '较弱';
}

String hdrTypeLabel(int t) {
  switch (t) {
    case 1:
      return 'Dolby Vision';
    case 2:
      return 'HDR10';
    case 3:
      return 'HLG';
    case 4:
      return 'HDR10+';
    default:
      return 'HDR$t';
  }
}

String networkTypeLabel(String v) {
  switch (v.toUpperCase()) {
    case 'LTE':
      return 'LTE（4G）';
    case 'NR':
      return 'NR（5G）';
    case 'HSPAP':
    case 'HSPA+':
    case 'HSPA':
    case 'HSDPA':
    case 'HSUPA':
    case 'UMTS':
      return '$v（3G）';
    case 'EDGE':
    case 'GPRS':
    case 'GSM':
      return '$v（2G）';
    case 'UNKNOWN':
      return '未知';
    default:
      return v.isEmpty ? '—' : v;
  }
}

String sensorLabel(String type) {
  var key = type;
  const prefix = 'android.sensor.';
  if (key.startsWith(prefix)) key = key.substring(prefix.length);
  const names = <String, String>{
    'accelerometer': '加速度计',
    'magnetic_field': '磁场传感器',
    'orientation': '方向传感器',
    'gyroscope': '陀螺仪',
    'light': '光线传感器',
    'pressure': '气压计',
    'proximity': '距离传感器',
    'gravity': '重力传感器',
    'linear_acceleration': '线性加速度计',
    'rotation_vector': '旋转矢量传感器',
    'relative_humidity': '相对湿度传感器',
    'ambient_temperature': '环境温度传感器',
    'step_detector': '计步检测器',
    'step_counter': '计步器',
    'significant_motion': '显著运动检测',
    'step_trainer': '步数训练器',
    'game_rotation_vector': '游戏旋转矢量传感器',
    'geomagnetic_rotation_vector': '地磁旋转矢量传感器',
    'pose_6dof': '6DoF 姿态传感器',
    'stationary_detect': '静止检测',
    'motion_detect': '运动检测',
    'heart_rate': '心率传感器',
    'hinge_angle': '铰链角度传感器',
    'heading': '航向传感器',
    'rgbc': 'RGBC 颜色传感器',
    'sar': 'SAR 传感器',
    'wrist_tilt': '手腕倾斜传感器',
    'device_orientation': '设备方向传感器',
    'low_latency_offbody_detect': '低延迟离体检测',
  };
  final zh = names[key];
  if (zh != null) return zh;
  return key.replaceAll('_', ' ');
}
