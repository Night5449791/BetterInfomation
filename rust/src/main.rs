use std::env;
use std::fs;
use std::os::unix::fs::MetadataExt;
use std::os::unix::fs::PermissionsExt;
use std::path::Path;
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};

const LABEL_PATH: &str = "/data/local/tmp/betterinfo_label";

fn euid() -> u32 {
    fs::metadata("/proc/self").map(|m| m.uid()).unwrap_or(u32::MAX)
}

fn run(cmd: &str) -> String {
    for sh in ["/system/bin/sh", "/bin/sh"] {
        if let Ok(out) = Command::new(sh).arg("-c").arg(cmd).output() {
            let s = String::from_utf8_lossy(&out.stdout).trim().to_string();
            if !s.is_empty() || out.status.success() {
                return s;
            }
        }
    }
    String::new()
}

fn prop(name: &str) -> String {
    run(&format!("getprop {name}"))
}

fn read_trim(path: &str) -> String {
    fs::read_to_string(path)
        .map(|s| s.trim().to_string())
        .unwrap_or_default()
}

fn read_u64(path: &str) -> Option<u64> {
    read_trim(path).parse::<u64>().ok()
}

fn read_i64(path: &str) -> Option<i64> {
    read_trim(path).parse::<i64>().ok()
}

fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 8);
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

fn jstr(s: &str) -> String {
    format!("\"{}\"", json_escape(s))
}

struct Obj {
    body: String,
    first: bool,
}

impl Obj {
    fn new() -> Self {
        Self {
            body: String::from("{"),
            first: true,
        }
    }

    fn raw(&mut self, key: &str, value: &str) {
        if !self.first {
            self.body.push(',');
        }
        self.first = false;
        self.body.push_str(&jstr(key));
        self.body.push(':');
        self.body.push_str(value);
    }

    fn text(&mut self, key: &str, value: &str) {
        self.raw(key, &jstr(value));
    }

    fn num(&mut self, key: &str, value: i64) {
        self.raw(key, &value.to_string());
    }

    fn unum(&mut self, key: &str, value: u64) {
        self.raw(key, &value.to_string());
    }

    fn boolean(&mut self, key: &str, value: bool) {
        self.raw(key, if value { "true" } else { "false" });
    }

    fn finish(mut self) -> String {
        self.body.push('}');
        self.body
    }
}

fn parse_meminfo(key: &str) -> Option<u64> {
    let s = fs::read_to_string("/proc/meminfo").ok()?;
    for line in s.lines() {
        if let Some(rest) = line.strip_prefix(key) {
            let rest = rest.trim_start_matches(':').trim();
            return rest.split_whitespace().next()?.parse::<u64>().ok();
        }
    }
    None
}

fn parse_df() -> String {
    let text = run("df -k /data /system /storage/emulated/0 2>/dev/null");
    let mut items = Vec::new();
    for line in text.lines().skip(1) {
        let cols: Vec<&str> = line.split_whitespace().collect();
        if cols.len() < 6 {
            continue;
        }
        let total: u64 = cols[1].parse().unwrap_or(0);
        let used: u64 = cols[2].parse().unwrap_or(0);
        let avail: u64 = cols[3].parse().unwrap_or(0);
        let percent: u64 = if total > 0 { used * 100 / total } else { 0 };
        let mut o = Obj::new();
        o.text("filesystem", cols[0]);
        o.unum("total_kb", total);
        o.unum("used_kb", used);
        o.unum("avail_kb", avail);
        o.unum("percent", percent);
        o.text("mount", cols[5]);
        items.push(o.finish());
    }
    format!("[{}]", items.join(","))
}

fn parse_size_line(text: &str, prefix: &str) -> String {
    for line in text.lines() {
        if let Some(rest) = line.trim().strip_prefix(prefix) {
            let value = rest.trim();
            if !value.is_empty() {
                return value.to_string();
            }
        }
    }
    String::new()
}

