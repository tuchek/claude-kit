#!/usr/bin/env python3
"""
translate.py — Extract untranslated strings from Localizable.xcstrings and merge translations back.

Commands:
    extract              Output JSON list of strings missing translations for any target language.
    merge [--create] FILE  Merge translations into xcstrings. --create adds keys not yet in xcstrings.
    stats                Show per-language translation coverage.
"""

import json
import re
import sys
from pathlib import Path

XCSTRINGS_PATH = Path(__file__).parent.parent / "Pulse" / "Localizable.xcstrings"
TARGET_LANGUAGES = ["sr-Latn", "hu", "hr", "rue"]

# Strings that are pure punctuation, whitespace, or format specifiers — not translatable
SKIP_PATTERNS = [
    re.compile(r"^\s*$"),                    # empty / whitespace
    re.compile(r"^[·•…—–\-\?\!\.\,\:\;]+$"), # punctuation only
    re.compile(r"^(%[@lld\d\$\s])+$"),       # pure format specifiers
]


def load_xcstrings():
    with open(XCSTRINGS_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def save_xcstrings(data):
    """Save xcstrings in Xcode-compatible format (space before colons, expanded empty dicts)."""
    # Sort language codes and nested keys within each entry's localizations,
    # but preserve top-level string key order from the file (Xcode uses ICU collation
    # which differs from Python's lexicographic sort)
    for entry in data.get("strings", {}).values():
        if isinstance(entry, dict) and "localizations" in entry:
            sorted_locs = {}
            for lang in sorted(entry["localizations"]):
                lang_data = entry["localizations"][lang]
                if isinstance(lang_data, dict):
                    sorted_lang = {}
                    for k in sorted(lang_data):
                        val = lang_data[k]
                        sorted_lang[k] = dict(sorted(val.items())) if isinstance(val, dict) else val
                    sorted_locs[lang] = sorted_lang
                else:
                    sorted_locs[lang] = lang_data
            entry["localizations"] = sorted_locs

    raw = json.dumps(data, indent=2, ensure_ascii=False, separators=(",", " : "))

    # Expand empty dicts to match Xcode format: {} → {\n\n<indent>}
    lines = raw.split("\n")
    result = []
    for line in lines:
        rstripped = line.rstrip()
        if rstripped.endswith(" : {}") or rstripped.endswith(" : {},"):
            has_comma = rstripped.endswith(",")
            indent_str = line[: len(line) - len(line.lstrip())]
            content = rstripped.lstrip()
            content = content[: -(3 if has_comma else 2)]  # strip '{}' or '{},'
            result.append(indent_str + content + "{")
            result.append("")
            result.append(indent_str + "}" + ("," if has_comma else ""))
        else:
            result.append(line)

    with open(XCSTRINGS_PATH, "w", encoding="utf-8") as f:
        f.write("\n".join(result))


def should_skip(key, entry):
    """Return True if this string should not be translated."""
    # Skip stale strings
    if entry.get("extractionState") == "stale":
        return True
    # Skip strings matching non-translatable patterns
    for pattern in SKIP_PATTERNS:
        if pattern.match(key):
            return True
    # Skip very short strings (1-2 chars) that are likely symbols
    if len(key.strip()) <= 2 and not any(c.isalpha() for c in key):
        return True
    return False


def get_missing_languages(entry):
    """Return list of target languages missing translations for this entry."""
    localizations = entry.get("localizations", {})
    missing = []
    for lang in TARGET_LANGUAGES:
        lang_data = localizations.get(lang, {})
        string_unit = lang_data.get("stringUnit", {})
        # Missing if no entry, or state is not "translated"
        if string_unit.get("state") != "translated" or not string_unit.get("value"):
            missing.append(lang)
    return missing


def cmd_extract():
    data = load_xcstrings()
    strings = data.get("strings", {})

    untranslated = []
    for key in sorted(strings.keys()):
        entry = strings[key]
        if should_skip(key, entry):
            continue
        missing = get_missing_languages(entry)
        if missing:
            untranslated.append({
                "key": key,
                "missing": missing,
            })

    print(json.dumps(untranslated, indent=2, ensure_ascii=False))
    print(f"\n// {len(untranslated)} strings need translation", file=sys.stderr)


def cmd_merge(translations_path, create_keys=False):
    data = load_xcstrings()
    strings = data.get("strings", {})

    with open(translations_path, "r", encoding="utf-8") as f:
        translations = json.load(f)

    added = 0
    created = 0
    skipped = 0

    for key, lang_map in translations.items():
        if key not in strings:
            if create_keys:
                strings[key] = {
                    "localizations": {
                        "en": {"stringUnit": {"state": "translated", "value": key}}
                    }
                }
                created += 1
            else:
                skipped += 1
                continue

        entry = strings[key]
        if "localizations" not in entry:
            entry["localizations"] = {}

        for lang, value in lang_map.items():
            if lang not in TARGET_LANGUAGES:
                continue
            if not value or not value.strip():
                continue

            # Don't overwrite existing translations
            existing = entry["localizations"].get(lang, {}).get("stringUnit", {})
            if existing.get("state") == "translated" and existing.get("value"):
                continue

            entry["localizations"][lang] = {
                "stringUnit": {
                    "state": "translated",
                    "value": value,
                }
            }
            added += 1

    save_xcstrings(data)
    parts = [f"{added} translations added"]
    if created:
        parts.append(f"{created} keys created")
    if skipped:
        parts.append(f"{skipped} keys skipped (not in xcstrings, use --create to add)")
    print(f"Merged: {', '.join(parts)}", file=sys.stderr)


def cmd_stats():
    data = load_xcstrings()
    strings = data.get("strings", {})

    total = 0
    translatable = 0
    per_lang = {lang: 0 for lang in TARGET_LANGUAGES}
    stale = 0

    for key, entry in strings.items():
        total += 1
        if should_skip(key, entry):
            if entry.get("extractionState") == "stale":
                stale += 1
            continue
        translatable += 1
        localizations = entry.get("localizations", {})
        for lang in TARGET_LANGUAGES:
            lang_data = localizations.get(lang, {})
            string_unit = lang_data.get("stringUnit", {})
            if string_unit.get("state") == "translated" and string_unit.get("value"):
                per_lang[lang] += 1

    print(f"Total strings:       {total}")
    print(f"Translatable:        {translatable}")
    print(f"Stale (skipped):     {stale}")
    print(f"Non-translatable:    {total - translatable - stale}")
    print()
    print("Coverage by language:")
    for lang in TARGET_LANGUAGES:
        count = per_lang[lang]
        pct = (count / translatable * 100) if translatable else 0
        print(f"  {lang:10s}  {count:4d} / {translatable}  ({pct:.1f}%)")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)

    cmd = sys.argv[1]

    if cmd == "extract":
        cmd_extract()
    elif cmd == "merge":
        if len(sys.argv) < 3:
            print("Usage: translate.py merge [--create] <translations.json>", file=sys.stderr)
            sys.exit(1)
        create = "--create" in sys.argv
        path = [a for a in sys.argv[2:] if a != "--create"][0]
        cmd_merge(path, create_keys=create)
    elif cmd == "stats":
        cmd_stats()
    else:
        print(f"Unknown command: {cmd}", file=sys.stderr)
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main()
