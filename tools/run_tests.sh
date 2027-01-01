#!/usr/bin/env bash
# Runs the GUT unit tests headless.
# Usage: [GODOT=<path to Godot 4.8 console executable>] bash tools/run_tests.sh
# GUT alone can exit 0 when a test script fails to parse, so the log is checked too.
set -uo pipefail

godot=${GODOT:-godot}
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
command -v "$godot" >/dev/null 2>&1 || {
	echo "run_tests: Godot not found: $godot (set GODOT)" >&2
	exit 1
}

log=$(mktemp) || exit 1
trap 'rm -f "$log"' EXIT

fail() {
	echo "run_tests: $1" >&2
	exit 1
}

# Builds the class cache that GUT and the tests rely on (needed on a fresh clone).
"$godot" --headless --path . --import >"$log" 2>&1 || {
	cat "$log"
	fail "import failed"
}
if grep -qE 'SCRIPT ERROR|Parse Error' "$log"; then
	cat "$log"
	fail "script errors during import"
fi

# If GUT itself fails to load, Godot never quits, so bound the run where possible.
limit=()
if command -v timeout >/dev/null 2>&1; then
	limit=(timeout "${TEST_TIMEOUT:-300}")
fi

${limit[@]+"${limit[@]}"} "$godot" --headless --path . -s res://addons/gut/gut_cmdln.gd \
	-gdir=res://test -ginclude_subdirs -gexit 2>&1 | tee "$log"
status=${PIPESTATUS[0]}

[ "$status" -eq 0 ] || fail "tests failed (exit $status)"
if grep -qE 'Parse Error|Ignoring script' "$log"; then
	fail "parse errors or ignored test scripts"
fi
grep -qE '^Tests +[1-9]' "$log" || fail "no tests ran"
grep -q 'All tests passed!' "$log" || fail "not all tests passed"
