use crate::json::{arr, Obj};
use crate::util::run;

fn parse_wh(s: &str) -> (i64, i64) {
    let t = s.trim();
    if let Some((a, b)) = t.split_once('x') {
        (
            a.trim().parse().unwrap_or(0),
            b.trim().parse().unwrap_or(0),
        )
    } else {
        (0, 0)
    }
}

fn num_after_i64(hay: &str, needle: &str) -> Option<i64> {
    let i = hay.find(needle)?;
    let rest = hay[i + needle.len()..].trim_start();
    let end = rest
        .find(|c: char| !c.is_ascii_digit())
        .unwrap_or(rest.len());
    rest[..end].parse::<i64>().ok()
}

fn num_after_f64(hay: &str, needle: &str) -> Option<f64> {
    let i = hay.find(needle)?;
    let rest = hay[i + needle.len()..].trim_start();
    let end = rest
        .find(|c: char| !(c.is_ascii_digit() || c == '.' || c == '-'))
        .unwrap_or(rest.len());
    rest[..end].parse::<f64>().ok()
}

fn int_list_after(hay: &str, needle: &str) -> Vec<i64> {
    let mut out = Vec::new();
    if let Some(i) = hay.find(needle) {
        let rest = &hay[i + needle.len()..];
        if let Some(end) = rest.find(']') {
            for part in rest[..end].split(',') {
                if let Ok(v) = part.trim().parse::<i64>() {
                    out.push(v);
                }
            }
        }
    }
    out
}

fn fps_values(hay: &str) -> Vec<i64> {
    let mut out = Vec::new();
    let mut rest = hay;
    while let Some(i) = rest.find("fps=") {
        let after = &rest[i + 4..];
        let end = after
            .find(|c: char| !(c.is_ascii_digit() || c == '.'))
            .unwrap_or(after.len());
        if let Ok(v) = after[..end].parse::<f64>() {
            out.push(v.round() as i64);
        }
        rest = after;
    }
    out
}

/// Parses "density 480, 387.43 x 390.021 dpi" -> (density, xdpi, ydpi)
fn parse_panel_metrics(line: &str) -> (i64, f64, f64) {
    let mut pos = 0usize;
    while let Some(i) = line[pos..].find("density ") {
        let start = pos + i + 8;
        let rest = &line[start..];
        let end = rest
            .find(|c: char| !c.is_ascii_digit())
            .unwrap_or(rest.len());
        if end == 0 {
            pos = start;
            continue;
        }
        let dpi: i64 = rest[..end].parse().unwrap_or(0);
        let after = &rest[end..];
        if let Some(a) = after.strip_prefix(", ") {
            if let Some((xs, ys)) = a.split_once(" x ") {
                let xend = xs
                    .find(|c: char| !(c.is_ascii_digit() || c == '.'))
                    .unwrap_or(xs.len());
                let yend = ys
                    .find(|c: char| !(c.is_ascii_digit() || c == '.'))
                    .unwrap_or(ys.len());
                let x: f64 = xs[..xend].parse().unwrap_or(0.0);
                let y: f64 = ys[..yend].parse().unwrap_or(0.0);
                if x > 0.0 && y > 0.0 {
                    return (dpi, x, y);
                }
            }
        }
        pos = start;
    }
    (0, 0.0, 0.0)
}