fn parse_dpi(text: &str) -> i64 {
    for line in text.lines() {
        if let Some(rest) = line.trim().strip_prefix("Physical density:") {
            if let Ok(v) = rest.trim().parse::<i64>() {
                return v;
            }
        }
        if let Some(rest) = line.trim().strip_prefix("Override density:") {
            if let Ok(v) = rest.trim().parse::<i64>() {
                return v;
            }
        }
    }
    0
}

fn find_after<'a>(text: &'a str, needle: &str) -> &'a str {
    match text.find(needle) {
        Some(i) => {
            let rest = &text[i + needle.len()..];
            let end = rest
                .find(|c: char| !(c.is_ascii_digit() || c == '.' || c == '-'))
                .unwrap_or(rest.len());
            &rest[..end]
        }
        None => "",
    }
}

fn battery_dir() -> Option<String> {
    let preferred = "/sys/class/power_supply/battery";
    if Path::new(preferred).is_dir() {
        return Some(preferred.to_string());
    }
    if let Ok(rd) = fs::read_dir("/sys/class/power_supply") {
        for entry in rd.flatten() {
            let p = entry.path();
            let ty = fs::read_to_string(p.join("type")).unwrap_or_default();
            if ty.trim().eq_ignore_ascii_case("battery") {
                return Some(p.to_string_lossy().to_string());
            }
        }
    }
    None
}

fn battery_section() -> String {
    let mut o = Obj::new();
    let dir = battery_dir();
    let mut level: i64 = -1;
    let mut status = String::new();
    let mut health = String::new();
    let mut technology = String::new();
    let mut voltage_mv: i64 = 0;
    let mut temp_tenths: i64 = 0;
    let mut cycle_count: i64 = 0;
    let mut charge_full_ua: i64 = 0;
    let mut charge_design_ua: i64 = 0;
    let mut current_ua: i64 = 0;

    if let Some(ref d) = dir {
        let p = Path::new(d);
        level = read_i64(&p.join("capacity").to_string_lossy()).unwrap_or(-1);
        status = read_trim(&p.join("status").to_string_lossy());
        health = read_trim(&p.join("health").to_string_lossy());
        technology = read_trim(&p.join("technology").to_string_lossy());
        voltage_mv = read_i64(&p.join("voltage_now").to_string_lossy()).unwrap_or(0);
        if voltage_mv > 10000 {
            voltage_mv /= 1000;
        }
        temp_tenths = read_i64(&p.join("temp").to_string_lossy()).unwrap_or(0);
        cycle_count = read_i64(&p.join("cycle_count").to_string_lossy()).unwrap_or(0);
        charge_full_ua = read_i64(&p.join("charge_full").to_string_lossy()).unwrap_or(0);
        charge_design_ua = read_i64(&p.join("charge_full_design").to_string_lossy()).unwrap_or(0);
        current_ua = read_i64(&p.join("current_now").to_string_lossy()).unwrap_or(0);
    }

    // Fall back to dumpsys battery when sysfs is absent or restricted.
    if level < 0 || status.is_empty() {
        let dump = run("dumpsys battery");
        for line in dump.lines() {
            let line = line.trim();
            if let Some(v) = line.strip_prefix("level:") {
                if let Ok(n) = v.trim().parse::<i64>() {
                    level = n;
                }
            } else if let Some(v) = line.strip_prefix("status:") {
                if status.is_empty() {
                    status = match v.trim() {
                        "1" => "Unknown".into(),
                        "2" => "Charging".into(),
                        "3" => "Discharging".into(),
                        "4" => "Not charging".into(),
                        "5" => "Full".into(),
                        _ => v.trim().to_string(),
                    };
                }
            } else if let Some(v) = line.strip_prefix("health:") {
                if health.is_empty() {
                    health = match v.trim() {
                        "2" => "Good".into(),
                        "3" => "Overheat".into(),
                        "4" => "Dead".into(),
                        "5" => "Over voltage".into(),
                        "7" => "Cold".into(),
                        _ => v.trim().to_string(),
                    };
                }
            } else if let Some(v) = line.strip_prefix("voltage:") {
                if voltage_mv == 0 {
                    voltage_mv = v.trim().parse::<i64>().unwrap_or(0);
                }
            } else if let Some(v) = line.strip_prefix("temperature:") {
                if temp_tenths == 0 {
                    temp_tenths = v.trim().parse::<i64>().unwrap_or(0);
                }
            }
        }
    }

    o.text("status", &status);
    o.num("level", level);
    o.text("health", &health);
    o.text("technology", &technology);
    o.num("voltage_mv", voltage_mv);
    o.raw("temperature_c", &format!("{:.1}", temp_tenths as f64 / 10.0));
    o.num("cycle_count", cycle_count);
    o.num("charge_full_mah", charge_full_ua / 1000);
    o.num("charge_design_mah", charge_design_ua / 1000);
    o.num("current_ma", current_ua / 1000);
    o.finish()
}

