//! Gets info about the latest release and downloads its files.

use std::{
    io::Read,
    sync::atomic::{AtomicU64, Ordering},
    time::Duration,
};

use eyre::{Context, ensure};
use reqwest::blocking::Client;
use serde::Deserialize;
use sha2::{Digest, Sha256};

use crate::version::Version;

const REPO: &str = "https://github.com/ElianMelo/noita_entangled_worlds";

pub const MANIFEST: &str = "launcher.json";
pub const PROXY_ZIP: &str = "noita_proxy-win.zip";
pub const MOD_ZIP: &str = "quant.ew.zip";
pub const LAUNCHER_EXE: &str = "noita_ew_launcher.exe";

#[derive(Debug, Clone, Deserialize)]
pub struct FileInfo {
    pub size: u64,
    pub sha256: String,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Manifest {
    pub version: Version,
    /// What's new in this version, in markdown.
    pub notes: String,
    pub proxy: FileInfo,
    #[serde(rename = "mod")]
    pub ew_mod: FileInfo,
    pub launcher: FileInfo,
}

/// How much of the current update has been downloaded, in bytes.
#[derive(Debug, Default)]
pub struct Progress {
    pub done: AtomicU64,
    pub total: AtomicU64,
}

#[derive(Clone)]
pub struct Source {
    base_url: String,
    client: Client,
}

impl Source {
    pub fn new() -> eyre::Result<Self> {
        // Makes it possible to try a release out before publishing it.
        #[cfg(debug_assertions)]
        if let Ok(url) = std::env::var("EW_LAUNCHER_SOURCE") {
            return Self::from_url(url);
        }
        Self::from_url(REPO.to_string())
    }

    pub fn from_url(base_url: String) -> eyre::Result<Self> {
        let client = Client::builder()
            .user_agent("noita ew launcher")
            .connect_timeout(Duration::from_secs(15))
            .timeout(None)
            .build()?;
        Ok(Self { base_url, client })
    }

    pub fn latest(&self) -> eyre::Result<Manifest> {
        let url = format!("{}/releases/latest/download/{MANIFEST}", self.base_url);
        self.client
            .get(&url)
            .timeout(Duration::from_secs(30))
            .send()
            .and_then(|response| response.error_for_status())
            .and_then(|response| response.json())
            .wrap_err("Couldn't get info about the latest version")
    }

    /// The file is checked against the info, so the result is always complete and undamaged.
    pub fn download(
        &self,
        version: Version,
        name: &str,
        info: &FileInfo,
        progress: &Progress,
    ) -> eyre::Result<Vec<u8>> {
        let url = format!("{}/releases/download/v{version}/{name}", self.base_url);
        let context = || format!("Couldn't download {name}");
        let mut response = self
            .client
            .get(&url)
            .send()
            .and_then(|response| response.error_for_status())
            .wrap_err_with(context)?
            .take(info.size + 1);
        let mut data = Vec::new();
        let mut buf = vec![0; 64 * 1024];
        loop {
            let len = response.read(&mut buf).wrap_err_with(context)?;
            if len == 0 {
                break;
            }
            data.extend_from_slice(&buf[..len]);
            progress.done.fetch_add(len as u64, Ordering::Relaxed);
        }
        ensure!(
            data.len() as u64 == info.size && sha256(&data).eq_ignore_ascii_case(&info.sha256),
            "{name} was damaged while downloading, please try again"
        );
        Ok(data)
    }
}

pub fn sha256(data: &[u8]) -> String {
    let hash = Sha256::digest(data);
    hash.iter().map(|byte| format!("{byte:02x}")).collect()
}
