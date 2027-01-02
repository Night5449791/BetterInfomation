pub fn escape(s: &str) -> String {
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

pub fn jstr(s: &str) -> String {
    format!("\"{}\"", escape(s))
}

/// Tiny streaming JSON object builder (no external dependencies).
pub struct Obj {
    body: String,
    first: bool,
}

impl Obj {
    pub fn new() -> Self {
        Self {
            body: String::from("{"),
            first: true,
        }
    }

    pub fn raw(&mut self, key: &str, value: &str) {
        if !self.first {
            self.body.push(',');
        }
        self.first = false;
        self.body.push_str(&jstr(key));
        self.body.push(':');
        self.body.push_str(value);
    }

    pub fn text(&mut self, key: &str, value: &str) {
        self.raw(key, &jstr(value));
    }

    pub fn i64(&mut self, key: &str, value: i64) {
        self.raw(key, &value.to_string());
    }

    pub fn u64(&mut self, key: &str, value: u64) {
        self.raw(key, &value.to_string());
    }

    pub fn bool(&mut self, key: &str, value: bool) {
        self.raw(key, if value { "true" } else { "false" });
    }

    pub fn f64(&mut self, key: &str, value: f64) {
        if value.is_finite() {
            let rounded = (value * 100.0).round() / 100.0;
            self.raw(key, &format!("{}", rounded));
        } else {
            self.raw(key, "0");
        }
    }

    pub fn opt_i64(&mut self, key: &str, value: Option<i64>) {
        match value {
            Some(v) => self.i64(key, v),
            None => self.raw(key, "null"),
        }
    }

    pub fn opt_f64(&mut self, key: &str, value: Option<f64>) {
        match value {
            Some(v) => self.f64(key, v),
            None => self.raw(key, "null"),
        }
    }

    pub fn finish(mut self) -> String {
        self.body.push('}');
        self.body
    }
}

pub fn arr(items: &[String]) -> String {
    format!("[{}]", items.join(","))
}
