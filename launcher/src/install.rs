//! Installs the proxy and the mod to the Noita folder.

use std::{
    fs::{self, OpenOptions},
    io::{self, Cursor, Read},
    path::{Path, PathBuf},
    process::Command,
    sync::atomic::Ordering,
};

use eyre::{Context, bail, ensure, eyre};
use zip::ZipArchive;

use crate::{
    release::{FileInfo, LAUNCHER_EXE, MOD_ZIP, Manifest, PROXY_ZIP, Progress, Source, sha256},
    version::Version,
};

const PROXY_EXE: &str = "noita_proxy.exe";
const STEAM_DLL: &str = "steam_api64.dll";

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Install {
    pub noita: PathBuf,
}

impl Install {
    pub fn proxy_dir(&self) -> PathBuf {
        self.noita.join("noita_proxy")
    }

    pub fn mod_dir(&self) -> PathBuf {
        self.noita.join("mods").join("quant.ew")
    }

    pub fn proxy_version(&self) -> Option<Version> {
        if !self.proxy_dir().join(STEAM_DLL).is_file() {
            return None;
        }
        file_version(&self.proxy_dir().join(PROXY_EXE))
    }

    pub fn mod_version(&self) -> Option<Version> {
        let text = fs::read_to_string(self.mod_dir().join("files/version.lua")).ok()?;
        Version::parse_from_mod(&text)
    }

    /// The version that is ready to be played.
    pub fn version(&self) -> Option<Version> {
        let version = self.proxy_version()?;
        (self.mod_version() == Some(version)).then_some(version)
    }

    pub fn is_proxy_running(&self) -> bool {
        is_locked(&self.proxy_dir().join(PROXY_EXE))
    }

    pub fn is_noita_running(&self) -> bool {
        is_locked(&self.mod_dir().join("ewext.dll"))
    }

    /// Everything is downloaded and checked before the first file is changed.
    pub fn update(
        &self,
        source: &Source,
        manifest: &Manifest,
        progress: &Progress,
        launcher_exe: Option<&Path>,
    ) -> eyre::Result<()> {
        self.ensure_not_running()?;

        let version = manifest.version;
        let proxy = (self.proxy_version() != Some(version)).then_some((PROXY_ZIP, &manifest.proxy));
        let ew_mod = (self.mod_version() != Some(version)).then_some((MOD_ZIP, &manifest.ew_mod));
        let launcher = launcher_exe
            .is_some_and(|exe| is_different(exe, &manifest.launcher))
            .then_some((LAUNCHER_EXE, &manifest.launcher));

        let total = [proxy, ew_mod, launcher]
            .iter()
            .flatten()
            .map(|(_, info)| info.size)
            .sum();
        progress.done.store(0, Ordering::Relaxed);
        progress.total.store(total, Ordering::Relaxed);
        let download = |file: Option<(&str, &FileInfo)>| {
            file.map(|(name, info)| source.download(version, name, info, progress))
                .transpose()
        };
        let proxy = download(proxy)?;
        let ew_mod = download(ew_mod)?;
        let launcher = download(launcher)?;

        // Could have been started while the files were downloading.
        self.ensure_not_running()?;
        if let Some(zip) = ew_mod {
            self.install_mod(&zip, version)
                .wrap_err("Couldn't install the mod")?;
        }
        if let Some(zip) = proxy {
            self.install_proxy(&zip)
                .wrap_err("Couldn't install the proxy")?;
        }
        if let Some(exe) = launcher {
            // The new launcher is used from the next start.
            let new_exe = self.proxy_dir().join("launcher.new");
            fs::write(&new_exe, exe)?;
            let result = self_replace::self_replace(&new_exe);
            fs::remove_file(&new_exe).ok();
            result.wrap_err("Couldn't update the launcher")?;
        }
        Ok(())
    }

    fn ensure_not_running(&self) -> eyre::Result<()> {
        if self.is_noita_running() {
            bail!("Noita is running. Close it and try again.");
        }
        if self.is_proxy_running() {
            bail!("The proxy is running. Close it and try again.");
        }
        Ok(())
    }

    fn install_proxy(&self, zip: &[u8]) -> eyre::Result<()> {
        let mut zip = ZipArchive::new(Cursor::new(zip))?;
        let mut read = |name: &str| -> eyre::Result<Vec<u8>> {
            let mut data = Vec::new();
            zip.by_name(name)?.read_to_end(&mut data)?;
            Ok(data)
        };
        let files = [(STEAM_DLL, read(STEAM_DLL)?), (PROXY_EXE, read(PROXY_EXE)?)];
        let dir = self.proxy_dir();
        fs::create_dir_all(&dir)?;
        // The rest of the folder, like logs, isn't touched.
        for (name, data) in files {
            let new = dir.join(format!("{name}.new"));
            fs::write(&new, data)?;
            fs::rename(&new, dir.join(name))?;
        }
        Ok(())
    }

