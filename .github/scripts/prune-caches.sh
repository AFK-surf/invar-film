#!/usr/bin/env bash
set -euo pipefail

# Bounded pruning of AFK-surf/invar-film GitHub Actions caches.
# Only recognized key shapes from .github/workflows/ci.yml qualify;
# unrecognized keys are always skipped.

REPO="${REPO:-AFK-surf/invar-film}"
MAIN_REF="refs/heads/main"
MAIN_TTL_S=$((72 * 3600))
NON_MAIN_TTL_S=$((168 * 3600))
DRY_RUN="${DRY_RUN:-true}"
INPUT=""
PIN=""
NOW=""
FORCE_DRY=""
FORCE_APPLY=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --input) INPUT="${2:?missing value for --input}"; shift 2 ;;
    --pin) PIN="${2:?missing value for --pin}"; shift 2 ;;
    --now) NOW="${2:?missing value for --now}"; shift 2 ;;
    --dry-run) FORCE_DRY=1; shift ;;
    --apply) FORCE_APPLY=1; shift ;;
    *) echo "error: unknown argument: $1" >&2; exit 2 ;;
  esac
done

[ -n "$FORCE_DRY" ] && [ -n "$FORCE_APPLY" ] && { echo "error: --dry-run and --apply conflict" >&2; exit 2; }
[ -n "$INPUT" ] && [ -n "$FORCE_APPLY" ] && { echo "error: --apply cannot be used with --input" >&2; exit 2; }

if [ -n "$INPUT" ] || [ -n "$FORCE_DRY" ]; then
  DRY=true
elif [ -n "$FORCE_APPLY" ]; then
  DRY=false
elif [ "$(printf '%s' "$DRY_RUN" | tr '[:upper:]' '[:lower:]')" = "false" ]; then
  DRY=false
else
  DRY=true
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
[ -n "$PIN" ] || PIN="$(tr -d '[:space:]' < "$REPO_ROOT/PION_SHA")"
[[ "$PIN" =~ ^[0-9a-f]{40}$ ]] || { echo "error: invalid PION_SHA: $PIN" >&2; exit 1; }

[ -n "$NOW" ] || NOW="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
NOW_EPOCH="$(jq -rn --arg t "$NOW" '
  if ($t | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]+)?Z$"))
  then ($t | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601)
  else error("invalid UTC timestamp") end
')"

if [ -z "$INPUT" ]; then
  if [ "${GITHUB_REPOSITORY:-$REPO}" != "$REPO" ] || [ "${GITHUB_REF:-$MAIN_REF}" != "$MAIN_REF" ]; then
    echo "error: live mode restricted to $REPO $MAIN_REF" >&2
    exit 1
  fi
fi

# Fetch snapshot (slurped array of pages or single page object)
if [ -n "$INPUT" ]; then
  SNAPSHOT="$(cat "$INPUT")"
else
  SNAPSHOT="$(gh api --paginate "repos/${REPO}/actions/caches?per_page=100" --slurp)"
fi

# Defer deleting old main toolchain caches while other runs are active/queued.
ALLOW_TOOLCHAINS=true
if [ -z "$INPUT" ] && [ "$DRY" = "false" ]; then
  CUTOFF_RUN=$((NOW_EPOCH - 86400))
  for st in in_progress queued; do
    if ! RUNS_JSON="$(gh api "repos/${REPO}/actions/runs?status=${st}&per_page=100" 2>/dev/null)"; then
      echo "warning: failed to query ${st} runs; deferring toolchain pruning"
      ALLOW_TOOLCHAINS=false
      break
    fi
    OTHER_CNT="$(printf '%s' "$RUNS_JSON" | jq --arg st "$st" --arg self "${GITHUB_RUN_ID:-}" --argjson cutoff "$CUTOFF_RUN" '
      (.workflow_runs // []) | map(
        select((.id | tostring) != $self)
        | select($st != "queued" or (
            [(.created_at | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601),
             (.updated_at | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601)] | max >= $cutoff))
      ) | length
    ')"
    if [ "$OTHER_CNT" -gt 0 ]; then
      ALLOW_TOOLCHAINS=false
      break
    fi
  done
fi

