use crate::json::Obj;
use crate::props::Props;
use crate::util::{first_nonempty, read_trim, run};

pub fn build(p: &Props, timestamp: u64) -> String {
    let mut o = Obj::new();

    o.text(
        "manufacturer",
        first_nonempty(&[
            p.get("ro.product.manufacturer"),
            p.get("ro.product.vendor.manufacturer"),
            p.get("ro.product.brand"),
        ]),
    );
    o.text("brand", p.get("ro.product.brand"));
    o.text(
        "model",
        first_nonempty(&[p.get("ro.product.model"), p.get("ro.product.vendor.model")]),
    );
    o.text(
        "market_name",
        first_nonempty(&[
            p.get("ro.vivo.market.name"),
            p.get("ro.product.marketname"),
            p.get("ro.product.odm.marketname"),
        ]),
    );
    o.text(
        "device",
        first_nonempty(&[p.get("ro.product.device"), p.get("ro.product.vendor.device")]),
    );
    o.text("product", p.get("ro.product.name"));
    o.text("board", p.get("ro.product.board"));
    o.text("hardware", p.get("ro.hardware"));
    o.text(
        "serial",
        first_nonempty(&[p.get("ro.serialno"), p.get("ro.boot.serialno")]),
    );

    o.text("android", p.get("ro.build.version.release"));
    o.text("sdk", p.get("ro.build.version.sdk"));
    o.text("security_patch", p.get("ro.build.version.security_patch"));
    o.text("build_id", p.get("ro.build.id"));
    o.text("display_id", p.get("ro.build.display.id"));
    o.text("incremental", p.get("ro.build.version.incremental"));
    o.text("build_type", p.get("ro.build.type"));
    o.text("build_tags", p.get("ro.build.tags"));
    o.text("build_date", p.get("ro.build.date"));
    o.u64(
        "build_date_utc",
        p.get("ro.build.date.utc").parse::<u64>().unwrap_or(0),
    );
    o.text("fingerprint", p.get("ro.build.fingerprint"));
    o.text("bootloader", p.get("ro.bootloader"));
    o.text("baseband", p.get("gsm.version.baseband"));

    o.text("abi", p.get("ro.product.cpu.abi"));
    o.text("abi_list", p.get("ro.product.cpu.abilist"));
    o.text("abi32_list", p.get("ro.product.cpu.abilist32"));
    o.text("abi64_list", p.get("ro.product.cpu.abilist64"));
    o.text(
        "locale",
        first_nonempty(&[p.get("persist.sys.locale"), p.get("ro.product.locale")]),
    );
    o.text("timezone", p.get("persist.sys.timezone"));

    o.text(
        "oem_name",
        first_nonempty(&[
            p.get("ro.vivo.os.build.display.id"),
            p.get("ro.mi.os.version.name"),
            p.get("ro.miui.ui.version.name"),
            p.get("ro.build.version.opporom"),
            p.get("ro.build.version.oplusrom"),
            p.get("ro.build.version.emui"),
            p.get("ro.build.version.oneui"),
        ]),
    );

    o.text("selinux", &run("getenforce"));
    o.text("kernel_release", &run("uname -r"));
    o.text("kernel_version", &run("uname -v"));
    o.text("kernel_arch", &run("uname -m"));
    o.text("kernel_full", &run("uname -a"));

    o.text("verified_boot", p.get("ro.boot.verifiedbootstate"));
    o.text(
        "device_state",
        first_nonempty(&[
            p.get("ro.boot.vbmeta.device_state"),
            p.get("ro.boot.flash.locked"),
        ]),
    );
    o.text("treble", p.get("ro.treble.enabled"));
    o.text("ab_update", p.get("ro.build.ab_update"));
    o.text("dynamic_partitions", p.get("ro.boot.dynamic_partitions"));
    o.text("crypto_state", p.get("ro.crypto.state"));
    o.text("crypto_type", p.get("ro.crypto.type"));
    o.text("debuggable", p.get("ro.debuggable"));
    o.u64(
        "page_size",
        run("getconf PAGE_SIZE").trim().parse::<u64>().unwrap_or(0),
    );

    let uptime = read_trim("/proc/uptime")
        .split_whitespace()
        .next()
        .and_then(|s| s.parse::<f64>().ok())
        .map(|s| s as u64)
        .unwrap_or(0);
    o.u64("uptime_seconds", uptime);
    o.u64("boot_time", timestamp.saturating_sub(uptime));

    o.finish()
}
