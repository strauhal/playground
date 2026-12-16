#!/usr/bin/env python3
"""Pack a textual Max patch into the simple AMXD chunk container."""

from __future__ import annotations

import argparse
import json
import struct
from pathlib import Path


def build(source: Path, destination: Path) -> None:
    patch = json.loads(source.read_text(encoding="utf-8"))
    # Live runs an unfrozen AMXD from an internal runtime location, so a path
    # relative to the .amxd is not sufficient during development. Max's final
    # "Freeze Device" packaging step will embed this dependency; until then,
    # generate an explicit path to the checked-in source.
    javascript_path = (source.parent.parent / "javascript" / "arrangement_grid.js").resolve()
    for entry in patch["patcher"].get("boxes", []):
        box = entry.get("box", {})
        if box.get("text") == "js ../javascript/arrangement_grid.js":
            box["text"] = f'js "{javascript_path}"'
    for dependency in patch["patcher"].get("dependency_cache", []):
        if dependency.get("name") == "arrangement_grid.js":
            dependency["bootpath"] = str(javascript_path.parent)
            dependency["patcherrelativepath"] = ""
    payload = (json.dumps(patch, indent="\t", ensure_ascii=False) + "\n\0").encode("utf-8")
    container = b"".join(
        (
            b"ampf",
            struct.pack("<I", 4),
            b"mmmm",
            b"meta",
            struct.pack("<I", 4),
            struct.pack("<I", 0),
            b"ptch",
            struct.pack("<I", len(payload)),
            payload,
        )
    )
    destination.write_bytes(container)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    build(args.source, args.destination)


if __name__ == "__main__":
    main()