pub fn build() -> String {
    let mut physical_w = 0i64;
    let mut physical_h = 0i64;
    let mut override_w = 0i64;
    let mut override_h = 0i64;

    let wm_size = run("wm size");
    for line in wm_size.lines() {
        let l = line.trim();
        if let Some(rest) = l.strip_prefix("Physical size:") {
            let (w, h) = parse_wh(rest);
            physical_w = w;
            physical_h = h;
        } else if let Some(rest) = l.strip_prefix("Override size:") {
            let (w, h) = parse_wh(rest);
            override_w = w;
            override_h = h;
        }
    }

    let mut density = 0i64;
    let mut override_density = 0i64;
    let wm_density = run("wm density");
    for line in wm_density.lines() {
        let l = line.trim();
        if let Some(rest) = l.strip_prefix("Physical density:") {
            density = rest.trim().parse().unwrap_or(0);
        } else if let Some(rest) = l.strip_prefix("Override density:") {
            override_density = rest.trim().parse().unwrap_or(0);
        }
    }

    let disp = run("dumpsys display");
    let internal_line = disp
        .lines()
        .find(|l| l.contains("DisplayDeviceInfo{") && l.contains("type INTERNAL"))
        .or_else(|| disp.lines().find(|l| l.contains("DisplayDeviceInfo{")))
        .unwrap_or("");

    let mut render_fps = 0.0f64;
    if let Some(v) = num_after_f64(internal_line, "renderFrameRate ") {
        render_fps = v;
    }
    let (panel_density, xdpi, ydpi) = parse_panel_metrics(internal_line);
    if density == 0 {
        density = panel_density;
    }

    let mut supported = fps_values(internal_line);
    supported.sort_unstable();
    supported.dedup();
    supported.reverse();

    let hdr_types = int_list_after(internal_line, "mSupportedHdrTypes=[");
    let hdr_max_luminance = num_after_f64(internal_line, "mMaxLuminance=").unwrap_or(0.0);

    let override_line = disp
        .lines()
        .find(|l| l.contains("mOverrideDisplayInfo=DisplayInfo"))
        .unwrap_or("");
    let logical_density = {
        let parsed = num_after_i64(override_line, "density ").unwrap_or(0);
        if parsed > 0 {
            parsed
        } else if override_density > 0 {
            override_density
        } else {
            density
        }
    };

    let peak_setting = run("settings get system peak_refresh_rate")
        .trim()
        .parse::<f64>()
        .unwrap_or(0.0);
    let min_setting = run("settings get system min_refresh_rate")
        .trim()
        .parse::<f64>()
        .unwrap_or(0.0);
    let brightness_setting = run("settings get system screen_brightness")
        .trim()
        .parse::<i64>()
        .unwrap_or(-1);

    let refresh_hz = if render_fps > 0.0 {
        render_fps
    } else {
        peak_setting
    };
    let mut refresh_max = supported.first().copied().unwrap_or(0);
    if peak_setting > 0.0 && peak_setting.round() as i64 > refresh_max {
        refresh_max = peak_setting.round() as i64;
    }
    if refresh_max == 0 && refresh_hz > 0.0 {
        refresh_max = refresh_hz.round() as i64;
    }

    let width = if override_w > 0 { override_w } else { physical_w };
    let height = if override_h > 0 { override_h } else { physical_h };

    let mut size_inches = 0.0f64;
    if physical_w > 0 && physical_h > 0 && xdpi > 0.0 && ydpi > 0.0 {
        let w = physical_w as f64;
        let h = physical_h as f64;
        size_inches = (w * w + h * h).sqrt() / ((xdpi + ydpi) / 2.0);
    }

    let brightness_percent = if brightness_setting >= 0 {
        ((brightness_setting.min(255) as f64) * 100.0 / 255.0).round() as i64
    } else {
        -1
    };

    let supported_items: Vec<String> = supported.iter().map(|v| v.to_string()).collect();
    let hdr_items: Vec<String> = hdr_types.iter().map(|v| v.to_string()).collect();

    let mut o = Obj::new();
    o.i64("width", width);
    o.i64("height", height);
    o.i64("physical_width", physical_w);
    o.i64("physical_height", physical_h);
    o.i64("density_dpi", density);
    o.i64("logical_density_dpi", logical_density);
    o.f64("xdpi", xdpi);
    o.f64("ydpi", ydpi);
    o.f64("size_inches", size_inches);
    o.f64("refresh_hz", refresh_hz);
    o.i64("refresh_max", refresh_max);
    o.raw("refresh_supported", &arr(&supported_items));
    o.f64("peak_refresh", peak_setting);
    o.f64("min_refresh", min_setting);
    o.raw("hdr_types", &arr(&hdr_items));
    o.f64("hdr_max_luminance", hdr_max_luminance);
    o.i64("brightness_setting", brightness_setting);
    o.i64("brightness_percent", brightness_percent);
    o.finish()
}
