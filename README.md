# BetterInfomation

An information reader for Android, supporting **Shizuku** / **KernelSU** (root).

- **UI**: Flutter + [flutter_miuix](https://pub.dev/packages/flutter_miuix)（HyperOS / Miuix 风格，Monet 动态取色）
- **采集核心**: Rust 独立二进制 `betterinfo`（无第三方 crate 依赖），打包为 `libbetterinfo.so`
- **桥接**: Kotlin `MethodChannel`，以 Root（`su -c`，uid 0）或 Shizuku（`Shizuku.newProcess`，shell uid 2000）执行采集核心并返回 JSON
- **隐私**: 不申请 `INTERNET` 权限，所有信息仅在本机读取与展示

> 应用名故意拼作 "Infomation"（与仓库名一致），启动器显示名为 **Better Information**。

## 功能

- **首页**：权限状态 Hero 卡、电池 / 内存 / 存储 / CPU / 屏幕 / 运行时间快捷统计、设备概览
- **设备**：品牌型号、系统版本与构建、指纹、内核与安全（SELinux / 启动验证 / Treble / A/B / 加密 / ABI）
- **硬件**：SoC、各 CPU 核心实时频率、温度（前 4 + 全部传感器页）、GPU、内存、存储（`/data` + 系统分区）、电池（状态 / 温度 / 电压 / 电流 / 容量 / 循环次数）、屏幕（刷新率 / PPI / HDR / 亮度）
- **网络**：Wi-Fi（SSID / BSSID / MAC / RSSI / 标准 / 安全类型 / 频段信道 / 速率）、移动网络、接口地址、主机名、蓝牙与飞行模式
- **系统**：权限状态与操作、系统属性搜索页（全部 `getprop` 属性）、传感器列表、温度传感器列表、应用 / 特性计数、设备标签（写入 `/data/local/tmp/betterinfo_label`）、关于
- 所有键值条目点按即可复制

## 目录结构

```
lib/
  main.dart                 MiuixThemeController + MaterialApp
  src/bridge.dart           MethodChannel 封装
  src/report.dart           JSON schema v2 访问器
  src/shell.dart            5 Tab 外壳、权限 / 加载 / 错误状态
  src/widgets.dart          InfoRow / InfoCard / UsageCard / StatCard 等
  src/pages/                首页 / 设备 / 硬件 / 网络 / 系统 / 属性 / 传感器 / 温度 / 授权引导
rust/src/
  main.rs                   uid 校验、--set-label-hex、汇总各模块
  props.rs cpu.rs memory.rs storage.rs battery.rs display.rs
  gpu.rs network.rs sensors.rs device.rs json.rs util.rs
android/app/src/main/kotlin/.../MainActivity.kt
                            Root / Shizuku 执行桥与权限状态监听
```

## 权限模型

Rust 核心只接受 uid 0（root）或 uid 2000（shell）执行：

- **Root**：`su -c '/path/libbetterinfo.so'`
- **Shizuku**：先把 `libbetterinfo.so` `dd` 到 `/data/local/tmp/betterinfo_bin` 并 `chmod 755`，再通过 `Shizuku.newProcess(["/system/bin/sh", "-c", ...])` 以 shell 身份执行（绕过 app 数据目录的 SELinux 执行限制）

## 构建

推送到 `main` 后由 GitHub Actions 自动构建（`.github/workflows/build.yml`）：Rust 交叉编译 `aarch64-linux-android` → 拷贝到 `jniLibs/arm64-v8a/libbetterinfo.so` → `flutter analyze` → `flutter build apk --debug --target-platform android-arm64`。产物为 `betterinfomation-debug-apk` artifact。