PLAN="$(printf '%s' "$SNAPSHOT" | jq -c \
  --arg pin "$PIN" \
  --arg main "$MAIN_REF" \
  --argjson now "$NOW_EPOCH" \
  --argjson main_ttl "$MAIN_TTL_S" \
  --argjson non_main_ttl "$NON_MAIN_TTL_S" \
  --argjson allow_tc "$ALLOW_TOOLCHAINS" '
  def ts: if (type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]+)?Z$"))
          then (sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) else null end;
  def kind:
    if (type != "string") then null
    elif test("^apt-debs-") then "apt"
    elif test("^pion-toolchain-(linux-x64|macos-arm64)-[0-9a-f]{40}$") then "toolchain"
    elif test("^pion-deps-(linux-x64|macos-arm64)-[0-9a-f]{40}-[0-9a-f]{64}$") then "deps"
    elif test("^pion-(linux-x64|macos-arm64)-[0-9a-f]{40}-[0-9a-f]{64}$") then "legacy"
    else null end;
  (if type == "array" then map(.actions_caches // []) | add else (.actions_caches // []) end) as $rows
  | ($rows | map(select(
      (.id | type == "number") and .id > 0 and (.ref | type == "string") and (.size_in_bytes | type == "number") and .size_in_bytes >= 0
      and ((.created_at | ts) != null) and ((.last_accessed_at | ts) != null)
      and ((.created_at | ts) <= (.last_accessed_at | ts)) and ((.last_accessed_at | ts) <= ($now + 300))
      and ((.key | kind) == "deps") and .ref == $main
    ) | {id, key, c: (.created_at | ts), a: (.last_accessed_at | ts),
         plat: (.key | capture("^pion-deps-(?<p>linux-x64|macos-arm64)-(?<s>[0-9a-f]{40})-").p),
         sha:  (.key | capture("^pion-deps-(?<p>linux-x64|macos-arm64)-(?<s>[0-9a-f]{40})-").s)})) as $main_deps
  | (["linux-x64", "macos-arm64"] | map(
      . as $p | ($main_deps | map(select(.plat == $p)) | sort_by([.a, .c, .id]) | reverse) as $list
      | (($list[0:2] | map(.id)) + ($list | map(select(.sha == $pin)) | .[0:1] | map(.id)))
    ) | add | unique) as $keep_deps
  | ($rows | map(
      . as $r | ($r.key | kind) as $k | ($r.created_at | ts) as $c | ($r.last_accessed_at | ts) as $a
      | if $k == null then {action: "keep", reason: "unrecognized", row: $r}
        elif (($r.id | type != "number") or $r.id <= 0 or ($r.ref | type != "string") or ($r.size_in_bytes | type != "number") or $r.size_in_bytes < 0 or $c == null or $a == null or $c > $a or $a > ($now + 300))
          then {action: "keep", reason: "invalid", row: $r}
        elif $r.ref != $main then
          if $a < ($now - $non_main_ttl) then {action: "delete", reason: "non_main", row: $r}
          else {action: "keep", reason: "non_main_fresh", row: $r} end
        elif $k == "apt" then {action: "keep", reason: "apt", row: $r}
        elif $k == "toolchain" then
          if ($r.key | endswith("-" + $pin)) then {action: "keep", reason: "toolchain_current", row: $r}
          elif $a >= ($now - $main_ttl) then {action: "keep", reason: "toolchain_grace", row: $r}
          elif ($allow_tc | not) then {action: "defer", reason: "toolchain_busy", row: $r}
          else {action: "delete", reason: "old_toolchain", row: $r} end
        elif $k == "deps" then
          if ($keep_deps | index($r.id)) != null then {action: "keep", reason: "deps_recent", row: $r}
          elif $a < ($now - $main_ttl) then {action: "delete", reason: "old_deps", row: $r}
          else {action: "keep", reason: "deps_grace", row: $r} end
        else
          if $a < ($now - $main_ttl) then {action: "delete", reason: "legacy", row: $r}
          else {action: "keep", reason: "legacy_grace", row: $r} end
        end
    )) as $dec
  | {
      total_count: ($rows | length),
      keep_count: ($dec | map(select(.action != "delete")) | length),
      delete_count: ($dec | map(select(.action == "delete")) | length),
      deferred_count: ($dec | map(select(.action == "defer")) | length),
      unrecognized_count: ($dec | map(select(.reason == "unrecognized")) | length),
      total_bytes: ($rows | map(select(.size_in_bytes | type == "number") | .size_in_bytes) | add // 0),
      delete_bytes: ($dec | map(select(.action == "delete") | .row.size_in_bytes) | add // 0),
      delete_by_reason: ($dec | map(select(.action == "delete") | .reason) | group_by(.) | map({(.[0]): length}) | add // {}),
      keep_by_reason: ($dec | map(select(.action != "delete") | .reason) | group_by(.) | map({(.[0]): length}) | add // {}),
      candidates: ($dec | map(select(.action == "delete")) | sort_by([({non_main:0,legacy:1,old_toolchain:2,old_deps:3}[.reason]), -(.row.size_in_bytes), .row.id]))
    }
')"

read -r TOTAL_CNT KEEP_CNT DEL_CNT DEF_CNT UNREC_CNT TOTAL_B DEL_B < <(
  printf '%s' "$PLAN" | jq -r '[.total_count,.keep_count,.delete_count,.deferred_count,.unrecognized_count,.total_bytes,.delete_bytes] | @tsv'
)
KEEP_B=$((TOTAL_B - DEL_B))
SUMMARY_LINE="$(awk -v t="$TOTAL_B" -v k="$KEEP_B" -v d="$DEL_B" 'BEGIN {
  g=1073741824; m=1048576; pct=(t>0)?(d*100/t):0;
  printf "%.2f GiB (%.2f MiB) -> %.2f GiB (%.2f MiB) (reclaim %.2f GiB / %.2f MiB, -%.1f%%)", t/g, t/m, k/g, k/m, d/g, d/m, pct
}')"

echo "dry_run=${DRY} pin=${PIN} total=${TOTAL_CNT} keep=${KEEP_CNT} delete=${DEL_CNT} deferred=${DEF_CNT} unrecognized=${UNREC_CNT}"
echo "Size: ${SUMMARY_LINE}"
echo "Delete by reason: $(printf '%s' "$PLAN" | jq -c '.delete_by_reason')"
echo "Keep by reason: $(printf '%s' "$PLAN" | jq -c '.keep_by_reason')"

REMOVED=0
while IFS=$'\t' read -r ID REASON SIZE REF CREATED ACC KEY; do
  [ -n "$ID" ] || continue
  MB="$(awk -v s="$SIZE" 'BEGIN { printf "%.2f", s/1048576 }')"
  echo "Candidate ${ID} [${REASON}] ${MB} MB ${REF} a=${ACC} ${KEY}"
  [ "$DRY" = "false" ] || continue

  # Re-verify entry is unchanged before DELETE (GitHub filters key by prefix).
  ENC_REF="$(jq -rn --arg v "$REF" '$v|@uri')"
  ENC_KEY="$(jq -rn --arg v "$KEY" '$v|@uri')"
  CHECK_JSON="$(gh api "repos/${REPO}/actions/caches?ref=${ENC_REF}&key=${ENC_KEY}&per_page=100")"
  MATCH_OK="$(printf '%s' "$CHECK_JSON" | jq -r \
    --argjson id "$ID" --arg key "$KEY" --arg ref "$REF" \
    --argjson size "$SIZE" --arg created "$CREATED" --arg acc "$ACC" '
    (.actions_caches // []) | map(select(.id == $id and .key == $key and .ref == $ref and .size_in_bytes == $size and .created_at == $created and .last_accessed_at == $acc)) | length == 1
  ')"
  if [ "$MATCH_OK" != "true" ]; then
    echo "Cache ${ID} changed or vanished, skipping"
    continue
  fi

  if ERR_OUT="$(gh api -X DELETE "repos/${REPO}/actions/caches/${ID}" 2>&1)"; then
    REMOVED=$((REMOVED + 1))
    echo "Removed ${ID} [${REASON}]"
  elif printf '%s' "$ERR_OUT" | grep -qE 'HTTP 404|\b404 Not Found\b'; then
    echo "Already removed ${ID}"
  else
    echo "error: failed to delete cache ${ID}: ${ERR_OUT}" >&2
    exit 1
  fi
done < <(printf '%s' "$PLAN" | jq -r '.candidates[] | [.row.id, .reason, .row.size_in_bytes, .row.ref, .row.created_at, .row.last_accessed_at, .row.key] | @tsv')

if [ "$DRY" = "false" ]; then
  echo "Removed count: ${REMOVED}"
fi
