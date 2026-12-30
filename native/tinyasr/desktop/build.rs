fn main() {
    println!("cargo:rerun-if-changed=src/mic.c");
    cc::Build::new().file("src/mic.c").include("miniaudio").opt_level(2).warnings(false).compile("notelink_mic");
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("macos") {
        // Flutter renames the library when it goes into the app.
        println!("cargo:rustc-link-arg=-Wl,-headerpad_max_install_names");
        for framework in ["CoreFoundation", "CoreAudio", "AudioToolbox"] {
            println!("cargo:rustc-link-lib=framework={framework}");
        }
    }
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        println!("cargo:rustc-link-lib=ole32");
    }
}
