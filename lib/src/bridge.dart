import 'dart:convert';

import 'package:flutter/services.dart';

class PrivilegeStatus {
  const PrivilegeStatus({
    required this.mode,
    required this.root,
    required this.shizukuAvailable,
    required this.shizukuGranted,
    required this.shizukuVersion,
    required this.detail,
    required this.uid,
  });

  final String mode;
  final bool root;
  final bool shizukuAvailable;
  final bool shizukuGranted;
  final int shizukuVersion;
  final String detail;
  final int uid;

  bool get hasPrivilege => mode == 'root' || mode == 'shizuku';

  factory PrivilegeStatus.fromMap(Map<Object?, Object?> map) => PrivilegeStatus(
        mode: (map['mode'] as String?) ?? 'none',
        root: (map['root'] as bool?) ?? false,
        shizukuAvailable: (map['shizukuAvailable'] as bool?) ?? false,
        shizukuGranted: (map['shizukuGranted'] as bool?) ?? false,
        shizukuVersion: (map['shizukuVersion'] as num?)?.toInt() ?? 0,
        detail: (map['detail'] as String?) ?? '',
        uid: (map['uid'] as num?)?.toInt() ?? 0,
      );

  static const empty = PrivilegeStatus(
    mode: 'none',
    root: false,
    shizukuAvailable: false,
    shizukuGranted: false,
    shizukuVersion: 0,
    detail: '',
    uid: 0,
  );
}

class Bridge {
  static const _channel = MethodChannel('com.night5449791.betterinfomation/priv');

  Future<PrivilegeStatus> status({bool refresh = false}) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'status',
      {'refresh': refresh},
    );
    return raw == null ? PrivilegeStatus.empty : PrivilegeStatus.fromMap(raw);
  }

  Future<bool> requestShizuku() async {
    return await _channel.invokeMethod<bool>('requestShizuku') ?? false;
  }

  Future<bool> openShizuku() async {
    return await _channel.invokeMethod<bool>('openShizuku') ?? false;
  }

  Future<String> readJson() async {
    return await _channel.invokeMethod<String>('read') ?? '{}';
  }

  /// Saves a UTF-8 label (stored as hex, max 128 bytes) through the privileged binary.
  Future<void> setLabel(String label) async {
    final hex = utf8
        .encode(label)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final res = await _channel.invokeMethod<String>('setLabel', {'hex': hex});
    final decoded = decodeInfo(res ?? '{}');
    if (decoded['ok'] == false) {
      throw Exception(decoded['error']?.toString() ?? '保存失败');
    }
  }

  void setPrivilegeListener(void Function(PrivilegeStatus) onChanged) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'privilegeChanged' && call.arguments is Map) {
        onChanged(
          PrivilegeStatus.fromMap(call.arguments as Map<Object?, Object?>),
        );
      }
      return null;
    });
  }
}

Map<String, dynamic> decodeInfo(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return decoded;
  } catch (_) {}
  return <String, dynamic>{};
}