    fn install_mod(&self, zip: &[u8], version: Version) -> eyre::Result<()> {
        // Not in the mods folder, so that a leftover never shows up as another mod.
        let tmp = self.proxy_dir().join("mod_update");
        let (new, old) = (tmp.join("new"), tmp.join("old"));
        let target = self.mod_dir();
        if !target.exists() && old.exists() {
            // The previous update was interrupted halfway.
            fs::create_dir_all(target.parent().expect("is in the mods folder"))?;
            fs::rename(&old, &target)?;
        }
        remove_dir_if_exists(&tmp)?;
        fs::create_dir_all(&new)?;

        ZipArchive::new(Cursor::new(zip))?.extract(&new)?;
        let new_version = fs::read_to_string(new.join("files/version.lua"))?;
        ensure!(
            Version::parse_from_mod(&new_version) == Some(version)
                && new.join("init.lua").is_file()
                && new.join("ewext.dll").is_file(),
            "the downloaded mod isn't complete"
        );

        fs::create_dir_all(target.parent().expect("is in the mods folder"))?;
        let had_old = target.exists();
        if had_old {
            fs::rename(&target, &old)?;
        }
        if let Err(err) = fs::rename(&new, &target) {
            if had_old {
                fs::rename(&old, &target)?;
            }
            return Err(err.into());
        }
        // The update is already done at this point.
        remove_dir_if_exists(&tmp).ok();
        Ok(())
    }

    /// Starts the proxy, which then starts Noita.
    pub fn play(&self) -> eyre::Result<()> {
        if self.is_proxy_running() {
            return Err(eyre!("The proxy is already open."));
        }
        let dir = self.proxy_dir();
        Command::new(dir.join(PROXY_EXE))
            .arg("--exe-path")
            .arg(self.noita.join("noita.exe"))
            .current_dir(&dir)
            .spawn()
            .wrap_err("Couldn't start the proxy")?;
        Ok(())
    }
}

fn remove_dir_if_exists(path: &Path) -> io::Result<()> {
    match fs::remove_dir_all(path) {
        Err(err) if err.kind() != io::ErrorKind::NotFound => Err(err),
        _ => Ok(()),
    }
}

fn is_different(path: &Path, info: &FileInfo) -> bool {
    fs::read(path).is_ok_and(|data| !sha256(&data).eq_ignore_ascii_case(&info.sha256))
}

/// Windows doesn't let anyone write to programs and libraries that are in use.
fn is_locked(path: &Path) -> bool {
    const ERROR_SHARING_VIOLATION: i32 = 32;
    let result = OpenOptions::new().write(true).open(path);
    result.is_err_and(|err| err.raw_os_error() == Some(ERROR_SHARING_VIOLATION))
}

#[cfg(windows)]
fn file_version(path: &Path) -> Option<Version> {
    use std::{ffi::c_void, os::windows::ffi::OsStrExt, ptr};
    use windows_sys::Win32::Storage::FileSystem::{
        GetFileVersionInfoSizeW, GetFileVersionInfoW, VS_FIXEDFILEINFO, VerQueryValueW,
    };

    let path: Vec<u16> = path.as_os_str().encode_wide().chain([0]).collect();
    let root: Vec<u16> = "\\".encode_utf16().chain([0]).collect();
    // SAFETY: all strings are null terminated, and `info` is only read while `data` it points to is alive.
    unsafe {
        let size = GetFileVersionInfoSizeW(path.as_ptr(), ptr::null_mut());
        if size == 0 {
            return None;
        }
        let mut data = vec![0u8; size as usize];
        if GetFileVersionInfoW(path.as_ptr(), 0, size, data.as_mut_ptr().cast()) == 0 {
            return None;
        }
        let mut info: *mut c_void = ptr::null_mut();
        let mut len = 0;
        let ok = VerQueryValueW(data.as_ptr().cast(), root.as_ptr(), &mut info, &mut len);
        if ok == 0 || (len as usize) < size_of::<VS_FIXEDFILEINFO>() {
            return None;
        }
        let info = info.cast::<VS_FIXEDFILEINFO>().read_unaligned();
        Some(Version([
            info.dwFileVersionMS >> 16,
            info.dwFileVersionMS & 0xffff,
            info.dwFileVersionLS >> 16,
        ]))
    }
}

#[cfg(not(windows))]
fn file_version(_path: &Path) -> Option<Version> {
    None
}
