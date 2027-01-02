use crate::json::Obj;
use crate::util::run;

pub struct Props {
    pub items: Vec<(String, String)>,
}

impl Props {
    pub fn load() -> Props {
        let text = run("getprop");
        let mut items = Vec::new();
        for line in text.lines() {
            let l = line.trim();
            if !l.starts_with('[') {
                continue;
            }
            if let Some(i) = l.find("]: [") {
                let key = l[1..i].to_string();
                let rest = &l[i + 4..];
                let value = rest.strip_suffix(']').unwrap_or(rest).to_string();
                items.push((key, value));
            }
        }
        Props { items }
    }

    pub fn get(&self, key: &str) -> &str {
        for (k, v) in &self.items {
            if k == key {
                return v.as_str();
            }
        }
        ""
    }

    pub fn json(&self) -> String {
        let mut o = Obj::new();
        for (k, v) in &self.items {
            o.text(k, v);
        }
        o.finish()
    }
}
