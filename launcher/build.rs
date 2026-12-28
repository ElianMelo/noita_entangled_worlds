fn main() {
    if std::env::var("CARGO_CFG_TARGET_OS").unwrap() == "windows" {
        let mut res = winresource::WindowsResource::new();
        res.set_icon("../noita_proxy/assets/icon.ico");
        res.compile().unwrap();
    }
}
