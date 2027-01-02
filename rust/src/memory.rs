use std::fs;

use crate::json::Obj;

fn meminfo(text: &str, key: &str) -> u64 {
    for line in text.lines() {
        if let Some(rest) = line.strip_prefix(key) {
            if !rest.starts_with(':') {
                continue;
            }
            let rest = rest.trim_start_matches(':').trim();
            return rest
                .split_whitespace()
                .next()
                .and_then(|v| v.parse::<u64>().ok())
                .unwrap_or(0);
        }
    }
    0
}

pub fn build() -> String {
    let text = fs::read_to_string("/proc/meminfo").unwrap_or_default();
    let total = meminfo(&text, "MemTotal");
    let free = meminfo(&text, "MemFree");
    let available = {
        let v = meminfo(&text, "MemAvailable");
        if v == 0 {
            free
        } else {
            v
        }
    };
    let buffers = meminfo(&text, "Buffers");
    let cached_raw = meminfo(&text, "Cached");
    let sreclaimable = meminfo(&text, "SReclaimable");
    let swap_total = meminfo(&text, "SwapTotal");
    let swap_free = meminfo(&text, "SwapFree");

    let mut o = Obj::new();
    o.u64("total_kb", total);
    o.u64("free_kb", free);
    o.u64("available_kb", available);
    o.u64("used_kb", total.saturating_sub(available));
    o.u64("buffers_kb", buffers);
    o.u64("cached_kb", cached_raw + sreclaimable);
    o.u64("swap_total_kb", swap_total);
    o.u64("swap_free_kb", swap_free);
    o.u64("swap_used_kb", swap_total.saturating_sub(swap_free));
    o.finish()
}
