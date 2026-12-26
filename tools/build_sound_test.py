#!/usr/bin/env python3
"""Build the sound test page: a single html file with a button for each of the game's sounds.

Usage:  python3 tools/build_sound_test.py [-o OUTPUT] [--template-path ARCHIVE]

Run it after every change to a sound, then open export/sound_test.html in a browser.
The page is a small Nekomata game in tools/.sound_test/, exported for the web with the
game's own files. The first run downloads the engine's web template; --template-path
takes one that is already on disk instead.
"""
import argparse
import base64
import json
import os
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGE = ROOT / "tools/.sound_test"
GAME_FILES = ["src", "instruments", "songs", "sfx", "music", "sends", "sends.lua"]
CATALOG = {"sounds": "instruments", "music": "music", "songs": "songs"}


def file_names(folder):
    """The names of a folder's files, without their extensions. The Songs' own instruments are left out."""
    return sorted({path.stem for path in (ROOT / folder).glob("*") if not path.name.startswith((".", "song_"))})


def assemble(project):
    """Put the page and the game's files together as one Nekomata project."""
    shutil.copytree(PAGE, project)
    for name in GAME_FILES:
        source = ROOT / name
        if source.is_dir():
            shutil.copytree(source, project / name)
        elif source.exists():
            shutil.copy(source, project / name)
    (project / "data").mkdir()
    catalog = {kind: file_names(folder) for kind, folder in CATALOG.items()}
    (project / "data/catalog.json").write_text(json.dumps(catalog))


def export_web(project, archive, template_path):
    command = [os.environ.get("NEKOMATA", "nekomata"), "export", str(project), "--target", "web", "-o", str(archive)]
    if template_path:
        command += ["--template-path", str(template_path)]
    subprocess.run(command, check=True)


def replace_once(text, old, new):
    if text.count(old) != 1:
        raise SystemExit(f"the engine's web page has changed: expected one {old!r}")
    return text.replace(old, new)


def single_file(archive):
    """The exported page with its files inside it. Browsers can't fetch them from disk.

    touch.js turns touches into mouse presses that last long enough for the engine to see:
    it reads the button once per drawn frame, and misses a tap that ends within one.
    """
    with zipfile.ZipFile(archive) as files:
        page = files.read("index.html").decode()
        script = files.read("nekomata.js").decode()
        wasm = base64.b64encode(files.read("nekomata.wasm")).decode()
        bundle = base64.b64encode(files.read("game.neko")).decode()
    touch = (PAGE / "touch.js").read_text()
    embedded = f"""<script>
{touch}    </script>
    <script>
      const decode = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0));
      window.fetch = async () => new Response(decode("{bundle}"));
    </script>
    <div id="overlay\""""
    page = replace_once(page, '<div id="overlay"', embedded)
    page = replace_once(page, "<title>", '<meta name="viewport" content="width=device-width, initial-scale=1" />\n    <title>')
    return replace_once(
        page,
        '<script src="nekomata.js"></script>',
        f'<script>Module.wasmBinary = decode("{wasm}");</script>\n    <script>{script}</script>',
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("-o", "--output", type=Path, default=ROOT / "export/sound_test.html")
    parser.add_argument("--template-path", type=Path)
    options = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        project, archive = Path(folder) / "sound_test", Path(folder) / "web.zip"
        assemble(project)
        export_web(project, archive, options.template_path)
        page = single_file(archive)
    options.output.parent.mkdir(parents=True, exist_ok=True)
    options.output.write_text(page)
    print(options.output)


if __name__ == "__main__":
    main()
