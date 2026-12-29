"""Validate all packaged languages, including deferred AppKit status keys."""
import json
from pathlib import Path
import plistlib
import re
import subprocess

root = Path(__file__).resolve().parents[1]
info = plistlib.loads((root / "Info.plist").read_bytes())
languages = info["CFBundleLocalizations"]
if set(languages) != {p.stem for p in (root / "Resources").glob("*.lproj")}:
    raise SystemExit("Info.plist and Resources disagree about supported languages")
if info["CFBundleDevelopmentRegion"] != "en" or "en" not in languages:
    raise SystemExit("The fallback language must be English")


def read(code, table):
    path = root / "Resources" / (code + ".lproj") / (table + ".strings")
    data = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(path)]))
    if len(data) != len(re.findall(r'^\s*"[^"]+"\s*=', path.read_text(), re.M)):
        raise SystemExit(f"{path}: duplicate or malformed keys")
    for key, value in data.items():
        if not value.strip() or key == value:
            raise SystemExit(f"{code}: missing translation for {key}")
    return data


def arguments(value):
    # Only NSString arguments. Never pass translator-supplied numeric/pointer formats to Foundation.
    pattern = r"%(?:([1-9]\d*)\$)?@"
    if "%" in re.sub(pattern, "", value):
        raise SystemExit(f"Unsupported format in {value}")
    fields = re.findall(pattern, value)
    if any(fields) and (not all(fields) or sorted(map(int, fields)) != list(range(1, len(fields) + 1))):
        raise SystemExit(f"Invalid positional format in {value}")
    return len(fields)


sources = "\n".join(p.read_text() for p in (root / "Sources").iterdir() if p.suffix in {".m", ".swift"})
keys = set(re.findall(r'\bL(?:Key)?\(@?"([\w.]+)"', sources))
keys.update(re.findall(r'= "((?:page|layout)\.\w+)"', sources))
for table, required in [("Localizable", keys), ("InfoPlist", {"CFBundleName", "CFBundleDisplayName", "NSCameraUsageDescription"})]:
    reference = read("en", table)
    for lang in languages:
        rows = read(lang, table)
        names = ["app.name"] if table == "Localizable" else ["CFBundleName", "CFBundleDisplayName"]
        if any(rows.get(key) != info["CFBundleDisplayName"] for key in names):
            raise SystemExit(f"{lang}/{table}: app name differs from Info.plist")
        if table == "Localizable" and any(arguments(rows[key]) != 1 for key in ("panel.quit", "settings.title", "setup.title")):
            raise SystemExit(f"{lang}: missing app name placeholder")
        if rows.keys() != required:
            raise SystemExit(f"{lang}/{table}: missing {required - rows.keys()}, unused {rows.keys() - required}")
        for key, value in rows.items():
            if arguments(value) != arguments(reference[key]):
                raise SystemExit(f"{lang}: placeholder mismatch in {key}")
print(f"Localization checks passed for {len(languages)} languages, {len(keys)} UI strings and app names.")
