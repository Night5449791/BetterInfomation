use crate::json::{arr, Obj};
use crate::util::run;

pub fn build() -> String {
    let text = run("dumpsys sensorservice 2>/dev/null");
    let mut lines = text.lines().peekable();
    let mut items: Vec<String> = Vec::new();

    while let Some(line) = lines.next() {
        let t = line.trim();
        if !t.starts_with("0x") || !t.contains("| type:") {
            continue;
        }
        let body = match t.find(") ") {
            Some(i) => &t[i + 2..],
            None => continue,
        };
        let parts: Vec<&str> = body.split('|').map(|s| s.trim()).collect();
        if parts.len() < 4 {
            continue;
        }
        let name = parts[0];
        let vendor = parts[1];
        let version = parts[2].strip_prefix("ver:").unwrap_or(parts[2]).trim();
        let type_part = parts[3].strip_prefix("type:").unwrap_or(parts[3]).trim();
        let (sensor_type, code) = match type_part.rfind('(') {
            Some(i) if type_part.ends_with(')') => {
                let ty = type_part[..i].trim().to_string();
                let code = type_part[i + 1..type_part.len() - 1]
                    .parse::<i64>()
                    .unwrap_or(-1);
                (ty, code)
            }
            _ => (type_part.to_string(), -1),
        };

        let mut wakeup = false;
        let mut max_rate = 0.0f64;
        if let Some(next) = lines.peek() {
            let n = *next;
            if n.contains("maxRate=") || n.contains("minRate=") || n.contains("wakeUp") {
                lines.next();
                // "non-wakeUp" also ends with "wakeUp" — guard against that.
                wakeup = n.contains("wakeUp") && !n.contains("non-wakeUp");
                if let Some(i) = n.find("maxRate=") {
                    let rest = &n[i + 8..];
                    let end = rest
                        .find(|c: char| !(c.is_ascii_digit() || c == '.'))
                        .unwrap_or(rest.len());
                    max_rate = rest[..end].parse::<f64>().unwrap_or(0.0);
                }
            }
        }

        let mut o = Obj::new();
        o.text("name", name);
        o.text("vendor", vendor);
        o.text("version", version);
        o.text("type", &sensor_type);
        o.i64("code", code);
        o.bool("wakeup", wakeup);
        o.f64("max_rate_hz", max_rate);
        items.push(o.finish());
    }

    arr(&items)
}
