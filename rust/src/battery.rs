use std::fs;

use crate::json::Obj;
use crate::util::{read_i64, read_trim, run};

fn norm_mah(v: i64) -> i64 {
    if v >= 200_000 {
        v / 1000
    } else {
        v
    }
}

fn norm_ma(v: i64) -> i64 {
    if v.abs() >= 20_000 {
        v / 1000
    } else {
        v
    }
}

fn status_from_code(v: &str) -> String {
    match v.trim() {
        "2" => "Charging".into(),
        "3" => "Discharging".into(),
        "4" => "Not charging".into(),
        "5" => "Full".into(),
        "1" => "Unknown".into(),
        other => other.to_string(),
    }
}

fn health_from_code(v: &str) -> String {
    match v.trim() {
        "2" => "Good".into(),
        "3" => "Overheat".into(),
        "4" => "Dead".into(),
        "5" => "Over voltage".into(),
        "6" => "Failure".into(),
        "7" => "Cold".into(),
        "1" => "Unknown".into(),
        other => other.to_string(),
    }
}

pub fn build() -> String {
    // ---- dumpsys battery (works for both root and shell) ----
    let dump = run("dumpsys battery");
    let mut d_level: i64 = -1;
    let mut d_status_code = String::new();
    let mut d_health_code = String::new();
    let mut d_voltage: i64 = 0;
    let mut d_temp_tenths: i64 = 0;
    let mut d_technology = String::new();
    let mut d_charge_counter: i64 = 0;
    let mut ac = false;
    let mut usb = false;
    let mut wireless = false;
    let mut present = false;
    let mut charge_type = String::new();
    let mut fg_raw_soc: Option<i64> = None;
    let mut fg_raw_true_soc: Option<i64> = None;
    let mut voltage_ocv_mv: Option<i64> = None;
    let mut current_avg_ma: Option<f64> = None;
    for line in dump.lines() {
        let l = line.trim();
        if let Some(v) = l.strip_prefix("level:") {
            d_level = v.trim().parse().unwrap_or(-1);
        } else if let Some(v) = l.strip_prefix("status:") {
            d_status_code = v.trim().to_string();
        } else if let Some(v) = l.strip_prefix("health:") {
            d_health_code = v.trim().to_string();
        } else if let Some(v) = l.strip_prefix("voltage:") {
            d_voltage = v.trim().parse().unwrap_or(0);
        } else if let Some(v) = l.strip_prefix("temperature:") {
            d_temp_tenths = v.trim().parse().unwrap_or(0);
        } else if let Some(v) = l.strip_prefix("technology:") {
            d_technology = v.trim().to_string();
        } else if let Some(v) = l.strip_prefix("Charge counter:") {
            d_charge_counter = v.trim().parse().unwrap_or(0);
        } else if let Some(v) = l.strip_prefix("AC powered:") {
            ac = v.trim() == "true";
        } else if let Some(v) = l.strip_prefix("USB powered:") {
            usb = v.trim() == "true";
        } else if let Some(v) = l.strip_prefix("Wireless powered:") {
            wireless = v.trim() == "true";
        } else if let Some(v) = l.strip_prefix("present:") {
            present = v.trim() == "true";
        }
    }

    // ---- choose a readable power_supply sysfs directory ----
    let mut candidates: Vec<String> = vec![
        "/sys/class/power_supply/battery".to_string(),
        "/sys/class/power_supply/mtk_battery".to_string(),
    ];
    if let Ok(rd) = fs::read_dir("/sys/class/power_supply") {
        for e in rd.flatten() {
            let p = e.path();
            let type_text = fs::read_to_string(p.join("type")).unwrap_or_default();
            if type_text.to_lowercase().contains("battery") {
                if let Some(s) = p.to_str() {
                    let s = s.to_string();
                    if !candidates.contains(&s) {
                        candidates.push(s);
                    }
                }
            }
        }
    }
    let mut sys_dir: Option<String> = None;
    for d in &candidates {
        if fs::read_to_string(format!("{}/capacity", d)).is_ok() {
            sys_dir = Some(d.clone());
            break;
        }
    }

    let mut level = d_level;
    let mut status = String::new();
    let mut health = String::new();
    let mut technology = String::new();
    let mut voltage_mv = 0i64;
    let mut temp_tenths = 0i64;
    let mut cycle: Option<i64> = None;
    let mut charge_full: Option<i64> = None;
    let mut charge_design: Option<i64> = None;
    let mut charge_counter: Option<i64> = None;
    let mut current_ma: Option<i64> = None;

    if let Some(ref dir) = sys_dir {
        let d = dir.as_str();
        let cap = read_i64(&format!("{}/capacity", d));
        if let Some(v) = cap {
            if (0..=100).contains(&v) {
                level = v;
            }
        }
        status = read_trim(&format!("{}/status", d));
        health = read_trim(&format!("{}/health", d));
        technology = read_trim(&format!("{}/technology", d));

        if let Some(mut v) = read_i64(&format!("{}/voltage_now", d)) {
            if v > 10_000 {
                v /= 1000;
            }
            voltage_mv = v;
        }
        if let Some(v) = read_i64(&format!("{}/temp", d)) {
            temp_tenths = v;
        }
        if let Some(v) = read_i64(&format!("{}/cycle_count", d)) {
            if v > 0 {
                cycle = Some(v);
            }
        }
        if let Some(v) = read_i64(&format!("{}/charge_full", d)) {
            let m = norm_mah(v);
            if m > 100 {
                charge_full = Some(m);
            }
        }
        if let Some(v) = read_i64(&format!("{}/charge_full_design", d)) {
            let m = norm_mah(v);
            // Some OEM kernels expose a bogus design value; only keep plausible ones.
            let plausible = if let Some(full) = charge_full {
                full > 0 && m as f64 >= full as f64 * 0.5 && m as f64 <= full as f64 * 2.0
            } else {
                m >= 500 && m <= 20_000
            };
            if plausible {
                charge_design = Some(m);
            }
        }
        if let Some(v) = read_i64(&format!("{}/charge_counter", d)) {
            let m = norm_mah(v);
            if m > 0 {
                charge_counter = Some(m);
            }
        }
        if let Some(v) = read_i64(&format!("{}/current_now", d)) {
            current_ma = Some(norm_ma(v));
        }
        // Root-only extras exposed by MTK/Qualcomm gauge drivers.
        charge_type = read_trim(&format!("{}/charge_type", d));
        fg_raw_soc = read_i64(&format!("{}/fg_raw_soc", d));
        fg_raw_true_soc = read_i64(&format!("{}/fg_raw_true_soc", d));
        if let Some(mut v) = read_i64(&format!("{}/voltage_ocv", d)) {
            if v > 10_000 {
                v /= 1000;
            }
            if v > 0 {
                voltage_ocv_mv = Some(v);
            }
        }
        if let Some(v) = read_i64(&format!("{}/current_avg", d)) {
            current_avg_ma = Some(if v.abs() >= 1000 {
                v as f64 / 1000.0
            } else {
                v as f64
            });
        }
    }

    // Some MTK kernels expose a bogus charge_full_design on the battery node;
    // the fuel gauge reports the real design capacity (in 0.1 mAh units).
    if charge_design.is_none() {
        if let Some(v) = read_i64("/sys/class/power_supply/mtk-gauge/energy_full_design") {
            if v > 0 {
                let m = (v + 5) / 10;
                let plausible = if let Some(full) = charge_full {
                    full > 0 && m as f64 >= full as f64 * 0.5 && m as f64 <= full as f64 * 2.0
                } else {
                    m >= 500 && m <= 20_000
                };
                if plausible {
                    charge_design = Some(m);
                }
            }
        }
    }

    if level < 0 {
        level = -1;
    }
    if status.is_empty() {
        status = status_from_code(&d_status_code);
    }
    if health.is_empty() {
        health = health_from_code(&d_health_code);
    }
    if technology.is_empty() {
        technology = d_technology;
    }
    if voltage_mv == 0 {
        voltage_mv = d_voltage;
    }
    if temp_tenths == 0 {
        temp_tenths = d_temp_tenths;
    }
    if charge_counter.is_none() && d_charge_counter > 0 {
        charge_counter = Some(norm_mah(d_charge_counter));
    }

    let mut o = Obj::new();
    o.i64("level", level);
    o.text("status", &status);
    o.text("health", &health);
    o.text("technology", &technology);
    o.i64("voltage_mv", voltage_mv);
    o.f64("temperature_c", temp_tenths as f64 / 10.0);
    o.opt_i64("cycle_count", cycle);
    o.opt_i64("charge_full_mah", charge_full);
    o.opt_i64("charge_design_mah", charge_design);
    o.opt_i64("charge_counter_mah", charge_counter);
    o.opt_i64("current_ma", current_ma);
    o.text("charge_type", &charge_type);
    o.opt_i64("fg_raw_soc", fg_raw_soc);
    o.opt_i64("fg_raw_true_soc", fg_raw_true_soc);
    o.opt_i64("voltage_ocv_mv", voltage_ocv_mv);
    o.opt_f64("current_avg_ma", current_avg_ma);
    o.bool("ac_powered", ac);
    o.bool("usb_powered", usb);
    o.bool("wireless_powered", wireless);
    o.bool("present", present);
    o.finish()
}
