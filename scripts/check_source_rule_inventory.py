"""Read-only structural checks for the fixed-source Android rule inventory.

This checks bookkeeping, not Android/Windows behavioral equivalence. The source
manifest describes the stated baseline, so it must not be compared blindly with
later working-tree bytes. Behavior still needs each row's targeted regression.
"""

import collections
import json
import re
from pathlib import Path


def main():
    root = Path(__file__).resolve().parent.parent
    path = root / "docs/source-rules/android-capabilities.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    errors = []
    rows = data["capabilities"]
    ids = [row["id"] for row in rows]
    known = set(ids)
    allowed = set(data["metadata"]["statusMeaning"])
    if len(known) != len(ids):
        errors.append("duplicate capability ID")
    if len(rows) != data["metadata"]["capabilityCount"]:
        errors.append("capability count differs from metadata")
    counts = dict(collections.Counter(row["status"] for row in rows))
    if counts != data["metadata"]["counts"]:
        errors.append("status counts differ from metadata")

    required = ("category", "signature", "semantics", "android", "windows",
                "consumer", "tests", "status", "baselineStatus", "gap",
                "priority", "plan")
    for row in rows:
        for key in required:
            if key not in row:
                errors.append(f'{row["id"]}: missing {key}')
        if row["status"] not in allowed or row["baselineStatus"] not in allowed:
            errors.append(f'{row["id"]}: unknown status')
        if not row["android"]:
            errors.append(f'{row["id"]}: missing fixed Android reference')
        if row["status"] == "verified":
            if not row["windows"] or not row["tests"]:
                errors.append(f'{row["id"]}: verified without evidence')
        for ref in row.get("currentEvidence", {}).get("references", []):
            match = re.fullmatch(r"(.+):(\d+)(?:[-–](\d+))?", ref)
            if not match:
                errors.append(f'{row["id"]}: invalid current reference {ref}')
                continue
            target = root / match[1]
            if not target.is_file():
                errors.append(f'{row["id"]}: missing current file {match[1]}')
                continue
            size = len(target.read_text(encoding="utf-8-sig").splitlines())
            first, last = int(match[2]), int(match[3] or match[2])
            if not 1 <= first <= last <= size:
                errors.append(f'{row["id"]}: invalid current line range {ref}')

    manifest = data["sourceManifest"]
    if len({item["file"] for item in manifest}) != len(manifest):
        errors.append("duplicate source manifest path")
    if len(manifest) != data["metadata"]["sourceFileCount"]:
        errors.append("source manifest count differs from metadata")
    for item in manifest:
        if not re.fullmatch(r"[a-f0-9]{64}", item["sha256"]):
            errors.append(f'invalid source fingerprint: {item["file"]}')

    indexed = excluded = 0
    for module in data["moduleCoverage"].values():
        for origin, members in module.get("declarationCoverage", {}).items():
            for member in members:
                if member not in known:
                    errors.append(f"dangling declaration index: {origin}: {member}")
        for source in module.get("declarationAudit", []):
            for declaration in source["functionDeclarations"]:
                if declaration.get("ids"):
                    indexed += 1
                elif declaration.get("exclusion"):
                    excluded += 1
                else:
                    errors.append(f'unaccounted declaration: {source["file"]}: '
                                  f'{declaration["line"]}')

    print(json.dumps(dict(rows=len(rows), statuses=counts,
                          manifestFiles=len(manifest), indexedDeclarations=indexed,
                          excludedDeclarations=excluded, errors=errors),
                     ensure_ascii=False, indent=2))
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
