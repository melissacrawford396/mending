#!/usr/bin/env python3
"""Import exercises added on the phone into the catalog.

From the repo root:

    python3 scripts/import-exercises.py ~/Downloads/mending-exercises.zip

The zip is the "Export added exercises" share from the app. It contains
manifest.json and a media/ folder. New movement ids are appended to
flutter/assets/catalog/movements.json. An id that already exists is
replaced. A video is copied to visuals/<id>.mp4 and listed in flutter/pubspec.yaml.
A photo is copied to visuals/thumbnails/<id>.jpg. A video with no photo
gets a middle-frame thumbnail. visuals.json is updated to match.

This does not star the movement for a fresh install.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ID = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
SCHEMA = 1
THUMBNAIL_ASSET = "    - assets/visuals/thumbnails/"


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path, help="mending-exercises.zip from the app")
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parents[1],
        help="repo root (default: the directory that contains scripts/)",
    )
    args = parser.parse_args(argv)
    import_exercises(args.zip, args.root)


def import_exercises(zip_path: Path, root: Path) -> None:
    if not zip_path.is_file():
        raise SystemExit(f"No such file: {zip_path}")
    with zipfile.ZipFile(zip_path) as bundle:
        manifest = _manifest(bundle)
        movements = _movements(manifest)
        visuals = _visuals(manifest, {row["id"] for row in movements})
        if not movements:
            print("No added exercises")
            return
        catalog = root / "flutter" / "assets" / "catalog"
        movement_path = catalog / "movements.json"
        visual_path = catalog / "visuals.json"
        pubspec_path = root / "flutter" / "pubspec.yaml"
        stored_movements = _read_json(movement_path)
        stored_visuals = _read_json(visual_path)
        movement_rows = stored_movements.setdefault("movements", [])
        visual_rows = stored_visuals.setdefault("visuals", [])
        by_movement: dict[str, list[dict]] = {}
        for row in visuals:
            by_movement.setdefault(row["movementId"], []).append(row)
        for movement in movements:
            action = _upsert(movement_rows, movement, "id")
            rows = by_movement.get(movement["id"])
            if not rows:
                print(f"{action} {movement['name']} ({movement['id']})")
                continue
            _import_media(
                bundle,
                rows,
                root,
                visual_rows,
                pubspec_path,
            )
            print(f"{action} {movement['name']} ({movement['id']})")
        _write_json(movement_path, stored_movements)
        _write_json(visual_path, stored_visuals)


def _manifest(bundle: zipfile.ZipFile) -> dict:
    try:
        raw = bundle.read("manifest.json")
    except KeyError:
        raise SystemExit("The zip has no manifest.json") from None
    try:
        manifest = json.loads(raw)
    except json.JSONDecodeError as error:
        raise SystemExit(f"manifest.json is not valid JSON: {error}") from None
    if not isinstance(manifest, dict):
        raise SystemExit("manifest.json is not an object")
    version = manifest.get("schemaVersion", 1)
    if not isinstance(version, int) or version > SCHEMA:
        raise SystemExit(f"Catalog schema {version} is newer than {SCHEMA}")
    return manifest


def _movements(manifest: dict) -> list[dict]:
    rows = manifest.get("movements", [])
    if not isinstance(rows, list):
        raise SystemExit("manifest movements is not a list")
    movements = []
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get("id"), str):
            raise SystemExit("Each movement needs an id")
        if not ID.match(row["id"]):
            raise SystemExit(f"Movement id is not a slug: {row['id']}")
        if not isinstance(row.get("name"), str) or not row["name"].strip():
            raise SystemExit(f"{row['id']} needs a name")
        movements.append(row)
    return movements


def _visuals(manifest: dict, movement_ids: set[str]) -> list[dict]:
    rows = manifest.get("visuals", [])
    if not isinstance(rows, list):
        raise SystemExit("manifest visuals is not a list")
    visuals = []
    for row in rows:
        if not isinstance(row, dict):
            raise SystemExit("A visual entry is not an object")
        movement_id = row.get("movementId")
        kind = row.get("kind")
        file_name = row.get("file")
        if movement_id not in movement_ids:
            raise SystemExit(f"Visual has no movement: {movement_id}")
        if kind not in ("image", "video"):
            raise SystemExit(f"{movement_id} visual kind must be image or video")
        if not isinstance(file_name, str) or not _safe_media_path(file_name):
            raise SystemExit(f"{movement_id} has an unsafe media path")
        visuals.append(row)
    return visuals


def _safe_media_path(name: str) -> bool:
    path = Path(name)
    return (
        not path.is_absolute()
        and ".." not in path.parts
        and len(path.parts) == 2
        and path.parts[0] == "media"
        and path.name not in ("", ".", "..")
    )


def _import_media(
    bundle: zipfile.ZipFile,
    visuals: list[dict],
    root: Path,
    visual_rows: list,
    pubspec_path: Path,
) -> None:
    movement_id = visuals[0]["movementId"]
    image = next((row for row in visuals if row["kind"] == "image"), None)
    video = next((row for row in visuals if row["kind"] == "video"), None)
    visuals_dir = root / "visuals"
    thumbnails = visuals_dir / "thumbnails"
    thumbnails.mkdir(parents=True, exist_ok=True)
    thumb = thumbnails / f"{movement_id}.jpg"
    video_name = f"{movement_id}.mp4"
    video_path = visuals_dir / video_name
    pubspec = pubspec_path.read_text()
    if video is not None:
        member = video["file"]
        try:
            payload = bundle.read(member)
        except KeyError:
            raise SystemExit(f"Missing {member}") from None
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / Path(member).name
            source.write_bytes(payload)
            _to_mp4(source, video_path)
        pubspec = _ensure_video_asset(pubspec, video_name)
    elif video_path.exists():
        video_path.unlink()
        pubspec = _remove_video_asset(pubspec, video_name)
    if image is not None:
        member = image["file"]
        try:
            payload = bundle.read(member)
        except KeyError:
            raise SystemExit(f"Missing {member}") from None
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / Path(member).name
            source.write_bytes(payload)
            _to_jpg(source, thumb)
    elif video is not None:
        _thumbnail(video_path, thumb)
    record = {
        "movementId": movement_id,
        "thumbnail": f"visuals/thumbnails/{movement_id}.jpg",
    }
    if video is not None:
        record["representation"] = f"visuals/{video_name}"
    pubspec_path.write_text(pubspec)
    _upsert(visual_rows, record, "movementId")


def _to_mp4(source: Path, dest: Path) -> None:
    if source.suffix.lower() == ".mp4":
        shutil.copyfile(source, dest)
        return
    _run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-i",
            str(source),
            "-an",
            "-c:v",
            "libx264",
            "-pix_fmt",
            "yuv420p",
            str(dest),
        ]
    )


def _to_jpg(source: Path, dest: Path) -> None:
    if source.suffix.lower() in {".jpg", ".jpeg"}:
        shutil.copyfile(source, dest)
        return
    _run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-i",
            str(source),
            "-frames:v",
            "1",
            "-q:v",
            "3",
            str(dest),
        ]
    )


def _thumbnail(video: Path, dest: Path) -> None:
    probe = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "csv=p=0",
            str(video),
        ],
        capture_output=True,
        text=True,
        check=False,
    )
    if probe.returncode != 0:
        raise SystemExit(probe.stderr.strip() or "ffprobe failed")
    try:
        duration = float(probe.stdout.strip() or "0")
    except ValueError:
        duration = 0
    _run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-ss",
            str(duration * 0.5),
            "-i",
            str(video),
            "-frames:v",
            "1",
            "-vf",
            "crop=in_w:in_h:0:0,scale=240:240",
            "-q:v",
            "3",
            str(dest),
        ]
    )


def _ensure_video_asset(text: str, filename: str) -> str:
    line = f"    - assets/visuals/{filename}"
    if line in text.splitlines():
        return text if text.endswith("\n") else text + "\n"
    if THUMBNAIL_ASSET not in text:
        raise SystemExit("pubspec.yaml is missing the visuals/thumbnails asset")
    return text.replace(THUMBNAIL_ASSET, f"{line}\n{THUMBNAIL_ASSET}", 1)


def _remove_video_asset(text: str, filename: str) -> str:
    line = f"    - assets/visuals/{filename}"
    lines = [row for row in text.splitlines() if row != line]
    return "\n".join(lines) + "\n"


def _upsert(rows: list, item: dict, key: str) -> str:
    for index, row in enumerate(rows):
        if isinstance(row, dict) and row.get(key) == item[key]:
            rows[index] = item
            return "updated"
    rows.append(item)
    return "added"


def _read_json(path: Path) -> dict:
    data = json.loads(path.read_text())
    if not isinstance(data, dict):
        raise SystemExit(f"{path} is not an object")
    return data


def _write_json(path: Path, data: dict) -> None:
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")


def _run(cmd: list[str]) -> None:
    result = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        message = result.stderr.strip() or result.stdout.strip()
        raise SystemExit(message or f"Command failed: {cmd[0]}")


if __name__ == "__main__":
    try:
        main()
    except BrokenPipeError:
        sys.exit(0)
