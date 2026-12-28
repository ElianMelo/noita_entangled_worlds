//! Launcher for the custom version of Noita Entangled Worlds.
//!
//! Every release has a `launcher.json`, made by `scripts/ci_launcher_manifest.py`, which describes the files of
//! that release. It's downloaded directly, as GitHub API has a low limit on requests, shared by the whole network.

pub mod app;
pub mod install;
pub mod noita;
pub mod release;
pub mod version;
