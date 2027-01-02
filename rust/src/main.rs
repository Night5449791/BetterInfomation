mod battery;
mod cpu;
mod device;
mod display;
mod drivers;
mod gpu;
mod json;
mod memory;
mod network;
mod props;
mod sensors;
mod storage;
mod util;

use std::env;
use std::fs;
use std::process::exit;

use json::{jstr, Obj};

const LABEL_FILE: &str = "/data/local/tmp/betterinfo_label";

fn hex_decode(hex: &str) -> Option<Vec<u8>> {
    let bytes = hex.as_bytes();
    if bytes.len() % 2 != 0 {
        return None;
    }
    let mut out = Vec::with_capacity(bytes.len() / 2);
    let val = |c: u8| -> Option<u8> {
        match c {
            b'0'..=b'9' => Some(c - b'0'),
            b'a'..=b'f' => Some(c - b'a' + 10),
            b'A'..=b'F' => Some(c - b'A' + 10),
            _ => None,
        }
    };
    let mut i = 0;
    while i < bytes.len() {
        let hi = val(bytes[i])?;
        let lo = val(bytes[i + 1])?;
        out.push((hi << 4) | lo);
        i += 2;
    }
    Some(out)
}

fn set_label(hex: &str) -> i32 {
    let bytes = match hex_decode(hex) {
        Some(b) => b,
        None => {
            println!("{{\"ok\":false,\"error\":\"invalid hex\"}}");
            return 1;
        }
    };
    if bytes.len() > 128 {
        println!("{{\"ok\":false,\"error\":\"label too long\"}}");
        return 1;
    }
    let text = match String::from_utf8(bytes) {
        Ok(t) => t,
        Err(_) => {
            println!("{{\"ok\":false,\"error\":\"invalid utf-8\"}}");
            return 1;
        }
    };
    if let Err(e) = fs::write(LABEL_FILE, text.as_bytes()) {
        println!("{{\"ok\":false,\"error\":{}}}", jstr(&e.to_string()));
        return 1;
    }
    use std::os::unix::fs::PermissionsExt;
    let _ = fs::set_permissions(LABEL_FILE, fs::Permissions::from_mode(0o644));
    let mut o = Obj::new();
    o.bool("ok", true);
    o.text("label", &text);
    println!("{}", o.finish());
    0
}

fn collect() -> String {
    let uid = util::euid();
    let ts = util::now();
    let p = props::Props::load();

    let mut root = Obj::new();
    root.u64("schema", 3);
    root.u64("timestamp", ts);

    let mut priv_obj = Obj::new();
    priv_obj.u64("uid", uid as u64);
    priv_obj.text(
        "user",
        if uid == 0 {
            "root"
        } else if uid == 2000 {
            "shell"
        } else {
            "app"
        },
    );
    root.raw("privilege", &priv_obj.finish());
    root.text("label", &util::read_trim(LABEL_FILE));

    root.raw("device", &device::build(&p, ts));
    root.raw("cpu", &cpu::build(&p));
    root.raw("gpu", &gpu::build(&p));
    root.raw("memory", &memory::build());
    root.raw("storage", &storage::build());
    root.raw("battery", &battery::build());
    root.raw("display", &display::build());
    root.raw("network", &network::build(&p));
    root.raw("sensors", &sensors::build());
    root.raw("drivers", &drivers::build());
    root.raw("counts", &storage::counts());
    root.raw("props", &p.json());

    root.finish()
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let uid = util::euid();
    if uid != 0 && uid != 2000 {
        let mut o = Obj::new();
        o.text("error", "refused: need root (uid 0) or shell (uid 2000)");
        o.u64("uid", uid as u64);
        println!("{}", o.finish());
        exit(2);
    }

    if args.len() >= 3 && args[1] == "--set-label-hex" {
        exit(set_label(&args[2]));
    }

    println!("{}", collect());
}
