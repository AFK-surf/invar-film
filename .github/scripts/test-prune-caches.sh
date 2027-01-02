#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PRUNE="$SCRIPT_DIR/prune-caches.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

NOW="2027-01-02T02:00:00Z"
PIN="0000000000000000000000000000000000000000"
OLD="9999999999999999999999999999999999999999"
H1="1111111111111111111111111111111111111111111111111111111111111111"
H2="2222222222222222222222222222222222222222222222222222222222222222"
H3="3333333333333333333333333333333333333333333333333333333333333333"
H4="4444444444444444444444444444444444444444444444444444444444444444"
PASS=0

assert_contains() {
  local haystack="$1" needle="$2" msg="$3"
  if ! printf '%s\n' "$haystack" | grep -qF -- "$needle"; then
    echo "FAIL: $msg (missing: $needle)" >&2
    printf '%s\n' "$haystack" >&2
    exit 1
  fi
}

assert_not_contains() {
  local haystack="$1" needle="$2" msg="$3"
  if printf '%s\n' "$haystack" | grep -qF -- "$needle"; then
    echo "FAIL: $msg (unexpected: $needle)" >&2
    printf '%s\n' "$haystack" >&2
    exit 1
  fi
}

ok() { PASS=$((PASS + 1)); echo "ok - $1"; }

# 1. Core retention rules (slurped multi-page snapshot, fractional seconds)
cat > "$TMP/cases.json" <<EOF
[
  {"total_count": 17, "actions_caches": [
    {"id": 1, "ref": "refs/heads/main", "key": "pion-toolchain-linux-x64-${PIN}", "size_in_bytes": 5000000, "created_at": "2026-12-20T00:00:00Z", "last_accessed_at": "2026-12-20T00:00:00Z"},
    {"id": 2, "ref": "refs/heads/main", "key": "pion-toolchain-macos-arm64-${PIN}", "size_in_bytes": 5000000, "created_at": "2026-12-20T00:00:00Z", "last_accessed_at": "2026-12-20T00:00:00Z"},
    {"id": 3, "ref": "refs/heads/main", "key": "apt-debs-ubuntu2404-gtk4-mesa-v1", "size_in_bytes": 20000000, "created_at": "2026-12-20T00:00:00Z", "last_accessed_at": "2026-12-20T00:00:00Z"},
    {"id": 4, "ref": "refs/heads/main", "key": "pion-toolchain-linux-x64-${OLD}", "size_in_bytes": 5000000, "created_at": "2026-12-28T00:00:00Z", "last_accessed_at": "2026-12-29T00:00:00Z"},
    {"id": 5, "ref": "refs/heads/main", "key": "pion-toolchain-macos-arm64-${OLD}", "size_in_bytes": 5000000, "created_at": "2026-12-30T00:00:00Z", "last_accessed_at": "2026-12-31T00:00:00Z"},
    {"id": 11, "ref": "refs/heads/main", "key": "pion-deps-linux-x64-${OLD}-${H1}", "size_in_bytes": 100000000, "created_at": "2026-12-25T00:00:00Z", "last_accessed_at": "2027-01-01T20:00:00.123456Z"},
    {"id": 12, "ref": "refs/heads/main", "key": "pion-deps-linux-x64-${OLD}-${H2}", "size_in_bytes": 100000000, "created_at": "2026-12-26T00:00:00Z", "last_accessed_at": "2027-01-01T18:00:00Z"},
    {"id": 13, "ref": "refs/heads/main", "key": "pion-deps-linux-x64-${PIN}-${H3}", "size_in_bytes": 100000000, "created_at": "2026-12-27T00:00:00Z", "last_accessed_at": "2026-12-28T00:00:00Z"},
    {"id": 14, "ref": "refs/heads/main", "key": "pion-deps-linux-x64-${PIN}-${H4}", "size_in_bytes": 100000000, "created_at": "2026-12-26T00:00:00Z", "last_accessed_at": "2026-12-27T00:00:00Z"}
  ]},
  {"total_count": 17, "actions_caches": [
    {"id": 15, "ref": "refs/heads/main", "key": "pion-deps-macos-arm64-${PIN}-${H1}", "size_in_bytes": 80000000, "created_at": "2026-12-29T00:00:00Z", "last_accessed_at": "2026-12-30T00:00:00Z"},
    {"id": 16, "ref": "refs/heads/main", "key": "pion-deps-macos-arm64-${OLD}-${H2}", "size_in_bytes": 80000000, "created_at": "2026-12-28T00:00:00Z", "last_accessed_at": "2026-12-29T00:00:00Z"},
    {"id": 17, "ref": "refs/heads/main", "key": "pion-linux-x64-${OLD}-${H1}", "size_in_bytes": 200000000, "created_at": "2026-12-27T00:00:00Z", "last_accessed_at": "2026-12-28T00:00:00.500Z"},
    {"id": 18, "ref": "refs/heads/main", "key": "pion-macos-arm64-${OLD}-${H2}", "size_in_bytes": 200000000, "created_at": "2026-12-30T00:00:00Z", "last_accessed_at": "2026-12-31T00:00:00Z"},
    {"id": 19, "ref": "refs/heads/main", "key": "unknown-custom-cache-v1", "size_in_bytes": 50000000, "created_at": "2026-12-01T00:00:00Z", "last_accessed_at": "2026-12-01T00:00:00Z"},
    {"id": 20, "ref": "refs/pull/9/merge", "key": "unknown-pr-cache-v1", "size_in_bytes": 50000000, "created_at": "2026-12-01T00:00:00Z", "last_accessed_at": "2026-12-01T00:00:00Z"},
    {"id": 21, "ref": "refs/pull/9/merge", "key": "apt-debs-ubuntu2404-gtk4-mesa-v1", "size_in_bytes": 20000000, "created_at": "2026-12-28T00:00:00Z", "last_accessed_at": "2026-12-28T00:00:00Z"},
    {"id": 22, "ref": "refs/pull/8/merge", "key": "pion-deps-linux-x64-${OLD}-${H3}", "size_in_bytes": 90000000, "created_at": "2026-12-20T00:00:00Z", "last_accessed_at": "2026-12-24T00:00:00Z"}
  ]}
]
EOF

