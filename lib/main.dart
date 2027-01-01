import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:prism_ui/prism_ui.dart';

import 'src/bridge.dart';
import 'src/home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BetterInfoApp());
}

class _UiStrings extends UiLocalizations {
  const _UiStrings();

  @override
  String get back => '返回';
  @override
  String get cancel => '取消';
  @override
  String get clearSearch => '清除搜索';
  @override
  String get close => '关闭';
  @override
  String get copy => '复制';
  @override
  String get cut => '剪切';
  @override
  String get dialog => '对话框';
  @override
  String get hidePassword => '隐藏密码';
  @override
  String get more => '更多';
  @override
  String get noSearchResults => '没有匹配结果';
  @override
  String get paste => '粘贴';
  @override
  String get reset => '重置';
  @override
  String get select => '选择';
  @override
  String get search => '搜索';
  @override
  String get selectAll => '全选';
  @override
  String get showLess => '收起';
  @override
  String get showMore => '展开';
  @override
  String get showPassword => '显示密码';
  @override
  String get sort => '排序';
  @override
  String get submit => '提交';
}

class _UiStringsDelegate extends LocalizationsDelegate<UiLocalizations> {
  const _UiStringsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<UiLocalizations> load(Locale locale) =>
      SynchronousFuture(const _UiStrings());

  @override
  bool shouldReload(_UiStringsDelegate old) => false;
}

class BetterInfoApp extends StatelessWidget {
  const BetterInfoApp({super.key});

  static final _light = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF0A84FF),
      style: ColorStyle.tinted,
    ),
  );

  static final _dark = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF0A84FF),
      brightness: Brightness.dark,
      style: ColorStyle.tinted,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PrismApp(
      title: 'Better Information',
      theme: _light,
      darkTheme: _dark,
      themeMode: ThemeMode.system,
      localizationsDelegates: const [
        _UiStringsDelegate(),
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        return ViewScope(
          size: size,
          isMobile: size.width < 600,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const HomePage(bridge: Bridge()),
    );
  }
}
