use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use crate::json::{arr, Obj};
use crate::props::Props;
use crate::util::{first_nonempty, read_i64, read_trim, read_u64};

struct Core {
    id: u32,
    online: bool,
    cur: u64,
    min: u64,
    max: u64,
    cluster: i64,
    governor: String,
}

struct Temp {
    name: String,
    temp_c: f64,
}

fn parse_cpu_range(s: &str) -> Vec<u32> {
    let mut out = Vec::new();
    for part in s.split(',') {
        let part = part.trim();
        if let Some((a, b)) = part.split_once('-') {
            if let (Ok(a), Ok(b)) = (a.trim().parse::<u32>(), b.trim().parse::<u32>()) {
                if b >= a && b - a < 64 {
                    for x in a..=b {
                        out.push(x);
                    }
                }
            }
        } else if let Ok(x) = part.parse::<u32>() {
            out.push(x);
        }
    }
    out
}

fn read_temperatures() -> Vec<Temp> {
    let mut zones: Vec<(u32, String)> = Vec::new();
    if let Ok(rd) = fs::read_dir("/sys/class/thermal") {
        for e in rd.flatten() {
            let name = e.file_name().to_string_lossy().to_string();
            if let Some(idx) = name
                .strip_prefix("thermal_zone")
                .and_then(|s| s.parse::<u32>().ok())
            {
                zones.push((idx, e.path().to_string_lossy().to_string()));
            }
        }
    }
    zones.sort_by_key(|(i, _)| *i);

    let mut seen: Vec<String> = Vec::new();
    let mut out: Vec<Temp> = Vec::new();
    for (_, path) in zones {
        let p = Path::new(&path);
        let name = fs::read_to_string(p.join("type"))
            .map(|s| s.trim().to_string())
            .unwrap_or_default();
        let raw = match read_i64(&p.join("temp").to_string_lossy()) {
            Some(v) => v,
            None => continue,
        };
        let c = if raw.abs() >= 1000 {
            raw as f64 / 1000.0
        } else {
            raw as f64
        };
        if !(c > -20.0 && c < 150.0) {
            continue;
        }
        let label = if name.is_empty() {
            "thermal".to_string()
        } else {
            name
        };
        if seen.contains(&label) {
            continue;
        }
        seen.push(label.clone());
        out.push(Temp {
            name: label,
            temp_c: c,
        });
    }
    out.sort_by(|a, b| {
        b.temp_c
            .partial_cmp(&a.temp_c)
            .unwrap_or(std::cmp::Ordering::Equal)
    });
    out
}

pub fn build(p: &Props) -> String {
    let mut o = Obj::new();

    o.text("soc_manufacturer", p.get("ro.soc.manufacturer"));
    let soc_model = first_nonempty(&[
        p.get("ro.soc.model"),
        p.get("ro.board.platform"),
        p.get("ro.hardware"),
    ]);
    o.text("soc_model", soc_model);
    o.text("hardware", p.get("ro.hardware"));
    o.text("platform", p.get("ro.board.platform"));
    o.text("arch", &read_trim("/proc/sys/kernel/arch"));

    let mut ids = parse_cpu_range(&read_trim("/sys/devices/system/cpu/present"));
    if ids.is_empty() {
        ids = parse_cpu_range(&read_trim("/sys/devices/system/cpu/possible"));
    }
    if ids.is_empty() {
        for i in 0..16u32 {
            if Path::new(&format!("/sys/devices/system/cpu/cpu{}", i)).is_dir() {
                ids.push(i);
            }
        }
    }

    let mut cores: Vec<Core> = Vec::new();
    for id in &ids {
        let base = format!("/sys/devices/system/cpu/cpu{}", id);
        let online = match read_trim(&format!("{}/online", base)).as_str() {
            "0" => false,
            _ => true,
        };
        let cur = read_u64(&format!("{}/cpufreq/scaling_cur_freq", base))
            .or_else(|| read_u64(&format!("{}/cpufreq/cpuinfo_cur_freq", base)))
            .unwrap_or(0);
        let min = read_u64(&format!("{}/cpufreq/cpuinfo_min_freq", base)).unwrap_or(0);
        let max = read_u64(&format!("{}/cpufreq/cpuinfo_max_freq", base)).unwrap_or(0);
        let governor = read_trim(&format!("{}/cpufreq/scaling_governor", base));
        let cluster = read_i64(&format!("{}/topology/cluster_id", base))
            .or_else(|| read_i64(&format!("{}/topology/physical_package_id", base)))
            .unwrap_or(0);
        cores.push(Core {
            id: *id,
            online,
            cur,
            min,
            max,
            cluster,
            governor,
        });
    }

    o.u64("cores", cores.len() as u64);
    let mut core_items = Vec::new();
    for c in &cores {
        let mut co = Obj::new();
        co.u64("id", c.id as u64);
        co.bool("online", c.online);
        co.u64("cur_khz", c.cur);
        co.u64("min_khz", c.min);
        co.u64("max_khz", c.max);
        co.i64("cluster", c.cluster);
        co.text("governor", &c.governor);
        core_items.push(co.finish());
    }
    o.raw("core_list", &arr(&core_items));

    let mut clusters: BTreeMap<i64, Vec<&Core>> = BTreeMap::new();
    for c in &cores {
        clusters.entry(c.cluster).or_default().push(c);
    }
    let mut cluster_items = Vec::new();
    for (key, list) in &clusters {
        let mut cmin: u64 = 0;
        let mut cmax: u64 = 0;
        let mut ccur: u64 = 0;
        let mut core_ids = Vec::new();
        for c in list {
            core_ids.push(c.id.to_string());
            if c.min > 0 && (cmin == 0 || c.min < cmin) {
                cmin = c.min;
            }
            if c.max > cmax {
                cmax = c.max;
            }
            if ccur == 0 && c.cur > 0 {
                ccur = c.cur;
            }
        }
        let mut co = Obj::new();
        co.i64("id", *key);
        co.raw("core_ids", &format!("[{}]", core_ids.join(",")));
        co.u64("core_count", list.len() as u64);
        co.u64("min_khz", cmin);
        co.u64("max_khz", cmax);
        co.u64("cur_khz", ccur);
        cluster_items.push(co.finish());
    }
    o.raw("clusters", &arr(&cluster_items));

    let load = read_trim("/proc/loadavg");
    let parts: Vec<&str> = load.split_whitespace().collect();
    o.f64("load1", parts.first().and_then(|s| s.parse().ok()).unwrap_or(0.0));
    o.f64("load5", parts.get(1).and_then(|s| s.parse().ok()).unwrap_or(0.0));
    o.f64("load15", parts.get(2).and_then(|s| s.parse().ok()).unwrap_or(0.0));

    let temps = read_temperatures();
    let mut temp_items = Vec::new();
    for t in &temps {
        let mut to = Obj::new();
        to.text("name", &t.name);
        to.f64("temp_c", t.temp_c);
        temp_items.push(to.finish());
    }
    o.raw("temperatures", &arr(&temp_items));

    o.finish()
}