OUT="$(bash "$PRUNE" --input "$TMP/cases.json" --pin "$PIN" --now "$NOW")"
assert_contains "$OUT" "dry_run=true" "offline forces dry-run"
assert_contains "$OUT" "total=17 keep=13 delete=4 deferred=0 unrecognized=2" "exact counts"
assert_contains "$OUT" "Candidate 4 [old_toolchain]" "old toolchain >72h deleted"
assert_contains "$OUT" "Candidate 14 [old_deps]" "older current-pin deps beyond top2+newest deleted"
assert_contains "$OUT" "Candidate 17 [legacy]" "legacy >72h deleted"
assert_contains "$OUT" "Candidate 22 [non_main]" "non-main recognized >168h deleted"
for kept_id in 1 2 3 5 11 12 13 15 16 18 19 20 21; do
  assert_not_contains "$OUT" "Candidate ${kept_id} " "id ${kept_id} must be kept"
done
ok "retention rules, last_accessed_at sort, current-pin guard, unrecognized skip, TTLs"

# 2. Fake gh shim tests: dry-run never deletes; busy defers toolchain; verify skips changed; 404 ignored
mkdir -p "$TMP/bin"
cat > "$TMP/fake_caches.json" <<EOF
[
  {"total_count": 3, "actions_caches": [
    {"id": 101, "ref": "refs/heads/main", "key": "pion-toolchain-linux-x64-${OLD}", "size_in_bytes": 5000000, "created_at": "2026-12-28T00:00:00Z", "last_accessed_at": "2026-12-29T00:00:00Z"},
    {"id": 102, "ref": "refs/heads/main", "key": "pion-linux-x64-${OLD}-${H1}", "size_in_bytes": 100000000, "created_at": "2026-12-27T00:00:00Z", "last_accessed_at": "2026-12-28T00:00:00Z"},
    {"id": 103, "ref": "refs/heads/main", "key": "pion-linux-x64-${OLD}-${H2}", "size_in_bytes": 100000000, "created_at": "2026-12-27T00:00:00Z", "last_accessed_at": "2026-12-28T00:00:00Z"}
  ]}
]
EOF
cat > "$TMP/bin/gh" <<'SHIM'
#!/usr/bin/env bash
echo "$*" >> "$FAKE_LOG"
if [ "$1" = "api" ] && [ "${2:-}" = "--paginate" ]; then
  cat "$FAKE_CACHES"
