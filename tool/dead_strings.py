"""Finds the strings no screen reads, and takes them out of both ARB files.

A key is dead when no Dart file in the repository names it - not `lib/`, not
`test/`, nothing outside the generated localisations. The localisations are
build output, so the key survives there until the next `flutter gen-l10n`;
nothing else reads it.

    dead_strings.py --list              every dead key, one per line
    dead_strings.py --remove N          take the first N of them out of both ARBs
    dead_strings.py --check             fail when a key is dead but still present

The removal edits the files line by line rather than re-serialising them: the
ARB carries metadata blocks whose order matters to `arb_metadata_order_test`,
and a JSON round-trip would rewrite every line of a 3,000-line file. A block is
removed with its braces matched, so a nested placeholder cannot leave half a
block behind, and the last entry's trailing comma is repaired.
"""

import json
import re
import sys
from pathlib import Path

EN = "lib/l10n/app_en.arb"
AR = "lib/l10n/app_ar.arb"
IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


def referenced_names():
    """Every identifier any Dart file in the repository uses, localisations aside."""
    names = set()
    for root in ("lib", "test"):
        for path in Path(root).rglob("*.dart"):
            if "/l10n/" in "/" + str(path):
                continue
            names.update(IDENT.findall(path.read_text(encoding="utf-8", errors="ignore")))
    return names


def keys_of(path):
    return [k for k in json.loads(Path(path).read_text(encoding="utf-8"))
            if not k.startswith("@")]


def dead_keys():
    used = referenced_names()
    return sorted(k for k in keys_of(EN) if k not in used)


def _block_bounds(lines, key):
    """The line range holding `"key": value` and its `"@key"` block, if any."""
    spans = []
    for i, line in enumerate(lines):
        if line.lstrip().startswith('"%s":' % key):
            spans.append((i, i + 1))
            break
    for i, line in enumerate(lines):
        if line.lstrip().startswith('"@%s":' % key):
            depth = 0
            opened = False
            j = i
            while j < len(lines):
                depth += lines[j].count("{") - lines[j].count("}")
                opened = opened or "{" in lines[j]
                if opened and depth <= 0:
                    break
                j += 1
            spans.append((i, j + 1))
            break
    return spans


def remove_keys(path, keys):
    lines = Path(path).read_text(encoding="utf-8").split("\n")
    for key in keys:
        spans = sorted(_block_bounds(lines, key), reverse=True)
        if not spans:
            raise SystemExit("dead_strings: %s has no key %s" % (path, key))
        for start, end in spans:
            del lines[start:end]
    text = "\n".join(lines)
    # A trailing comma before the closing brace is not JSON: repair it when the
    # entry that carried the last comma was the one removed.
    text = re.sub(r",(\s*\n\})", r"\1", text)
    try:
        json.loads(text)
    except ValueError as error:
        raise SystemExit("dead_strings: %s would not parse: %s" % (path, error))
    Path(path).write_text(text, encoding="utf-8")


def main():
    args = sys.argv[1:]
    dead = dead_keys()
    if not args or args[0] == "--list":
        print("\n".join(dead))
        return 0
    if args[0] == "--check":
        present = set(keys_of(EN)) & set(dead)
        if present:
            print("DEAD KEYS STILL PRESENT: %d, first %s"
                  % (len(present), sorted(present)[:5]))
            return 1
        print("no dead key is present")
        return 0
    if args[0] == "--remove" and len(args) > 1:
        batch = dead[:int(args[1])]
        for path in (EN, AR):
            remove_keys(path, batch)
        print("removed %d dead keys from both ARBs" % len(batch))
        print("\n".join(batch))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
