#!/usr/bin/env python3
"""Project checks that neither the compiler nor the tests cover.

Usage: check-project.py [derived-data]
With a derived-data folder from a build, texts used in code but missing from the
string catalog are found as well.
"""
import json
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "EasySchengen/Localizable.xcstrings"
LANGUAGES = ["de"]
# Compiled separately by qa.sh --benchmark.
NOT_IN_PROJECT = {"SchengenPerformanceBenchmark.swift"}

problems = []
project = (ROOT / "EasySchengen.xcodeproj/project.pbxproj").read_text(encoding="utf-8")

# The App Store requires the widget's version and build number to match the app's.
for setting in ("MARKETING_VERSION", "CURRENT_PROJECT_VERSION"):
    values = sorted(set(re.findall(rf"\b{setting} = ([^;]+);", project)))
    if len(values) != 1:
        problems.append(f"{setting} differs between targets: {', '.join(values) or 'not set'}")

# A Swift file that belongs to no target is silently ignored, tests included.
for folder in ("EasySchengen", "EasySchengenWidget", "Tests", "UITests"):
    for path in sorted((ROOT / folder).rglob("*.swift")):
        if path.name not in NOT_IN_PROJECT and f"/* {path.name} in Sources */" not in project:
            problems.append(f"{path.relative_to(ROOT)} is not part of any target")


def untranslated(node):
    """True if any string below a catalog localization is empty or not marked translated."""
    if "stringUnit" in node:
        unit = node["stringUnit"]
        return unit.get("state") != "translated" or not unit.get("value")
    return any(untranslated(child) for child in node.values() if isinstance(child, dict))


with tempfile.TemporaryDirectory() as folder:
    catalog = pathlib.Path(folder) / CATALOG.name
    shutil.copy(CATALOG, catalog)
    if len(sys.argv) > 1:
        # Reused build folders still contain the texts of deleted source files.
        sources = {path.stem for path in ROOT.glob("EasySchengen*/**/*.swift")}
        strings = [str(path) for path in pathlib.Path(sys.argv[1]).rglob("*.stringsdata") if path.stem in sources]
        if not strings:
            sys.exit(f"No .stringsdata files in {sys.argv[1]}, build first")
        command = ["xcrun", "xcstringstool", "sync", str(catalog), "--skip-marking-strings-stale"]
        for path in strings:
            command += ["--stringsdata", path]
        subprocess.run(command, check=True)
    for key, entry in json.loads(catalog.read_text(encoding="utf-8"))["strings"].items():
        if entry.get("shouldTranslate") is False:
            continue
        for language in LANGUAGES:
            translation = entry.get("localizations", {}).get(language)
            if not translation or untranslated(translation):
                problems.append(f"No {language} translation for \"{key}\"")

for problem in problems:
    print(f"error: {problem}")
if problems:
    sys.exit(1)
print("Project checks passed")