elif [ "$1" = "api" ] && [ "${2:-}" = "-X" ] && [ "${3:-}" = "DELETE" ]; then
  if printf '%s' "$4" | grep -q '/102$'; then
    echo "gh: Not Found (HTTP 404)" >&2; exit 1
  fi
  echo "{}"
elif [ "$1" = "api" ] && printf '%s' "$2" | grep -q 'status=in_progress'; then
  if [ "${FAKE_BUSY:-0}" = "1" ]; then
    echo '{"workflow_runs":[{"id":999,"created_at":"2027-01-02T01:55:00Z","updated_at":"2027-01-02T01:55:00Z"}]}'
  else
    echo '{"workflow_runs":[]}'
  fi
elif [ "$1" = "api" ] && printf '%s' "$2" | grep -q 'status=queued'; then
  echo '{"workflow_runs":[]}'
elif [ "$1" = "api" ] && printf '%s' "$2" | grep -q 'actions/caches?ref='; then
  if printf '%s' "$2" | grep -q "$H2"; then
    # Simulate cache touched concurrently -> must skip delete
    echo '{"total_count":1,"actions_caches":[{"id":103,"ref":"refs/heads/main","key":"pion-linux-x64-'"$OLD"'-'"$H2"'","size_in_bytes":100000000,"created_at":"2026-12-27T00:00:00Z","last_accessed_at":"2027-01-02T01:59:00Z"}]}'
  else
    echo '{"total_count":1,"actions_caches":[{"id":102,"ref":"refs/heads/main","key":"pion-linux-x64-'"$OLD"'-'"$H1"'","size_in_bytes":100000000,"created_at":"2026-12-27T00:00:00Z","last_accessed_at":"2026-12-28T00:00:00Z"}]}'
  fi
else
  echo "unexpected gh call: $*" >&2; exit 2
fi
SHIM
chmod +x "$TMP/bin/gh"

: > "$TMP/gh.log"
DRY_OUT="$(PATH="$TMP/bin:$PATH" FAKE_LOG="$TMP/gh.log" FAKE_CACHES="$TMP/fake_caches.json" OLD="$OLD" H1="$H1" H2="$H2" \
  DRY_RUN=false bash "$PRUNE" --dry-run --pin "$PIN" --now "$NOW")"
assert_contains "$DRY_OUT" "dry_run=true" "--dry-run overrides DRY_RUN=false"
assert_not_contains "$(cat "$TMP/gh.log")" "-X DELETE" "dry-run must never issue DELETE"
ok "dry-run never sends DELETE"

: > "$TMP/gh.log"
APPLY_OUT="$(PATH="$TMP/bin:$PATH" FAKE_LOG="$TMP/gh.log" FAKE_CACHES="$TMP/fake_caches.json" FAKE_BUSY=1 OLD="$OLD" H1="$H1" H2="$H2" \
  GITHUB_REPOSITORY="AFK-surf/invar-film" GITHUB_REF="refs/heads/main" GITHUB_RUN_ID="1" \
  DRY_RUN=false bash "$PRUNE" --pin "$PIN" --now "$NOW")"
assert_contains "$APPLY_OUT" "deferred=1" "busy run defers old toolchain"
assert_contains "$APPLY_OUT" "Already removed 102" "404 on DELETE is ignored"
assert_contains "$APPLY_OUT" "Cache 103 changed or vanished, skipping" "modified cache skipped"
assert_not_contains "$(cat "$TMP/gh.log")" "/101" "deferred toolchain not deleted"
assert_not_contains "$(cat "$TMP/gh.log")" "/103" "modified cache not deleted"
ok "busy deferral, pre-delete verification, and 404 handling"

echo "PASS: ${PASS} test groups"