fn thermal_array() -> String {
    let mut items = Vec::new();
    if let Ok(rd) = fs::read_dir("/sys/class/thermal") {
        let mut dirs: Vec<_> = rd.flatten().map(|e| e.path()).collect();
        dirs.sort();
        for p in dirs {
            let name = p.file_name().and_then(|s| s.to_str()).unwrap_or("");
            if !name.starts_with("thermal_zone") {
                continue;
            }
            let zone = read_trim(&p.join("type").to_string_lossy());
            let temp = read_i64(&p.join("temp").to_string_lossy()).unwrap_or(0);
            if temp == 0 {
                continue;
            }
            let mut o = Obj::new();
            o.text("zone", &zone);
            o.raw("temp_c", &format!("{:.1}", temp as f64 / 1000.0));
            items.push(o.finish());
            if items.len() >= 16 {
                break;
            }
        }
    }
    format!("[{}]", items.join(","))
}

fn network_array() -> String {
    let text = run("ip -o addr show 2>/dev/null");
    let mut items = Vec::new();
    for line in text.lines() {
        let cols: Vec<&str> = line.split_whitespace().collect();
        if cols.len() < 4 {
            continue;
        }
        let iface = cols[1].trim_end_matches(':');
        let mut family = "";
        let mut addr = "";
        for i in 2..cols.len().saturating_sub(1) {
            if cols[i] == "inet" || cols[i] == "inet6" {
                family = cols[i];
                addr = cols[i + 1];
                break;
            }
        }
        if addr.is_empty() {
            continue;
        }
        let mut o = Obj::new();
        o.text("iface", iface);
        o.text("family", family);
        o.text("address", addr);
        items.push(o.finish());
    }
    format!("[{}]", items.join(","))
}

