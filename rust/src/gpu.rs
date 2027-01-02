use crate::json::Obj;
use crate::props::Props;
use crate::util::run;

pub fn build(p: &Props) -> String {
    let sf = run("dumpsys SurfaceFlinger 2>/dev/null");
    let mut vendor = String::new();
    let mut renderer = String::new();
    let mut version = String::new();
    let mut found = false;
    for line in sf.lines() {
        let t = line.trim();
        if let Some(rest) = t.strip_prefix("GLES:") {
            let parts: Vec<&str> = rest.split(',').map(|s| s.trim()).collect();
            if parts.len() >= 3 {
                vendor = parts[0].to_string();
                renderer = parts[1].to_string();
                version = parts[2..].join(", ");
                found = true;
                break;
            }
        }
    }

    let mut o = Obj::new();
    o.bool("available", found);
    o.text("vendor", &vendor);
    o.text("renderer", &renderer);
    o.text("version", &version);
    o.text("egl_driver", p.get("ro.hardware.egl"));
    o.text("vulkan_driver", p.get("ro.hardware.vulkan"));
    o.finish()
}
