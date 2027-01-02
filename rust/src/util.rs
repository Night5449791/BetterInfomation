use std::fs;
use std::os::unix::fs::MetadataExt;
use std::process::{Command, Stdio};
use std::time::{SystemTime, UNIX_EPOCH};

pub fn euid() -> u32 {
    fs::metadata("/proc/self").map(|m| m.uid()).unwrap_or(u32::MAX)
}

/// Run a command through the system shell and return trimmed stdout.
pub fn run(cmd: &str) -> String {
    for sh in ["/system/bin/sh", "/bin/sh"] {
        if let Ok(out) = Command::new(sh)
            .arg("-c")
            .arg(cmd)
            .stdin(Stdio::null())
            .output()
        {
            let s = String::from_utf8_lossy(&out.stdout).trim_end().to_string();
            if !s.is_empty() || out.status.success() {
                return s;
            }
        }
    }
    String::new()
}

pub fn read_trim(path: &str) -> String {
    fs::read_to_string(path)
        .map(|s| s.trim().to_string())
        .unwrap_or_default()
}

pub fn read_i64(path: &str) -> Option<i64> {
    read_trim(path).parse::<i64>().ok()
}

pub fn read_u64(path: &str) -> Option<u64> {
    read_trim(path).parse::<u64>().ok()
}

pub fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

pub fn first_nonempty<'a>(vals: &[&'a str]) -> &'a str {
    for v in vals {
        if !v.is_empty() {
            return v;
        }
    }
    ""
}