fn collect() -> String {
    let uid = euid();
    let user = if uid == 0 {
        "root"
    } else if uid == 2000 {
        "shell"
    } else {
        "app"
    };

    let mut privilege = Obj::new();
    privilege.unum("uid", uid as u64);
    privilege.text("user", user);

    let mut device = Obj::new();
    for (key, prop_name) in [
        ("manufacturer", "ro.product.manufacturer"),
        ("brand", "ro.product.brand"),
        ("model", "ro.product.model"),
        ("device", "ro.product.device"),
        ("product", "ro.product.name"),
        ("board", "ro.product.board"),
        ("hardware", "ro.hardware"),
        ("serial", "ro.serialno"),
        ("android", "ro.build.version.release"),
        ("sdk", "ro.build.version.sdk"),
        ("security_patch", "ro.build.version.security_patch"),
        ("build_id", "ro.build.id"),
        ("build_display", "ro.build.display.id"),
        ("fingerprint", "ro.build.fingerprint"),
        ("bootloader", "ro.bootloader"),
        ("abi", "ro.product.cpu.abi"),
        ("abi_list", "ro.product.cpu.abilist"),
        ("locale", "persist.sys.locale"),
        ("build_type", "ro.build.type"),
        ("build_tags", "ro.build.tags"),
        ("verified_boot", "ro.boot.verifiedbootstate"),
        ("treble", "ro.treble.enabled"),
        ("encryption", "ro.crypto.state"),
    ] {
        let mut v = prop(prop_name);
        if key == "serial" && v.is_empty() {
            v = prop("ro.boot.serialno");
        }
        if key == "locale" && v.is_empty() {
            v = prop("ro.product.locale");
        }
        device.text(key, &v);
    }
    let uptime = read_trim("/proc/uptime")
        .split_whitespace()
        .next()
        .and_then(|s| s.parse::<f64>().ok())
        .map(|s| s as u64)
        .unwrap_or(0);
    device.unum("uptime_seconds", uptime);
    device.text("selinux", &run("getenforce"));
    device.text("kernel", &run("uname -r"));
    device.text("kernel_full", &run("uname -a"));

    let mut cpu = Obj::new();
    let mut soc_maker = prop("ro.soc.manufacturer");
    if soc_maker.is_empty() {
        soc_maker = prop("ro.product.manufacturer");
    }
    let mut soc_model = prop("ro.soc.model");
    if soc_model.is_empty() {
        soc_model = prop("ro.board.platform");
    }
    cpu.text("soc_manufacturer", &soc_maker);
    cpu.text("soc_model", &soc_model);
    let cores = run("nproc")
        .parse::<u64>()
        .ok()
        .or_else(|| {
            fs::read_to_string("/proc/cpuinfo")
                .ok()
                .map(|s| s.lines().filter(|l| l.trim_start().starts_with("processor")).count() as u64)
        })
        .unwrap_or(0);
    cpu.unum("cores", cores);
    let cpuinfo = fs::read_to_string("/proc/cpuinfo").unwrap_or_default();
    let mut hardware = String::new();
    for line in cpuinfo.lines() {
        if let Some((k, v)) = line.split_once(':') {
            let k = k.trim();
            if k == "Hardware" || k == "model name" {
                hardware = v.trim().to_string();
                if k == "Hardware" {
                    break;
                }
            }
        }
    }
    cpu.text("hardware", &hardware);
    cpu.unum(
        "max_khz",
        read_u64("/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq").unwrap_or(0),
    );
    cpu.unum(
        "min_khz",
        read_u64("/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_min_freq").unwrap_or(0),
    );
    cpu.unum(
        "current_khz",
        read_u64("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq").unwrap_or(0),
    );
    cpu.text("loadavg", &read_trim("/proc/loadavg"));
    cpu.raw("thermal", &thermal_array());

    let mut memory = Obj::new();
    let total = parse_meminfo("MemTotal").unwrap_or(0);
    let available = parse_meminfo("MemAvailable")
        .or_else(|| parse_meminfo("MemFree"))
        .unwrap_or(0);
    let swap_total = parse_meminfo("SwapTotal").unwrap_or(0);
    let swap_free = parse_meminfo("SwapFree").unwrap_or(0);
    memory.unum("total_kb", total);
    memory.unum("available_kb", available);
    memory.unum("used_kb", total.saturating_sub(available));
    memory.unum("swap_total_kb", swap_total);
    memory.unum("swap_free_kb", swap_free);

    let mut display = Obj::new();
    let wm_size = run("wm size");
    let physical_size = parse_size_line(&wm_size, "Physical size:");
    let override_size = parse_size_line(&wm_size, "Override size:");
    display.text("physical_size", &physical_size);
    display.text("override_size", &override_size);
    display.text(
        "size",
        if override_size.is_empty() {
            &physical_size
        } else {
            &override_size
        },
    );
    let wm_density = run("wm density");
    display.text("density", &wm_density.replace('\n', " / "));
    display.num("dpi", parse_dpi(&wm_density));
    let disp_dump = run("dumpsys display");
    let mut refresh = find_after(&disp_dump, "fps=").to_string();
    if refresh.is_empty() {
        refresh = find_after(&disp_dump, "refreshRate=").to_string();
    }
    if refresh.is_empty() {
        refresh = find_after(&disp_dump, "mRefreshRate=").to_string();
    }
    display.text("refresh_hz", &refresh);
    display.text("peak_refresh", &run("settings get system peak_refresh_rate"));
    display.text("min_refresh", &run("settings get system min_refresh_rate"));

    let mut network = Obj::new();
    network.raw("interfaces", &network_array());
    let mut wifi = run("cmd wifi status 2>/dev/null");
    let mut ssid = String::new();
    for line in wifi.lines() {
        let t = line.trim();
        if let Some(i) = t.find("SSID:") {
            ssid = t[i + 5..].trim().trim_matches('"').to_string();
            break;
        }
    }
    if ssid.is_empty() || ssid == "<unknown ssid>" {
        let d = run("dumpsys wifi 2>/dev/null");
        if let Some(i) = d.find("SSID:") {
            let rest = &d[i + 5..];
            let end = rest.find(|c: char| c == ',' || c == '\n' || c == '}').unwrap_or(rest.len());
            let v = rest[..end].trim().trim_matches('"').to_string();
            if v != "<unknown ssid>" {
                ssid = v;
            }
        }
    }
    network.text("wifi_ssid", &ssid);
    network.text("operator", &prop("gsm.operator.alpha"));
    network.text("sim_operator", &prop("gsm.sim.operator.alpha"));
    network.text("dns1", &prop("net.dns1"));
    network.text("hostname", &prop("net.hostname"));

    let label = read_trim(LABEL_PATH);
    let timestamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);

    let mut root = String::from("{");
    root.push_str("\"privilege\":");
    root.push_str(&privilege.finish());
    root.push_str(",\"device\":");
    root.push_str(&device.finish());
    root.push_str(",\"cpu\":");
    root.push_str(&cpu.finish());
    root.push_str(",\"memory\":");
    root.push_str(&memory.finish());
    root.push_str(",\"storage\":");
    root.push_str(&parse_df());
    root.push_str(",\"display\":");
    root.push_str(&display.finish());
    root.push_str(",\"battery\":");
    root.push_str(&battery_section());
    root.push_str(",\"network\":");
    root.push_str(&network.finish());
    root.push_str(",\"label\":");
    root.push_str(&jstr(&label));
    root.push_str(&format!(",\"timestamp\":{timestamp}}}"));
    root
}

