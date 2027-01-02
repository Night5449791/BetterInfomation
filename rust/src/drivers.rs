use std::fs;

use crate::json::{arr, jstr, Obj};
use crate::util::{euid, read_i64, read_trim};

fn after<'a>(s: &'a str, key: &str) -> Option<&'a str> {
    s.find(key).map(|i| &s[i + key.len()..])
}

fn leading_i64(s: &str) -> Option<i64> {
    let t = s.trim_start();
    let b = t.as_bytes();
    let mut i = 0;
    if i < b.len() && (b[i] == b'-' || b[i] == b'+') {
        i += 1;
    }
    let start_digits = i;
    while i < b.len() && b[i].is_ascii_digit() {
        i += 1;
    }
    if i == start_digits {
        return None;
    }
    t[..i].parse::<i64>().ok()
}

/// Numeric list inside the first `[ ... ]` after `key`, e.g. `gear=[4, 4]`.
fn bracket_ints(s: &str, key: &str) -> Vec<i64> {
    let Some(rest) = after(s, key) else {
        return Vec::new();
    };
    let Some(end) = rest.find(']') else {
        return Vec::new();
    };
    rest[..end]
        .split(|c: char| !c.is_ascii_digit() && c != '-')
        .filter_map(|p| p.parse::<i64>().ok())
        .collect()
}

fn dt_strings(path: &str) -> Vec<String> {
    match fs::read(path) {
        Ok(b) => b
            .split(|&c| c == 0)
            .filter(|s| !s.is_empty())
            .map(|s| String::from_utf8_lossy(s).trim().to_string())
            .filter(|s| !s.is_empty())
            .collect(),
        Err(_) => Vec::new(),
    }
}

fn gpu_section() -> String {
    let mut g = Obj::new();

    // ---- Mali utilization: `ACTIVE=0 3D/TA/COMPUTE=0/0/0 OPP_IDX=35 MFG_PWR=0` ----
    let util = read_trim("/proc/mtk_mali/gpu_utilization");
    let mut active: Option<i64> = None;
    let mut busy_3d: Option<i64> = None;
    let mut busy_ta: Option<i64> = None;
    let mut busy_compute: Option<i64> = None;
    let mut opp_idx_util: Option<i64> = None;
    let mut mfg_pwr: Option<i64> = None;
    for tok in util.split_whitespace() {
        if let Some(v) = tok.strip_prefix("ACTIVE=") {
            active = v.parse().ok();
        } else if let Some(v) = tok.strip_prefix("3D/TA/COMPUTE=") {
            let parts: Vec<&str> = v.split('/').collect();
            if parts.len() == 3 {
                busy_3d = parts[0].parse().ok();
                busy_ta = parts[1].parse().ok();
                busy_compute = parts[2].parse().ok();
            }
        } else if let Some(v) = tok.strip_prefix("OPP_IDX=") {
            opp_idx_util = v.parse().ok();
        } else if let Some(v) = tok.strip_prefix("MFG_PWR=") {
            mfg_pwr = v.parse().ok();
        }
    }
    g.opt_i64("active", active);
    g.opt_i64("busy_3d", busy_3d);
    g.opt_i64("busy_ta", busy_ta);
    g.opt_i64("busy_compute", busy_compute);
    g.opt_i64("mfg_pwr", mfg_pwr);

    // ---- MTK GPUFREQ v2 status ----
    let status = read_trim("/proc/gpufreqv2/gpufreq_status");
    let mut opp_idx: Option<i64> = None;
    let mut freq_khz: Option<i64> = None;
    let mut working_count: Option<i64> = None;
    let mut signed_count: Option<i64> = None;
    for line in status.lines() {
        if line.contains("[GPU   OPP]") || line.contains("[GPU OPP]") {
            opp_idx = after(line, "Index:").and_then(leading_i64);
            freq_khz = after(line, "Freq:").and_then(leading_i64);
        } else if line.contains("[GPU   Segment]") || line.contains("[GPU Segment]") {
            working_count = after(line, "WorkingOPPNum:").and_then(leading_i64);
            signed_count = after(line, "SignedOPPNum:").and_then(leading_i64);
        }
    }
    g.opt_i64("opp_index", opp_idx.or(opp_idx_util));
    g.opt_i64("freq_khz", freq_khz);
    g.opt_i64("working_opp_count", working_count);
    g.opt_i64("signed_opp_count", signed_count);

    // ---- Working OPP table (freq in kHz) ----
    let table = read_trim("/proc/gpufreqv2/gpu_working_opp_table");
    let freqs: Vec<i64> = table
        .split("freq:")
        .skip(1)
        .filter_map(leading_i64)
        .collect();
    let w_max = freqs.iter().max().copied();
    let w_min = freqs.iter().min().copied();
    g.opt_i64("working_max_khz", w_max);
    g.opt_i64("working_min_khz", w_min);
    if working_count.is_none() && !freqs.is_empty() {
        g.opt_i64("working_opp_count", Some(freqs.len() as i64));
    }

    // ---- devfreq GPU node ----
    let mut df_base: Option<String> = None;
    if let Ok(rd) = fs::read_dir("/sys/class/devfreq") {
        for e in rd.flatten() {
            let name = e.file_name().to_string_lossy().to_lowercase();
            if (name.contains("mali") || name.contains("gpu") || name.contains("kgsl"))
                && fs::read_to_string(e.path().join("cur_freq")).is_ok()
            {
                df_base = Some(e.path().to_string_lossy().to_string());
                break;
            }
        }
    }
    let (mut df_cur, mut df_min, mut df_max) = (None, None, None);
    if let Some(ref base) = df_base {
        df_cur = read_i64(&format!("{}/cur_freq", base));
        df_min = read_i64(&format!("{}/min_freq", base));
        df_max = read_i64(&format!("{}/max_freq", base));
    }
    g.opt_i64("devfreq_cur_hz", df_cur);
    g.opt_i64("devfreq_min_hz", df_min);
    g.opt_i64("devfreq_max_hz", df_max);

    // ---- Mali memory: first line `mali0 <kb>` ----
    let mem = read_trim("/proc/mtk_mali/gpu_memory");
    let mut mem_kb: Option<i64> = None;
    if let Some(first) = mem.lines().next() {
        let toks: Vec<&str> = first.split_whitespace().collect();
        if toks.len() >= 2 {
            mem_kb = toks[1].parse::<i64>().ok();
        }
    }
    g.opt_i64("memory_used_kb", mem_kb);
    let ctx = mem
        .lines()
        .filter(|l| l.trim_start().starts_with("kctx-"))
        .count() as i64;
    g.opt_i64("memory_contexts", if ctx > 0 { Some(ctx) } else { None });

    g.finish()
}

