"""The mechanical check behind a string-only pull request (D-011).

Proves: the ARBs parse; no key added; a removed key is one nothing references; every
placeholder keeps its name, its number of uses and its form; every Arabic plural carries
Arabic's branches; no repeated key; no empty Arabic value where English has text. The
generated file matching `flutter gen-l10n` is the `preview` check's job, not this one.

A removal used to be refused outright, because a translation round that loses a key is
a screen that stops speaking. That refusal also held back the dead keys - strings no
source file reads, left behind by screens that were replaced - and a key nothing
references cannot be lost by removing it. So a removal passes only when this diff
proves it is dead: every removed key is absent from every source file outside
`lib/l10n/`. An addition still fails, a placeholder change still fails, and a removal
of a key a screen still reads fails and names the key.

check_strings.py <base-ref> <head-ref> -> NOT-STRING-ONLY, STRING-ONLY OK, or FAILED.
"""

import json
from pathlib import Path
import re
import subprocess
import sys

FILES = re.compile(r"^lib/l10n/(app_[A-Za-z_]+\.arb|app_localizations[A-Za-z_]*\.dart)$")
# Arabic's branches; =1 and =2 are how this project's ARB files write one and two.
NEEDED = {"one": ("one", "=1"), "two": ("two", "=2"),
          "few": ("few",), "many": ("many",), "other": ("other",)}


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, check=True).stdout


def load(text, path):
    """The ARB as a dict, refusing one that repeats a key."""
    dupes = []
    def hook(pairs):
        keys = [key for key, _ in pairs]
        dupes.extend(key for key in keys if keys.count(key) > 1)
        return dict(pairs)
    data = json.loads(text, object_pairs_hook=hook)
    if dupes:
        raise ValueError("%s repeats %s" % (path, ", ".join(sorted(set(dupes)))))
    return data



# The identifiers the app's own source uses. A removed key that appears here is a
# screen that would stop speaking; one that does not is a string nobody reads.
IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
SOURCE_ROOT = "lib"
SKIP = "/l10n/"


def referenced_names():
    """Every identifier any Dart file in the repository uses, tests included.

    A test that calls `l10n.bank_hours` is a key that is still read: twelve keys
    looked dead when only `lib/` was scanned.
    """
    names = set()
    for root in ("lib", "test"):
        for path in sorted(Path(root).rglob("*.dart")):
            if SKIP in "/" + str(path):
                continue
            names.update(IDENT.findall(path.read_text(encoding="utf-8", errors="ignore")))
    return names

def args_of(value):
    counts, forms, i = {}, {}, 0
    while i < len(value):
        if value[i] == "{":
            match = re.match(r"\s*([A-Za-z_][A-Za-z0-9_]*)\s*", value[i + 1:])
            if match:
                name = match.group(1)
                kind = re.match(r",\s*([A-Za-z]+)", value[i + 1 + match.end():])
                counts[name] = counts.get(name, 0) + 1
                forms.setdefault(name, set()).add(kind.group(1) if kind else "plain")
                i += 1 + match.end()
                continue
        i += 1
    return counts, forms


def branches(value):
    found = set()
    for match in re.finditer(r",\s*(plural|selectordinal)\s*,", value):
        depth, i, start = 1, match.end(), match.end()
        while i < len(value) and depth:
            depth += {"{": 1, "}": -1}.get(value[i], 0)
            i += 1
        found |= {b.group(1) for b in
                  re.finditer(r"(?:^|\s)(=\d+|[A-Za-z]+)\s*\{", value[start:i - 1])}
    return found


def main():
    base, head = sys.argv[1], sys.argv[2]
    files = [f for f in git("diff", "--name-only", base, head).split() if f]
    outside = [f for f in files if not FILES.match(f)]
    if outside:
        print("NOT-STRING-ONLY: %d outside lib/l10n, first %s" % (len(outside), outside[0]))
        return 0
    changed = 0
    for path in sorted(f for f in files if f.endswith(".arb")):
        try:
            old = load(git("show", "%s:%s" % (base, path)), path)
            new = load(git("show", "%s:%s" % (head, path)), path)
            english = {}
            if path.endswith("_ar.arb"):
                english = load(git("show", "%s:%s" % (head, path.replace("_ar.arb", "_en.arb"))), path)
        except Exception as error:
            print("FAILED: %s" % error)
            return 1
        added = set(new) - set(old)
        if added:
            print("FAILED: %s keys added %s" % (path, sorted(added)[:5]))
            return 1
        removed = {k for k in set(old) - set(new) if not k.startswith("@")}
        if removed:
            live = sorted(removed & referenced_names())
            if live:
                print("FAILED: %s removed %d key(s) the source still reads: %s"
                      % (path, len(live), live[:5]))
                return 1
            print("REMOVED %d dead key(s) from %s, none referenced by any source file"
                  % (len(removed), path))
            changed += len(removed)
        for key in sorted(old):
            # A key this diff removed is not in `new` to compare: the removal
            # was judged above, and reading it here raised a KeyError on the
            # first batch that actually removed something.
            if key.startswith("@") or key not in new:
                continue
            if old[key] == new[key]:
                continue
            was, now = args_of(old[key]), args_of(new[key])
            if was[0] != now[0]:
                print("FAILED: %s %s placeholders %s -> %s" % (path, key, was[0], now[0]))
                return 1
            for name, form in was[1].items():
                if now[1].get(name) != form:
                    print("FAILED: %s %s {%s} form %s -> %s"
                          % (path, key, name, sorted(form), sorted(now[1].get(name, []))))
                    return 1
            if path.endswith("_ar.arb"):
                if english.get(key, " ").strip() and not new[key].strip():
                    print("FAILED: %s %s empty where English has text" % (path, key))
                    return 1
                for name, form in now[1].items():
                    if form & {"plural", "selectordinal"}:
                        missing = [n for n, ok in NEEDED.items()
                                   if not branches(new[key]).intersection(ok)]
                        if missing:
                            print("FAILED: %s %s plural {%s} missing %s"
                                  % (path, key, name, ", ".join(sorted(missing))))
                            return 1
            changed += 1
    if not changed:
        print("FAILED: no string changed")
        return 1
    print("STRING-ONLY OK: %d file(s), %d string(s) changed, placeholders and keys intact, "
          "Arabic branches present" % (len(files), changed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