fn hex_value(c: u8) -> Option<u8> {
    match c {
        b'0'..=b'9' => Some(c - b'0'),
        b'a'..=b'f' => Some(c - b'a' + 10),
        b'A'..=b'F' => Some(c - b'A' + 10),
        _ => None,
    }
}

fn hex_decode(s: &str) -> Option<Vec<u8>> {
    let b = s.as_bytes();
    if b.len() % 2 != 0 {
        return None;
    }
    let mut out = Vec::with_capacity(b.len() / 2);
    for pair in b.chunks(2) {
        let hi = hex_value(pair[0])?;
        let lo = hex_value(pair[1])?;
        out.push((hi << 4) | lo);
    }
    Some(out)
}

fn set_label(hex: &str) -> i32 {
    let Some(bytes) = hex_decode(hex) else {
        println!("{{\"ok\":false,\"error\":\"invalid hex\"}}");
        return 1;
    };
    if bytes.len() > 128 {
        println!("{{\"ok\":false,\"error\":\"label too long\"}}");
        return 1;
    }
    let label = match String::from_utf8(bytes) {
        Ok(s) => s,
        Err(_) => {
            println!("{{\"ok\":false,\"error\":\"invalid utf-8\"}}");
            return 1;
        }
    };
    if fs::write(LABEL_PATH, label.as_bytes()).is_err() {
        println!("{{\"ok\":false,\"error\":\"cannot write label\"}}");
        return 1;
    }
    let _ = fs::set_permissions(LABEL_PATH, fs::Permissions::from_mode(0o644));
    println!("{{\"ok\":true,\"label\":{}}}", jstr(&label));
    0
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let uid = euid();
    if uid != 0 && uid != 2000 {
        println!(
            "{{\"error\":\"refused\",\"reason\":\"app user is not allowed; run through KernelSU root or Shizuku shell\",\"uid\":{uid}}}"
        );
        std::process::exit(2);
    }
    if args.len() >= 3 && args[1] == "--set-label-hex" {
        std::process::exit(set_label(&args[2]));
    }
    println!("{}", collect());
}