fn dram_section() -> String {
    let mut d = Obj::new();
    let mut base: Option<String> = None;
    if let Ok(rd) = fs::read_dir("/sys/class/devfreq") {
        for e in rd.flatten() {
            let name = e.file_name().to_string_lossy().to_lowercase();
            if (name.contains("dvfsrc") || name.contains("ddr") || name.contains("dram") || name.contains("emi"))
                && fs::read_to_string(e.path().join("cur_freq")).is_ok()
            {
                base = Some(e.path().to_string_lossy().to_string());
                break;
            }
        }
    }
    if let Some(ref b) = base {
        let to_mhz = |hz: i64| -> i64 { (hz as f64 / 1_000_000.0).round() as i64 };
        d.opt_i64("cur_mhz", read_i64(&format!("{}/cur_freq", b)).map(to_mhz));
        d.opt_i64("min_mhz", read_i64(&format!("{}/min_freq", b)).map(to_mhz));
        d.opt_i64("max_mhz", read_i64(&format!("{}/max_freq", b)).map(to_mhz));
        let freqs: Vec<String> = read_trim(&format!("{}/available_frequencies", b))
            .split_whitespace()
            .filter_map(|s| s.parse::<i64>().ok())
            .map(|hz| to_mhz(hz).to_string())
            .collect();
        d.raw("freqs_mhz", &arr(&freqs));
    } else {
        d.raw("cur_mhz", "null");
        d.raw("min_mhz", "null");
        d.raw("max_mhz", "null");
        d.raw("freqs_mhz", "[]");
    }
    d.finish()
}

