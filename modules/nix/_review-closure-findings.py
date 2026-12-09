#!/usr/bin/env python3
"""Accept a Grype threshold failure only for findings already reviewed on this build."""

import json
from pathlib import Path
import sys


# Scope these exceptions to the exact Nix derivation, not the package version:
# other builds with the same version can have a different patch set.
GLIBC_BUILD = "/nix/store/cdmb7ba2vi4w76rf0icdikw9mkcd66ih-glibc-2.44-79.drv"
GLIBC_EXCEPTIONS = {
    "CVE-2019-1010022": "upstream disputes security impact; Debian rates it unimportant",
    "CVE-2019-1010023": "upstream disputes security impact; Debian rates it unimportant",
    "CVE-2026-0861": "upstream affected range ends at 2.42",
    "CVE-2026-19499": "strfmon fix included in 2.44-master.patch",
    "CVE-2026-84243": "gettext LANGUAGE traversal fix included in 2.44-master.patch",
}


def review(report):
    reviewed = []
    for match in report["matches"]:
        vulnerability = match["vulnerability"]
        if vulnerability["severity"].lower() not in {"high", "critical"}:
            continue
        artifact = match["artifact"]
        cve = vulnerability["id"]
        if (
            artifact["id"] != GLIBC_BUILD or artifact["name"] != "glibc"
            or artifact["type"] != "nix" or cve not in GLIBC_EXCEPTIONS
        ):
            return False
        reviewed.append(cve)

    # Exit 2 without any explainable threshold findings isn't an approval.
    for cve in sorted(set(reviewed)):
        print(f"Reviewed exception: {cve} ({GLIBC_BUILD}): {GLIBC_EXCEPTIONS[cve]}")
    return bool(reviewed)


def main():
    try:
        report = json.loads(Path(sys.argv[1]).read_text())
        return 0 if review(report) else 2
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        print(f"Cannot verify Grype threshold findings: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
