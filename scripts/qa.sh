#!/bin/bash
# Everything that must pass before a change lands. GitHub Actions runs the same script.
#
#   ./scripts/qa.sh              project checks, unit tests, UI tests, Release build
#   ./scripts/qa.sh --fast       project checks and unit tests only
#   ./scripts/qa.sh --benchmark  everything, then time the calculator
#
# QA_DESTINATION overrides the simulator, QA_RESULTS keeps the .xcresult in that folder.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

mode="${1:-}"
case "$mode" in
    "" | --fast | --benchmark) ;;
    *) echo "Unknown option $mode" >&2; exit 2 ;;
esac

qa_dir=$(mktemp -d /private/tmp/easyschengen-checks.XXXXXX)
own_simulator=""
cleanup() {
    rm -rf "$qa_dir"
    if [[ -n "$own_simulator" ]]; then xcrun simctl shutdown "$own_simulator" 2> /dev/null || true; fi
}
trap cleanup EXIT

# A simulator of our own, so test runs of other projects cannot interfere.
destination="${QA_DESTINATION:-}"
if [[ -z "$destination" ]]; then
    simulator="EasySchengen Tests"
    if ! xcrun simctl list devices available | grep -qF "    $simulator ("; then
        xcrun simctl create "$simulator" "iPhone 17" > /dev/null
    fi
    own_simulator="$simulator"
    # The first boot of a new simulator can outlast the test runner's launch timeout.
    xcrun simctl bootstatus "$simulator" -b > /dev/null
    destination="platform=iOS Simulator,name=$simulator"
fi

echo "== Project checks"
./scripts/check-project.py

test_options=()
derived_data="$qa_dir/derived-data"
if [[ "$mode" == "--fast" ]]; then
    echo "== Unit tests"
    derived_data="$PWD/DerivedData/qa-fast" # Kept (and ignored by Git), so only changes are rebuilt.
    test_options+=(-only-testing:EasySchengenTests)
else
    echo "== Unit and UI tests"
fi
results="${QA_RESULTS:-$qa_dir}/tests.xcresult"
mkdir -p "$(dirname "$results")"
rm -rf "$results"
if ! xcodebuild test \
    -project EasySchengen.xcodeproj \
    -scheme EasySchengen \
    -destination "$destination" \
    -derivedDataPath "$derived_data" \
    -resultBundlePath "$results" \
    -parallel-testing-enabled NO \
    -quiet \
    ${test_options[@]+"${test_options[@]}"}
then
    # -quiet hides the assertion messages.
    xcrun xcresulttool get test-results summary --path "$results" | python3 -c '
import json, sys
for failure in json.load(sys.stdin).get("testFailures", []):
    print("error:", failure["testIdentifierString"], "-", failure["failureText"])
' || true
    exit 1
fi

echo "== Texts used in code are translated"
./scripts/check-project.py "$derived_data"

if [[ "$mode" != "--fast" ]]; then
    echo "== Release build"
    xcodebuild build \
        -project EasySchengen.xcodeproj \
        -scheme EasySchengen \
        -configuration Release \
        -destination "generic/platform=iOS Simulator" \
        -derivedDataPath "$qa_dir/derived-data-release" \
        -quiet \
        CODE_SIGNING_ALLOWED=NO
fi

if [[ "$mode" == "--benchmark" ]]; then
    echo "== Benchmark"
    xcrun swiftc -O -module-cache-path "$qa_dir/module-cache" \
        EasySchengen/Models/Trip.swift EasySchengen/Models/SchengenCalculator.swift \
        Tests/SchengenPerformanceBenchmark.swift -o "$qa_dir/benchmark"
    "$qa_dir/benchmark"
fi

echo "QA passed"