fn ufs_section() -> String {
    let mut u = Obj::new();
    let mut vendor = String::new();
    let mut model = String::new();
    let mut rev = String::new();
    let mut gear_tx: Option<i64> = None;
    let mut gear_rx: Option<i64> = None;
    let mut lane_tx: Option<i64> = None;
    let mut lane_rx: Option<i64> = None;
    let mut rate: Option<i64> = None;

    let dbg = read_trim("/proc/ufs_debug");
    for line in dbg.lines() {
        if line.contains("Device vendor=") {
            for seg in line.split(',') {
                let s = seg.trim();
                if let Some(v) = s.strip_prefix("Device vendor=") {
                    vendor = v.trim().to_string();
                } else if let Some(v) = s.strip_prefix("model=") {
                    model = v.trim().to_string();
                } else if let Some(v) = s.strip_prefix("rev=") {
                    rev = v.trim().to_string();
                }
            }
        }
        if line.contains("gear=[") {
            let gears = bracket_ints(line, "gear=[");
            if gears.len() >= 2 {
                gear_tx = Some(gears[0]);
                gear_rx = Some(gears[1]);
            }
            let lanes = bracket_ints(line, "lane[");
            if lanes.len() >= 2 {
                lane_tx = Some(lanes[0]);
                lane_rx = Some(lanes[1]);
            }
            rate = after(line, "rate =")
                .or_else(|| after(line, "rate="))
                .and_then(leading_i64)
                .or(rate);
        }
    }

    // Largest SCSI block device is the UFS LUN with user data.
    let mut best: Option<(u64, String)> = None;
    if let Ok(rd) = fs::read_dir("/sys/block") {
        for e in rd.flatten() {
            let name = e.file_name().to_string_lossy().to_string();
            if !name.starts_with("sd") {
                continue;
            }
            let path = e.path();
            if let Some(sz) = fs::read_to_string(path.join("size"))
                .ok()
                .and_then(|s| s.trim().parse::<u64>().ok())
            {
                if best.as_ref().map_or(true, |(b, _)| sz > *b) {
                    best = Some((sz, path.to_string_lossy().to_string()));
                }
            }
        }
    }
    let mut capacity_bytes: Option<i64> = None;
    if let Some((sectors, base)) = best {
        if vendor.is_empty() {
            vendor = read_trim(&format!("{}/device/vendor", base));
        }
        if model.is_empty() {
            model = read_trim(&format!("{}/device/model", base));
        }
        if rev.is_empty() {
            rev = read_trim(&format!("{}/device/rev", base));
        }
        let bytes = (sectors as u64).saturating_mul(512);
        if bytes > 0 && bytes <= i64::MAX as u64 {
            capacity_bytes = Some(bytes as i64);
        }
    }

    u.text("vendor", vendor.trim());
    u.text("model", model.trim());
    u.text("rev", rev.trim());
    u.opt_i64("capacity_bytes", capacity_bytes);
    u.opt_i64("gear_tx", gear_tx);
    u.opt_i64("gear_rx", gear_rx);
    u.opt_i64("lane_tx", lane_tx);
    u.opt_i64("lane_rx", lane_rx);
    u.opt_i64("rate", rate);
    u.finish()
}

fn zram_section() -> String {
    let mut z = Obj::new();
    let base = "/sys/block/zram0";
    let exists = fs::metadata(base).is_ok();
    z.bool("enabled", exists);
    let mut algo = String::new();
    let mut disksize: Option<i64> = None;
    let mut orig: Option<i64> = None;
    let mut compr: Option<i64> = None;
    let mut mem_used: Option<i64> = None;
    let mut mem_limit: Option<i64> = None;
    let mut mem_used_max: Option<i64> = None;
    if exists {
        let raw_algo = read_trim(&format!("{}/comp_algorithm", base));
        algo = raw_algo
            .split_whitespace()
            .find(|s| s.starts_with('['))
            .map(|s| s.trim_matches(|c| c == '[' || c == ']').to_string())
            .unwrap_or_else(|| {
                raw_algo
                    .split_whitespace()
                    .next()
                    .unwrap_or("")
                    .to_string()
            });
        disksize = read_i64(&format!("{}/disksize", base));
        let mm = read_trim(&format!("{}/mm_stat", base));
        let vals: Vec<i64> = mm
            .split_whitespace()
            .filter_map(|s| s.parse::<i64>().ok())
            .collect();
        orig = vals.first().copied();
        compr = vals.get(1).copied();
        mem_used = vals.get(2).copied();
        mem_limit = vals.get(3).copied();
        mem_used_max = vals.get(4).copied();
    }
    z.text("algorithm", &algo);
    z.opt_i64("disksize_bytes", disksize);
    z.opt_i64("orig_bytes", orig);
    z.opt_i64("compr_bytes", compr);
    z.opt_i64("mem_used_bytes", mem_used);
    z.opt_i64("mem_limit_bytes", mem_limit);
    z.opt_i64("mem_used_max_bytes", mem_used_max);
    z.finish()
}

