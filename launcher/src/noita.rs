//! Finds the folder that Noita is installed to.

use std::{
    fs,
    path::{Path, PathBuf},
};

use directories::ProjectDirs;
use serde::Deserialize;

const STEAM_NOITA: &str = "steamapps/common/Noita";

pub fn is_noita_dir(path: &Path) -> bool {
    path.join("noita.exe").is_file()
}

/// Settings of the proxy are in the same folder.
fn config_dir() -> Option<PathBuf> {
    ProjectDirs::from("", "quant", "entangledworlds").map(|dirs| dirs.config_dir().to_path_buf())
}

fn picked_path_file() -> Option<PathBuf> {
    Some(config_dir()?.join("launcher_noita_path.txt"))
}

/// Remembers the folder that was picked by the user.
pub fn save_picked_dir(noita: &Path) -> std::io::Result<()> {
    let Some(file) = picked_path_file() else {
        return Ok(());
    };
    fs::create_dir_all(file.parent().expect("is inside of the config dir"))?;
    fs::write(file, noita.to_string_lossy().as_bytes())
}

pub fn find_noita() -> Option<PathBuf> {
    let picked = picked_path_file()
        .and_then(|file| fs::read_to_string(file).ok())
        .map(|path| PathBuf::from(path.trim()));
    let from_proxy = config_dir()
        .and_then(|dir| fs::read_to_string(dir.join("proxy.ron")).ok())
        .and_then(|settings| noita_dir_from_proxy_settings(&settings));
    let next_to_launcher = std::env::current_exe()
        .ok()
        .and_then(|exe| Some(exe.parent()?.to_path_buf()));

    [picked, from_proxy, next_to_launcher]
        .into_iter()
        .flatten()
        .chain(steam_libraries().into_iter().map(|l| l.join(STEAM_NOITA)))
        .find(|path| is_noita_dir(path))
}

fn noita_dir_from_proxy_settings(settings: &str) -> Option<PathBuf> {
    #[derive(Deserialize)]
    struct Settings {
        paths: Paths,
    }
    #[derive(Deserialize)]
    struct Paths {
        noita_exe: Option<PathBuf>,
    }
    let settings: Settings = ron::from_str(settings).ok()?;
    Some(settings.paths.noita_exe?.parent()?.to_path_buf())
}

#[cfg(windows)]
fn steam_libraries() -> Vec<PathBuf> {
    let steam = winreg::RegKey::predef(winreg::enums::HKEY_CURRENT_USER)
        .open_subkey("Software\\Valve\\Steam")
        .and_then(|key| key.get_value::<String, _>("SteamPath"));
    let Ok(steam) = steam.map(PathBuf::from) else {
        return Vec::new();
    };
    let libraries = fs::read_to_string(steam.join("steamapps/libraryfolders.vdf"))
        .map(|text| parse_library_folders(&text))
        .unwrap_or_default();
    [steam].into_iter().chain(libraries).collect()
}

#[cfg(not(windows))]
fn steam_libraries() -> Vec<PathBuf> {
    Vec::new()
}

/// Libraries are in lines like `"path"  "D:\\SteamLibrary"`, separated by tabs.
#[cfg_attr(not(windows), allow(dead_code))]
fn parse_library_folders(text: &str) -> Vec<PathBuf> {
    text.lines()
        .filter_map(|line| {
            let value = line.trim().strip_prefix("\"path\"")?.trim();
            let path = value.strip_prefix('"')?.strip_suffix('"')?;
            Some(PathBuf::from(path.replace("\\\\", "\\")))
        })
        .collect()
}

#[cfg(test)]
mod test {
    use std::path::{Path, PathBuf};

    use super::{noita_dir_from_proxy_settings, parse_library_folders};

    #[test]
    fn reads_steam_libraries() {
        let text = "\"libraryfolders\"\n{\n\t\"0\"\n\t{\n\t\t\"path\"\t\t\"E:\\\\Steam\"\n\t\t\"label\"\t\t\"\"\n\t}\n\t\"1\"\n\t{\n\t\t\"path\"\t\t\"D:\\\\Steam Library\"\n\t}\n}\n";
        assert_eq!(
            parse_library_folders(text),
            [
                PathBuf::from("E:\\Steam"),
                PathBuf::from("D:\\Steam Library")
            ]
        );
    }

    #[test]
    #[cfg(windows)]
    fn reads_proxy_settings() {
        // Shortened settings of a real proxy.
        let settings = r#"(color:(player_color:(player_main:(209.0,38.0,207.0,255.0)),player_picker:PlayerCapeEdge,hue:0.0,cosmetics:(true,true,true)),app:(addr:"127.0.0.1:5123",nickname:None,lang_id:Some("en-US"),game_settings:(seed:0,game_mode:Some(LocalHealth(ReviveOnSpot)),progress:[])),audio:(volume:{(765611):1.0},input_device:None),paths:(noita_exe:Some("E:\\Steam\\steamapps\\common\\Noita\\noita.exe"),noita_save:None,steam_install:None))"#;
        assert_eq!(
            noita_dir_from_proxy_settings(settings).as_deref(),
            Some(Path::new("E:\\Steam\\steamapps\\common\\Noita"))
        );
        assert_eq!(
            noita_dir_from_proxy_settings("(paths:(noita_exe:None))"),
            None
        );
        assert_eq!(noita_dir_from_proxy_settings("garbage"), None);
    }
}
