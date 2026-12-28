# Describes files of a release for the launcher, see launcher/src/release.rs
import hashlib
import json
import sys
from pathlib import Path

from ci_version import version

files = Path(sys.argv[1])


def info(name):
    data = (files / name).read_bytes()
    return {"size": len(data), "sha256": hashlib.sha256(data).hexdigest()}


# The launcher does the installation, so there is no need for it to show how to do that.
notes = Path("last_release_notes.md").read_text(encoding="utf-8").split("## Installation")[0].strip()

manifest = {
    "version": version,
    "notes": notes,
    "proxy": info("noita_proxy-win.zip"),
    "mod": info("quant.ew.zip"),
    "launcher": info("noita_ew_launcher.exe"),
}
(files / "launcher.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
print("Wrote launcher.json")