fn backlight_section() -> String {
    let mut b = Obj::new();
    let mut base: Option<String> = None;
    if let Ok(rd) = fs::read_dir("/sys/class/leds") {
        let mut fallback: Option<String> = None;
        for e in rd.flatten() {
            let name = e.file_name().to_string_lossy().to_lowercase();
            let p = e.path();
            if fs::metadata(p.join("brightness")).is_ok()
                && fs::metadata(p.join("max_brightness")).is_ok()
            {
                if name == "lcd-backlight" || name.contains("backlight") || name.contains("panel") {
                    base = Some(p.to_string_lossy().to_string());
                    break;
                }
                if fallback.is_none() {
                    fallback = Some(p.to_string_lossy().to_string());
                }
            }
        }
        if base.is_none() {
            base = fallback;
        }
    }
    let mut brightness: Option<i64> = None;
    let mut max_brightness: Option<i64> = None;
    let mut percent: Option<i64> = None;
    if let Some(ref p) = base {
        brightness = read_i64(&format!("{}/brightness", p));
        max_brightness = read_i64(&format!("{}/max_brightness", p));
        if let (Some(v), Some(mx)) = (brightness, max_brightness) {
            if mx > 0 {
                percent = Some(((v as f64 / mx as f64) * 100.0).round() as i64);
            }
        }
    }
    b.opt_i64("brightness", brightness);
    b.opt_i64("max_brightness", max_brightness);
    b.opt_i64("percent", percent);
    b.finish()
}

fn cpu_section() -> String {
    let mut c = Obj::new();
    let base = "/sys/devices/system/cpu/cpu0/cpufreq";
    c.text("governor", &read_trim(&format!("{}/scaling_governor", base)));
    let govs: Vec<String> = read_trim(&format!("{}/scaling_available_governors", base))
        .split_whitespace()
        .map(|s| jstr(s))
        .collect();
    c.raw("available_governors", &arr(&govs));
    c.finish()
}

fn input_devices() -> String {
    let raw = read_trim("/proc/bus/input/devices");
    let mut names: Vec<String> = Vec::new();
    for line in raw.lines() {
        let l = line.trim();
        if let Some(rest) = l.strip_prefix("N: Name=\"") {
            if let Some(end) = rest.find('"') {
                let name = rest[..end].trim().to_string();
                if !name.is_empty() && !names.contains(&name) {
                    names.push(name);
                }
            }
        }
    }
    let items: Vec<String> = names.iter().map(|n| jstr(n)).collect();
    arr(&items)
}

pub fn build() -> String {
    let mut o = Obj::new();
    o.bool("privileged", euid() == 0);

    let ecid = read_trim("/proc/mtk_ecid");
    o.text("ecid", &ecid);

    let modules = fs::read_to_string("/proc/modules")
        .map(|s| s.lines().filter(|l| !l.trim().is_empty()).count() as i64)
        .unwrap_or(0);
    o.opt_i64("modules_count", if modules > 0 { Some(modules) } else { None });

    // Device tree identity (readable with root only on Android SELinux).
    let compat = dt_strings("/proc/device-tree/compatible");
    let model = dt_strings("/proc/device-tree/model");
    let mut dt = Obj::new();
    dt.text("compatible", &compat.join(", "));
    dt.text("model", &model.first().cloned().unwrap_or_default());
    o.raw("device_tree", &dt.finish());

    o.raw("input_devices", &input_devices());
    o.raw("cpu", &cpu_section());
    o.raw("gpu", &gpu_section());
    o.raw("dram", &dram_section());
    o.raw("ufs", &ufs_section());
    o.raw("zram", &zram_section());
    o.raw("backlight", &backlight_section());

    o.finish()
}
