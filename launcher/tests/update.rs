//! Runs the launcher against a local server and fake Noita folders.
#![cfg(windows)]

use std::{
    collections::HashMap,
    fs,
    io::{BufRead, BufReader, Cursor, Write},
    net::TcpListener,
    path::Path,
    process::{Command, Stdio},
    sync::{Arc, Mutex, atomic::Ordering},
    thread,
    time::{Duration, Instant},
};

use eframe::egui::{
    Context, Event, Modifiers, PointerButton, Pos2, RawInput, Rect, Shape, pos2, vec2,
};
use noita_ew_launcher::{
    app::App,
    install::Install,
    release::{LAUNCHER_EXE, MOD_ZIP, PROXY_ZIP, Progress, Source, sha256},
    version::Version,
};
use tempfile::TempDir;
use zip::{ZipWriter, write::SimpleFileOptions};

type Files = Arc<Mutex<HashMap<String, Vec<u8>>>>;

/// Serves the files the same way GitHub does, also counts requests.
struct Server {
    url: String,
    source: Source,
    files: Files,
    requests: Arc<Mutex<Vec<String>>>,
}

impl Server {
    fn new() -> Self {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let url = format!("http://{}", listener.local_addr().unwrap());
        let files = Files::default();
        let requests: Arc<Mutex<Vec<String>>> = Arc::default();
        let (served, log) = (files.clone(), requests.clone());
        thread::spawn(move || {
            for stream in listener.incoming() {
                let mut stream = stream.unwrap();
                let mut lines = BufReader::new(stream.try_clone().unwrap()).lines();
                let request = lines.next().unwrap().unwrap();
                while lines.next().is_some_and(|l| l.is_ok_and(|l| !l.is_empty())) {}
                let path = request.split(' ').nth(1).unwrap().to_string();
                let file = served.lock().unwrap().get(&path).cloned();
                log.lock().unwrap().push(path);
                let (status, body) = match file {
                    Some(body) => ("200 OK", body),
                    None => ("404 Not Found", Vec::new()),
                };
                let len = body.len();
                let head = format!(
                    "HTTP/1.1 {status}\r\nContent-Length: {len}\r\nConnection: close\r\n\r\n"
                );
                stream.write_all(head.as_bytes()).ok();
                stream.write_all(&body).ok();
            }
        });
        Self {
            source: Source::from_url(url.clone()).unwrap(),
            url,
            files,
            requests,
        }
    }

    fn put(&self, path: &str, data: Vec<u8>) {
        self.files.lock().unwrap().insert(path.to_string(), data);
    }

