# Releases

- **Windows only.** Build and upload only the Windows files. Ignore Linux and macOS: don't add build jobs for them to `.github/workflows/release.yml`, and don't wait for or fix builds for them.
- The mod is compiled on a Linux runner, and the publishing step runs on one too. Both are part of the Windows release, so keep them.
- Pushing a `v*` tag builds and publishes the release. Branch pushes don't build one, keep it that way.
