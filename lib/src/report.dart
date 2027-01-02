import 'util.dart';

/// Typed accessors for the JSON produced by the Rust `betterinfo` binary (schema v3).
class Report {
  Report(this.raw);

  final Map<String, dynamic> raw;

  Map<String, dynamic> sec(String key) => mapOf(raw[key]);
  List<Map<String, dynamic>> list(String key) => listOfMaps(raw[key]);

  Map<String, dynamic> get device => sec('device');
  Map<String, dynamic> get cpu => sec('cpu');
  Map<String, dynamic> get gpu => sec('gpu');
  Map<String, dynamic> get memory => sec('memory');
  Map<String, dynamic> get battery => sec('battery');
  Map<String, dynamic> get display => sec('display');
  Map<String, dynamic> get network => sec('network');
  Map<String, dynamic> get counts => sec('counts');
  Map<String, dynamic> get privilege => sec('privilege');
  Map<String, dynamic> get drivers => sec('drivers');
  bool get driversPrivileged => bVal(drivers['privileged']);
  List<Map<String, dynamic>> get storage => list('storage');
  List<Map<String, dynamic>> get sensors => list('sensors');
  List<Map<String, dynamic>> get temperatures => listOfMaps(cpu['temperatures']);

  Map<String, String> get props {
    final m = mapOf(raw['props']);
    return {for (final e in m.entries) e.key: sVal(e.value)};
  }

  String get label => sVal(raw['label']);
  String get privilegeUser => sVal(privilege['user']);
  int get privilegeUid => iVal(privilege['uid']);

  String get deviceName {
    final market = sVal(device['market_name']);
    final model = sVal(device['model']);
    if (market.isNotEmpty && model.isNotEmpty && market != model) {
      return '$market（$model）';
    }
    if (market.isNotEmpty) return market;
    if (model.isNotEmpty) return model;
    return 'Android 设备';
  }
}
