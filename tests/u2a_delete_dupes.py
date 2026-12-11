#!/usr/bin/env python3
"""v1.0.0 Update 2 Part A — delete the 517 SHA-256-verified loose duplicate
textures (tests/u2a_dup_list.txt) + their .import files.
Every deleted file has a copy in ~/workspace/aaa-open-world-backup-v100u1/.
Logs to tests/u2a_delete_dupes.log. Refuses to delete anything NOT on the list,
and refuses to delete assets/canopy_leaf.png (the one unique loose image)."""
import sys
from pathlib import Path

ROOT = Path.home() / "workspace" / "aaa-open-world"
BACKUP = Path.home() / "workspace" / "aaa-open-world-backup-v100u1"
LOG = ROOT / "tests" / "u2a_delete_dupes.log"

lst = [l.strip() for l in open(ROOT / "tests" / "u2a_dup_list.txt") if l.strip()]
assert "assets/canopy_leaf.png" not in lst, "canopy_leaf must never be on the list"
lines = []
n_files = n_import = 0
n_bytes = 0
for rel in lst:
    p = ROOT / rel
    assert p.exists(), f"missing on disk: {rel}"
    bp = BACKUP / rel
    assert bp.exists() and bp.stat().st_size == p.stat().st_size, f"not in backup: {rel}"
    n_bytes += p.stat().st_size
    p.unlink()
    n_files += 1
    lines.append(f"DEL {rel} {p.stat().st_size if False else ''}")
    imp = Path(str(p) + ".import")
    if imp.exists():
        imp.unlink()
        n_import += 1
        lines.append(f"DEL {rel}.import")
lines.append(f"SUMMARY deleted_loose_images={n_files} deleted_import_files={n_import} bytes={n_bytes} ({n_bytes/1048576:.2f} MiB)")
open(LOG, "w").write("\n".join(lines) + "\n")
print(lines[-1])
print("log:", LOG)
