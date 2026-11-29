#!/usr/bin/env python3
"""List / verify / import assets from the shared game-assets library.

Examples:
    python3 game-assets/tools/import_asset.py list
    python3 game-assets/tools/import_asset.py verify
    python3 game-assets/tools/import_asset.py import --id kaykit-knight --target ../my-game
    python3 game-assets/tools/import_asset.py import --all --target /tmp/my-game

Import copies only the payload files declared in MANIFEST.json (GLB + textures +
source.json) into <target>/assets/shared/<id>/. It verifies the source sha256,
copies, verifies the destination sha256, and never creates Godot .import files:
open the target project in Godot so its importer generates them.

Existing destination files are left alone when identical; a differing file blocks
the import unless --force is passed. No files in the source projects are touched.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "MANIFEST.json"
WARN_BYTES = 50 * 1024 * 1024
SECRET_PATTERNS = (
    re.compile(rb"(?<![A-Za-z0-9])ghp_[A-Za-z0-9]{20,}"),
    re.compile(rb"(?<![A-Za-z0-9])sk-[A-Za-z0-9]{20,}"),
    re.compile(rb"(?<![A-Za-z0-9])oc_[A-Za-z0-9]{20,}"),
    re.compile(rb"(?<![A-Za-z0-9])ou_[A-Za-z0-9]{20,}"),
    re.compile(rb"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
    re.compile(rb"TRIPO_API_KEY\s*=\s*[^\s\"']+"),
)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def load_manifest() -> dict:
    return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))


def select(manifest: dict, ids: list[str], all_assets: bool) -> list[dict]:
    assets = {a["id"]: a for a in manifest["assets"]}
    if all_assets:
        return list(manifest["assets"])
    if not ids:
        raise SystemExit("pass --id <id> (repeatable) or --all")
    missing = [i for i in ids if i not in assets]
    if missing:
        raise SystemExit(f"unknown asset id(s): {', '.join(missing)}")
    return [assets[i] for i in ids]


def verify(manifest: dict, ids: list[str] | None = None) -> int:
    errors: list[str] = []
    warnings: list[str] = []
    assets = manifest["assets"]
    if ids:
        wanted = set(ids)
        assets = [a for a in assets if a["id"] in wanted]
    seen_ids = set()
    total = 0
    for asset in assets:
        aid = asset["id"]
        if aid in seen_ids:
            errors.append(f"{aid}: duplicate id in MANIFEST")
        seen_ids.add(aid)
        asset_dir = ROOT / asset["dir"]
        if not asset_dir.is_dir():
            errors.append(f"{aid}: missing dir {asset['dir']}")
            continue
        for entry in asset["files"]:
            path = asset_dir / entry["path"]
            if not path.is_file():
                errors.append(f"{aid}: missing {path.relative_to(ROOT)}")
                continue
            size = path.stat().st_size
            total += size
            if size != entry["bytes"]:
                errors.append(f"{aid}: size mismatch {entry['path']} ({size} != {entry['bytes']})")
            digest = sha256(path)
            if digest != entry["sha256"]:
                errors.append(f"{aid}: sha256 mismatch {entry['path']}")
            if size > WARN_BYTES:
                warnings.append(f"{aid}: {entry['path']} is {size / 1048576:.1f} MiB (>50 MiB)")
            if path.suffix == ".import":
                errors.append(f"{aid}: .import payload is not allowed ({entry['path']})")
            if path.suffix.lower() in {".json", ".md", ".txt", ".py"}:
                data = path.read_bytes()
                for pattern in SECRET_PATTERNS:
                    if pattern.search(data):
                        errors.append(f"{aid}: secret-like pattern in {entry['path']}")
                        break
        preview = ROOT / asset["preview"]
        if not preview.is_file():
            warnings.append(f"{aid}: missing preview {asset['preview']}")
    if not ids:
        actual_total = sum(f["bytes"] for a in manifest["assets"] for f in a["files"])
        if actual_total != manifest.get("total_bytes"):
            errors.append(f"manifest total_bytes mismatch ({actual_total} != {manifest.get('total_bytes')})")
        if len(manifest["assets"]) != manifest.get("asset_count"):
            errors.append("manifest asset_count mismatch")
        imported = list(ROOT.rglob("*.import"))
        if imported:
            errors.append(f"library contains {len(imported)} .import file(s), e.g. {imported[0]}")
    for w in warnings:
        print(f"WARN {w}")
    print(f"checked {len(assets)} asset(s), {total / 1048576:.1f} MiB payload")
    if errors:
        for e in errors:
            print(f"ERROR {e}")
        print(f"VERIFY FAIL: {len(errors)} error(s)")
        return 1
    print("VERIFY OK")
    return 0


def cmd_list(manifest: dict) -> int:
    print(f"{'id':22} {'category':10} {'license':34} {'files':>5} {'MiB':>7}  used_by")
    for a in manifest["assets"]:
        size = sum(f["bytes"] for f in a["files"]) / 1048576
        print(f"{a['id']:22} {a['category']:10} {a['license'][:34]:34} "
              f"{len(a['files']):5} {size:7.2f}  {', '.join(a['used_by']) or '-'}")
    print(f"\n{manifest['asset_count']} assets, {manifest['total_bytes'] / 1048576:.1f} MiB")
    return 0


def cmd_import(manifest: dict, assets: list[dict], target: Path, force: bool) -> int:
    dest_root = target.resolve() / "assets" / "shared"
    if not (target / "project.godot").exists():
        print(f"NOTE {target} has no project.godot; copying to {dest_root} anyway")
    copied = skipped = 0
    for asset in assets:
        dest = dest_root / asset["id"]
        dest.mkdir(parents=True, exist_ok=True)
        for entry in asset["files"]:
            src = ROOT / asset["dir"] / entry["path"]
            dst = dest / entry["path"]
            if not src.is_file():
                print(f"ERROR {asset['id']}: missing source {src}")
                return 1
            if sha256(src) != entry["sha256"]:
                print(f"ERROR {asset['id']}: source hash mismatch {src}")
                return 1
            if dst.exists():
                if dst.stat().st_size == entry["bytes"] and sha256(dst) == entry["sha256"]:
                    skipped += 1
                    continue
                if not force:
                    print(f"ERROR {asset['id']}: destination differs: {dst} (use --force)")
                    return 1
            if force and dst.exists():
                dst.unlink()
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
            if sha256(dst) != entry["sha256"]:
                print(f"ERROR {asset['id']}: copied hash mismatch {dst}")
                return 1
            copied += 1
        print(f"OK {asset['id']} -> {dest}")
    print(f"imported {len(assets)} asset(s): {copied} file(s) copied, {skipped} already up-to-date")
    print("No .import files were generated; let the target Godot project import the GLB.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list", help="list assets")
    p_verify = sub.add_parser("verify", help="check MANIFEST paths, sizes, sha256, previews")
    p_verify.add_argument("--id", action="append", default=[])
    p_import = sub.add_parser("import", help="copy assets into <game>/assets/shared/<id>/")
    p_import.add_argument("--id", action="append", default=[])
    p_import.add_argument("--all", action="store_true")
    p_import.add_argument("--target", required=True, help="target game project root")
    p_import.add_argument("--force", action="store_true", help="overwrite differing destination files")
    args = parser.parse_args()

    manifest = load_manifest()
    if args.cmd == "list":
        return cmd_list(manifest)
    if args.cmd == "verify":
        return verify(manifest, args.id or None)
    assets = select(manifest, args.id, args.all)
    return cmd_import(manifest, assets, Path(args.target), args.force)


if __name__ == "__main__":
    sys.exit(main())