    fn publish(&self, version: &str, proxy: Vec<u8>, ew_mod: Vec<u8>) {
        let info = |d: &[u8]| format!(r#"{{"size":{},"sha256":"{}"}}"#, d.len(), sha256(d));
        let manifest = format!(
            r###"{{"version":"{version}","notes":"## What's new\n- **Launcher** added","proxy":{},"mod":{},"launcher":{}}}"###,
            info(&proxy),
            info(&ew_mod),
            info(b"launcher")
        );
        self.put(
            "/releases/latest/download/launcher.json",
            manifest.into_bytes(),
        );
        self.put(&format!("/releases/download/v{version}/{PROXY_ZIP}"), proxy);
        self.put(&format!("/releases/download/v{version}/{MOD_ZIP}"), ew_mod);
    }

    fn update(&self, install: &Install) -> Result<(), String> {
        let manifest = self.source.latest().map_err(|e| format!("{e:#}"))?;
        install
            .update(&self.source, &manifest, &Progress::default(), None)
            .map_err(|e| format!("{e:#}"))
    }
}

fn make_zip(files: &[(&str, &[u8])]) -> Vec<u8> {
    let mut zip = ZipWriter::new(Cursor::new(Vec::new()));
    for (name, data) in files {
        zip.start_file(*name, SimpleFileOptions::default()).unwrap();
        zip.write_all(data).unwrap();
    }
    zip.finish().unwrap().into_inner()
}

fn mod_zip(version: &str, extra: &str) -> Vec<u8> {
    let version = format!("return \"{version}\"");
    make_zip(&[
        ("init.lua", b"-- init"),
        ("ewext.dll", b"dll"),
        (extra, b"extra"),
        ("files/version.lua", version.as_bytes()),
    ])
}

/// A small program with a version that can be used as the proxy, as versions are read from the program itself.
fn program() -> (Vec<u8>, Version) {
    let ping = Path::new(&std::env::var("WINDIR").unwrap()).join("System32/PING.EXE");
    let dir = TempDir::new().unwrap();
    let install = Install {
        noita: dir.path().to_path_buf(),
    };
    fs::create_dir_all(install.proxy_dir()).unwrap();
    fs::copy(&ping, install.proxy_dir().join("noita_proxy.exe")).unwrap();
    assert_eq!(install.proxy_version(), None, "steam_api64.dll is missing");
    fs::write(install.proxy_dir().join("steam_api64.dll"), "").unwrap();
    (fs::read(ping).unwrap(), install.proxy_version().unwrap())
}

fn proxy_zip(exe: &[u8]) -> Vec<u8> {
    make_zip(&[("noita_proxy.exe", exe), ("steam_api64.dll", b"steam")])
}

fn noita() -> (TempDir, Install) {
    let dir = TempDir::new().unwrap();
    fs::write(dir.path().join("noita.exe"), "").unwrap();
    fs::create_dir_all(dir.path().join("mods/other_mod")).unwrap();
    let noita = dir.path().to_path_buf();
    (dir, Install { noita })
}

fn names(dir: &Path) -> Vec<String> {
    let mut names: Vec<String> = fs::read_dir(dir)
        .unwrap()
        .map(|entry| entry.unwrap().file_name().into_string().unwrap())
        .collect();
    names.sort();
    names
}

#[test]
fn installs_updates_and_skips_what_is_up_to_date() {
    let server = Server::new();
    let (exe, version) = program();
    let version_text = version.to_string();
    let (_dir, install) = noita();
    assert_eq!(install.version(), None);

    // Version of the mod doesn't match the proxy, so both can't be played together.
    server.publish(&version_text, proxy_zip(&exe), mod_zip("1.0.0", "a.lua"));
    let error = server.update(&install).unwrap_err();
    assert!(error.contains("isn't complete"), "{error}");
    assert!(!install.mod_dir().exists());

    server.publish(
        &version_text,
        proxy_zip(&exe),
        mod_zip(&version_text, "a.lua"),
    );
    server.update(&install).unwrap();
    assert_eq!(install.version(), Some(version));
    assert_eq!(
        names(&install.noita.join("mods")),
        ["other_mod", "quant.ew"]
    );
    assert_eq!(
        names(&install.proxy_dir()),
        ["noita_proxy.exe", "steam_api64.dll"]
    );

    // Only the mod is outdated: its old files have to go, and files of the proxy have to stay.
    fs::write(
        install.mod_dir().join("files/version.lua"),
        "return \"1.0.0\"",
    )
    .unwrap();
    fs::write(install.proxy_dir().join("ew_log.txt"), "log").unwrap();
    server.publish(
        &version_text,
        proxy_zip(&exe),
        mod_zip(&version_text, "b.lua"),
    );
    server.requests.lock().unwrap().clear();
    server.update(&install).unwrap();
    assert_eq!(install.version(), Some(version));
    assert_eq!(
        names(&install.mod_dir()),
        ["b.lua", "ewext.dll", "files", "init.lua"]
    );
    assert!(install.proxy_dir().join("ew_log.txt").exists());
    let requests = server.requests.lock().unwrap().clone();
    assert_eq!(requests.len(), 2, "{requests:?}");
    assert!(requests[1].ends_with(MOD_ZIP));
}

#[test]
fn a_bad_download_changes_nothing() {
    let (exe, version) = program();
    let version_text = version.to_string();
    let server = Server::new();
    let (_dir, install) = noita();
    fs::create_dir_all(install.mod_dir().join("files")).unwrap();
    fs::write(
        install.mod_dir().join("files/version.lua"),
        "return \"1.0.0\"",
    )
    .unwrap();

    let path = format!("/releases/download/v{version_text}/{MOD_ZIP}");
    let good = mod_zip(&version_text, "a.lua");
    let mut flipped = good.clone();
    flipped[10] ^= 1;
    let longer = [good.as_slice(), b"x"].concat();
    let shorter = good[..good.len() - 1].to_vec();
    for bad in [flipped, longer, shorter] {
        server.publish(&version_text, proxy_zip(&exe), good.clone());
        server.put(&path, bad);
        let error = server.update(&install).unwrap_err();
        assert!(error.contains("damaged"), "{error}");
    }
    server.files.lock().unwrap().remove(&path);
    let error = server.update(&install).unwrap_err();
    assert!(error.contains("404"), "{error}");

    assert_eq!(install.mod_version(), Some(Version([1, 0, 0])));
    assert!(!install.proxy_dir().exists(), "{:?}", install.proxy_dir());
}

#[test]
fn does_not_update_while_running() {
    let (exe, version) = program();
    let version_text = version.to_string();
    let server = Server::new();
    server.publish(
        &version_text,
        proxy_zip(&exe),
        mod_zip(&version_text, "a.lua"),
    );
    let (_dir, install) = noita();
    fs::create_dir_all(install.proxy_dir()).unwrap();
    let proxy = install.proxy_dir().join("noita_proxy.exe");
    fs::write(&proxy, &exe).unwrap();
    assert!(!install.is_proxy_running());

    let mut running = Command::new(&proxy)
        .args(["-n", "60", "127.0.0.1"])
        .stdout(Stdio::null())
        .spawn()
        .unwrap();
    let is_running = install.is_proxy_running();
    let update = server.update(&install);
    let play = install.play();
    running.kill().unwrap();
    running.wait().unwrap();

    assert!(is_running);
    assert!(update.unwrap_err().contains("proxy is running"));
    assert!(play.unwrap_err().to_string().contains("already open"));
    server.update(&install).unwrap();
    assert_eq!(install.version(), Some(version));
}

#[test]
fn recovers_from_an_interrupted_update() {
    let (exe, version) = program();
    let version_text = version.to_string();
    let server = Server::new();
    let (_dir, install) = noita();
    let old = install.proxy_dir().join("mod_update/old");
    fs::create_dir_all(&old).unwrap();
    fs::write(old.join("init.lua"), "old").unwrap();

    server.publish(&version_text, proxy_zip(&exe), make_zip(&[]));
    server.update(&install).unwrap_err();
    assert_eq!(names(&install.mod_dir()), ["init.lua"], "wasn't put back");

    server.publish(
        &version_text,
        proxy_zip(&exe),
        mod_zip(&version_text, "a.lua"),
    );
    server.update(&install).unwrap();
    assert_eq!(install.version(), Some(version));
}

#[test]
#[ignore = "started by launcher_replaces_itself"]
fn child_updates_itself() {
    let source = Source::from_url(std::env::var("CHILD_URL").unwrap()).unwrap();
    let install = Install {
        noita: std::env::var_os("CHILD_NOITA").unwrap().into(),
    };
    let manifest = source.latest().unwrap();
    let exe = std::env::current_exe().unwrap();
    install
        .update(&source, &manifest, &Progress::default(), Some(&exe))
        .unwrap();
}

#[test]
fn launcher_replaces_itself() {
    let (exe, version) = program();
    let version_text = version.to_string();
    let server = Server::new();
    server.publish(
        &version_text,
        proxy_zip(&exe),
        mod_zip(&version_text, "a.lua"),
    );
    server.put(
        &format!("/releases/download/v{version_text}/{LAUNCHER_EXE}"),
        b"launcher".to_vec(),
    );
    let (dir, install) = noita();

    // This test itself plays the role of the launcher.
    let launcher = dir.path().join(LAUNCHER_EXE);
    fs::copy(std::env::current_exe().unwrap(), &launcher).unwrap();
    let output = Command::new(&launcher)
        .args(["--exact", "child_updates_itself", "--ignored"])
        .env("CHILD_URL", &server.url)
        .env("CHILD_NOITA", dir.path())
        .output()
        .unwrap();
    assert!(output.status.success(), "{output:?}");

    assert_eq!(fs::read(&launcher).unwrap(), b"launcher");
    assert_eq!(install.version(), Some(version));
    assert_eq!(
        names(&install.proxy_dir()),
        ["noita_proxy.exe", "steam_api64.dll"]
    );
}

/// Runs a single frame, returns all texts on the screen and where they are.
fn show(ctx: &Context, app: &mut App, events: Vec<Event>) -> Vec<(String, Pos2)> {
    fn collect(shape: &Shape, texts: &mut Vec<(String, Pos2)>) {
        match shape {
            Shape::Text(text) => texts.push((
                text.galley.text().to_string(),
                text.visual_bounding_rect().center(),
            )),
            Shape::Vec(shapes) => shapes.iter().for_each(|s| collect(s, texts)),
            _ => {}
        }
    }
    let input = RawInput {
        screen_rect: Some(Rect::from_min_size(pos2(0.0, 0.0), vec2(600.0, 520.0))),
        events,
        ..Default::default()
    };
    let output = ctx.run(input, |ctx| app.show(ctx));
    let mut texts = Vec::new();
    for clipped in &output.shapes {
        collect(&clipped.shape, &mut texts);
    }
    texts
}

fn wait_for(ctx: &Context, app: &mut App, text: &str) -> Pos2 {
    let start = Instant::now();
    loop {
        let texts = show(ctx, app, Vec::new());
        if let Some((_, pos)) = texts.iter().find(|(t, _)| t == text) {
            return *pos;
        }
        assert!(
            start.elapsed() < Duration::from_secs(20),
            "{text:?} isn't in {texts:?}"
        );
        thread::sleep(Duration::from_millis(10));
    }
}

fn click(ctx: &Context, app: &mut App, pos: Pos2) {
    for pressed in [true, false] {
        let button = Event::PointerButton {
            pos,
            button: PointerButton::Primary,
            pressed,
            modifiers: Modifiers::NONE,
        };
        show(ctx, app, vec![Event::PointerMoved(pos), button]);
    }
}

#[test]
fn window_goes_from_install_to_play() {
    let (exe, version) = program();
    let version_text = version.to_string();
    let server = Server::new();
    server.publish(
        &version_text,
        proxy_zip(&exe),
        mod_zip(&version_text, "a.lua"),
    );
    let (_dir, install) = noita();
    let ctx = Context::default();
    let start = |install: &Install| {
        let source = Some(server.source.clone());
        App::with(&ctx, source, Some(install.clone()), None)
    };

    let mut app = start(&install);
    wait_for(&ctx, &mut app, "Not installed yet");
    wait_for(&ctx, &mut app, "What's new");
    wait_for(&ctx, &mut app, "Launcher added");
    let button = wait_for(&ctx, &mut app, "Install");
    click(&ctx, &mut app, button);
    wait_for(&ctx, &mut app, "Play");
    wait_for(&ctx, &mut app, "You have the latest version");
    assert_eq!(install.version(), Some(version));

    // An older version can be updated, but it doesn't happen without a click.
    let [major, minor, patch] = version.0;
    let newer = Version([major, minor, patch + 1]).to_string();
    server.publish(&newer, make_zip(&[]), make_zip(&[]));
    let mut app = start(&install);
    let button = wait_for(&ctx, &mut app, "Update");
    assert_eq!(install.version(), Some(version));
    // This release is broken: there has to be an error, and the old version has to stay.
    click(&ctx, &mut app, button);
    wait_for(&ctx, &mut app, "Update");
    let texts = show(&ctx, &mut app, Vec::new());
    assert!(
        texts.iter().any(|(t, _)| t.contains("Couldn't install")),
        "{texts:?}"
    );
    assert_eq!(install.version(), Some(version));

    // Without internet it's still possible to play.
    server.files.lock().unwrap().clear();
    let mut app = start(&install);
    wait_for(&ctx, &mut app, "Couldn't check for updates");
    wait_for(&ctx, &mut app, "Play");
}

#[test]
fn progress_reaches_the_total() {
    let (exe, version) = program();
    let version_text = version.to_string();
    let server = Server::new();
    server.publish(
        &version_text,
        proxy_zip(&exe),
        mod_zip(&version_text, "a.lua"),
    );
    let (_dir, install) = noita();
    let progress = Progress::default();
    let manifest = server.source.latest().unwrap();
    install
        .update(&server.source, &manifest, &progress, None)
        .unwrap();
    let total = progress.total.load(Ordering::Relaxed);
    assert_eq!(total, manifest.proxy.size + manifest.ew_mod.size);
    assert_eq!(progress.done.load(Ordering::Relaxed), total);
}
