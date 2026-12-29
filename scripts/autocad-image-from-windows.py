#!/usr/bin/env python3
"""Rebuild an AutoCAD install image from Autodesk's own download cache on a Windows disk.

    autocad-image-from-windows.py WINDOWS_MOUNT OUTPUT_DIR [--release 2027]

After an installation, Windows keeps the downloaded packages in C:\\Autodesk\\WI, one archive per
folder, next to the manifests that list them. Every archive is used only if its SHA-256 is the
one in Autodesk's manifest. The Windows disk is only read; mount it read-only.
"""
import argparse
import hashlib
import shutil
import sys
import tarfile
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest().upper()


def payloads(image):
    """(manifest, archive name, SHA-256) for every package archive the image's manifests list."""
    for xml in sorted(image.rglob("*.xml")):
        try:
            root = ET.parse(xml).getroot()
        except ET.ParseError:
            continue
        for node in root.iterfind(".//{*}Payload/{*}File"):
            if node.text and node.get("checkSum"):
                yield xml.relative_to(image), node.text.strip().rsplit("/", 1)[-1], node.get("checkSum").upper()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("windows", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--release", default="2027")
    args = parser.parse_args()

    cache = args.windows / "Autodesk" / "WI"
    images = sorted(p.parent.parent for p in cache.glob(f"*/ACD_{args.release}_*/manifest/app.acad.*.xml"))
    if len(images) != 1:
        sys.exit(f"error: expected one AutoCAD {args.release} image in {cache}, found {len(images)}")
    if args.output.exists() and any(args.output.iterdir()):
        sys.exit(f"error: {args.output} is not empty")
    shutil.copytree(images[0], args.output, dirs_exist_ok=True, copy_function=shutil.copyfile)

    archives = {}
    for path in cache.glob("*/*.tar*"):
        if path.suffix != ".info":
            archives.setdefault(path.name.lower(), []).append(path)
    wanted = list(payloads(args.output))
    candidates = {p for _, name, _ in wanted for p in archives.get(name.lower(), [])}
    with ThreadPoolExecutor(4) as pool:
        digests = dict(zip(candidates, pool.map(sha256, candidates)))

    missing = []
    for manifest, name, checksum in wanted:
        match = next((p for p in archives.get(name.lower(), []) if digests[p] == checksum), None)
        if match is None:
            missing.append((manifest, name, "different version" if name.lower() in archives else "not cached"))
            continue
        with tarfile.open(match) as tar:
            tar.extractall(args.output, filter="data")
        print(f"ok       {name}")
    for update in cache.glob(f"*/AutoCAD_{args.release}*_Update.exe"):
        (args.output / "Updates").mkdir(exist_ok=True)
        shutil.copyfile(update, args.output / "Updates" / update.name)
        print(f"update   {update.name}")
    for manifest, name, why in missing:
        print(f"missing  {name} ({why}; {manifest})")
    print(f"{len(wanted) - len(missing)} of {len(wanted)} packages verified and unpacked")


if __name__ == "__main__":
    main()
