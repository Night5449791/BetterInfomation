use std::collections::BTreeMap;

use crate::json::{arr, Obj};
use crate::props::Props;
use crate::util::{read_trim, run};

fn kv<'a>(hay: &'a str, needle: &str) -> Option<&'a str> {
    let i = hay.find(needle)?;
    let rest = &hay[i + needle.len()..];
    let end = rest
        .find(|c| c == ',' || c == '\n' || c == '}')
        .unwrap_or(rest.len());
    let v = rest[..end].trim().trim_matches('"');
    if v.is_empty() {
        None
    } else {
        Some(v)
    }
}

fn kv_i64(hay: &str, needle: &str) -> Option<i64> {
    kv(hay, needle)?.parse::<i64>().ok()
}

fn kv_speed(hay: &str, needle: &str) -> Option<i64> {
    let raw = kv(hay, needle)?;
    let num = raw.trim_end_matches("Mbps").trim_end_matches("mbps").trim();
    num.parse::<f64>().ok().map(|v| v.round() as i64)
}

fn quoted_after(line: &str, prefix: &str) -> String {
    if let Some(i) = line.find(prefix) {
        let rest = &line[i + prefix.len()..];
        if let Some(end) = rest.find('"') {
            return rest[..end].to_string();
        }
    }
    String::new()
}

fn first_segment(s: &str) -> String {
    s.split(',').next().unwrap_or("").trim().to_string()
}

struct Iface {
    mac: String,
    up: bool,
    addrs: Vec<String>,
}

pub fn build(p: &Props) -> String {
    let wifi_text = run("cmd wifi status");
    let wifi_line = wifi_text
        .lines()
        .find(|l| l.contains("WifiInfo:"))
        .unwrap_or("");

    let wifi_enabled = wifi_text.contains("Wifi is enabled");
    let mut ssid = quoted_after(&wifi_text, "Wifi is connected to \"");
    if ssid.is_empty() {
        ssid = kv(wifi_line, "SSID: ").unwrap_or("").to_string();
    }
    let wifi_connected = wifi_text.contains("Wifi is connected") || !ssid.is_empty();
    let bssid = kv(wifi_line, "BSSID: ").unwrap_or("").to_string();
    let wifi_mac = kv(wifi_line, "MAC: ").unwrap_or("").to_string();
    let rssi = kv_i64(wifi_line, "RSSI: ");
    let link_speed = kv_speed(wifi_line, "Link speed: ");
    let tx_speed = kv_speed(wifi_line, "Tx Link speed: ");
    let rx_speed = kv_speed(wifi_line, "Rx Link speed: ");
    let freq = kv(wifi_line, "Frequency: ")
        .and_then(|v| v.trim_end_matches("MHz").trim().parse::<i64>().ok());
    let standard = kv(wifi_line, "Wi-Fi standard: ").unwrap_or("").to_string();
    let security = kv_i64(wifi_line, "Security type: ");

    // Default gateway (may be absent when a VPN takes over routing).
    let mut gateway: Option<String> = None;
    let route = run("ip route 2>/dev/null");
    for line in route.lines() {
        if line.starts_with("default") {
            let toks: Vec<&str> = line.split_whitespace().collect();
            if let Some(pos) = toks.iter().position(|t| *t == "via") {
                if let Some(gw) = toks.get(pos + 1) {
                    gateway = Some((*gw).to_string());
                    break;
                }
            }
        }
    }

    let airplane = run("settings get global airplane_mode_on").trim() == "1"
        || p.get("ro.airplane_mode_on") == "1";
    let bluetooth = run("settings get global bluetooth_on").trim() == "1";
    let mut hostname = p.get("net.hostname").to_string();
    if hostname.is_empty() {
        hostname = read_trim("/proc/sys/kernel/hostname");
    }

    // Interfaces: addresses from `ip -o addr show`, MAC/flags from sysfs.
    let mut ifaces: BTreeMap<String, Iface> = BTreeMap::new();
    let addr_text = run("ip -o addr show 2>/dev/null");
    for line in addr_text.lines() {
        let toks: Vec<&str> = line.split_whitespace().collect();
        if toks.len() < 4 {
            continue;
        }
        let name = toks[1].to_string();
        if name == "lo" {
            continue;
        }
        let fam_pos = match toks.iter().position(|t| *t == "inet" || *t == "inet6") {
            Some(i) => i,
            None => continue,
        };
        let addr = match toks.get(fam_pos + 1) {
            Some(a) => a.trim_end_matches('\\').to_string(),
            None => continue,
        };
        if addr.starts_with("fe80") || addr.starts_with("127.") || addr.starts_with("::1/") {
            continue;
        }
        ifaces
            .entry(name)
            .or_insert_with(|| Iface {
                mac: String::new(),
                up: true,
                addrs: Vec::new(),
            })
            .addrs
            .push(addr);
    }

    for (name, iface) in ifaces.iter_mut() {
        let mut mac = read_trim(&format!("/sys/class/net/{}/address", name));
        if mac.is_empty() && name == "wlan0" {
            mac = wifi_mac.clone();
        }
        iface.mac = mac;
        let oper = read_trim(&format!("/sys/class/net/{}/operstate", name));
        let flags_hex = read_trim(&format!("/sys/class/net/{}/flags", name));
        if let Ok(flags) = u64::from_str_radix(flags_hex.trim_start_matches("0x"), 16) {
            iface.up = flags & 0x1 != 0;
        } else {
            iface.up = oper.is_empty() || oper == "up" || oper == "unknown";
        }
    }

    // wlan0 first, then the rest alphabetically.
    let mut names: Vec<&String> = ifaces.keys().collect();
    names.sort_by(|a, b| {
        let wa = a.as_str() == "wlan0";
        let wb = b.as_str() == "wlan0";
        wb.cmp(&wa).then(a.cmp(b))
    });
    let mut iface_items = Vec::new();
    for name in names {
        let iface = &ifaces[name];
        let mut io = Obj::new();
        io.text("name", name);
        io.text("mac", &iface.mac);
        io.bool("up", iface.up);
        let addrs: Vec<String> = iface.addrs.iter().map(|a| crate::json::jstr(a)).collect();
        io.raw("addrs", &arr(&addrs));
        iface_items.push(io.finish());
    }

    let mut o = Obj::new();
    o.bool("wifi_enabled", wifi_enabled);
    o.bool("wifi_connected", wifi_connected);
    o.text("wifi_ssid", &ssid);
    o.text("wifi_bssid", &bssid);
    o.text("wifi_mac", &wifi_mac);
    o.opt_i64("wifi_rssi", rssi);
    o.opt_i64("wifi_link_speed", link_speed);
    o.opt_i64("wifi_tx_speed", tx_speed);
    o.opt_i64("wifi_rx_speed", rx_speed);
    o.opt_i64("wifi_freq", freq);
    o.text("wifi_standard", &standard);
    o.opt_i64("wifi_security", security);
    match gateway {
        Some(g) => o.text("gateway", &g),
        None => o.raw("gateway", "null"),
    }
    o.bool("airplane_mode", airplane);
    o.bool("bluetooth_on", bluetooth);
    o.text("operator", &first_segment(p.get("gsm.operator.alpha")));
    o.text("sim_operator", &first_segment(p.get("gsm.sim.operator.alpha")));
    o.text("sim_state", &first_segment(p.get("gsm.sim.state")));
    o.text("network_type", &first_segment(p.get("gsm.network.type")));
    o.text("hostname", &hostname);
    o.raw("interfaces", &arr(&iface_items));
    o.finish()
}
