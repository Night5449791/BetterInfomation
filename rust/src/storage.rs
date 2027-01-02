use crate::json::{arr, Obj};
use crate::util::run;

struct Entry {
    filesystem: String,
    mount: String,
    total_kb: u64,
    used_kb: u64,
    avail_kb: u64,
    percent: u64,
}

fn entry_json(e: &Entry, mount_override: Option<&str>) -> String {
    let mut o = Obj::new();
    o.text("filesystem", &e.filesystem);
    o.text("mount", mount_override.unwrap_or(&e.mount));
    o.u64("total_kb", e.total_kb);
    o.u64("used_kb", e.used_kb);
    o.u64("avail_kb", e.avail_kb);
    o.u64("percent", e.percent);
    o.finish()
}

pub fn build() -> String {
    let text = run("df -k 2>/dev/null");
    let mut entries: Vec<Entry> = Vec::new();
    for line in text.lines() {
        let cols: Vec<&str> = line.split_whitespace().collect();
        if cols.len() < 6 {
            continue;
        }
        let total: u64 = match cols[1].parse() {
            Ok(v) => v,
            Err(_) => continue,
        };
        let used: u64 = cols[2].parse().unwrap_or(0);
        let avail: u64 = cols[3].parse().unwrap_or(0);
        let percent: u64 = cols[4].trim_end_matches('%').parse().unwrap_or(0);
        let mount = cols[5..].join(" ");
        if total == 0 {
            continue;
        }
        entries.push(Entry {
            filesystem: cols[0].to_string(),
            mount,
            total_kb: total,
            used_kb: used,
            avail_kb: avail,
            percent,
        });
    }

    let mut items: Vec<String> = Vec::new();

    // Primary storage: the biggest /dev/block mount (the /data userdata partition).
    let mut data_idx: Option<usize> = None;
    for (i, e) in entries.iter().enumerate() {
        if e.filesystem.starts_with("/dev/block/") || e.filesystem.starts_with("/dev/fuse") {
            match data_idx {
                None => data_idx = Some(i),
                Some(j) => {
                    if e.total_kb > entries[j].total_kb {
                        data_idx = Some(i);
                    }
                }
            }
        }
    }
    if let Some(i) = data_idx {
        items.push(entry_json(&entries[i], Some("/data")));
    }

    // A few important read-only system partitions.
    for target in ["/", "/system_ext", "/vendor", "/product", "/odm"] {
        if let Some(e) = entries.iter().find(|e| e.mount == target) {
            items.push(entry_json(e, None));
        }
    }

    arr(&items)
}

pub fn counts() -> String {
    let text = run(
        "pm list packages 2>/dev/null | wc -l; pm list packages -3 2>/dev/null | wc -l; pm list features 2>/dev/null | wc -l",
    );
    let nums: Vec<i64> = text
        .lines()
        .map(|l| l.trim().parse::<i64>().unwrap_or(0))
        .collect();
    let mut o = Obj::new();
    o.i64("packages_total", *nums.first().unwrap_or(&0));
    o.i64("packages_third_party", *nums.get(1).unwrap_or(&0));
    o.i64("features_total", *nums.get(2).unwrap_or(&0));
    o.finish()
}
