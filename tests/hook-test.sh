#!/usr/bin/env bash
# Self-check for the Archmage hook. Needs python3 and git.
#   tests/hook-test.sh                       playbook mode only
#   EASYAUDIT_CMD="php /path/bin/easyaudit" tests/hook-test.sh    also the EasyAudit mode
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export CLAUDE_PLUGIN_ROOT="$ROOT" CLAUDE_PLUGIN_DATA="$TMP/data" CLAUDE_PROJECT_DIR="$TMP/proj"
hook() { sh "$ROOT/hooks/run.sh" "$@"; }
fail() { echo "FAIL: $1"; exit 1; }
field() { python3 -c "import json,sys; d=json.load(sys.stdin); print(d.get('$1',''))"; }

mkdir -p "$TMP/proj/app/code/Acme/Shop/Plugin" "$TMP/proj/app/code/Acme/Shop/etc"
OLD="$TMP/proj/app/code/Acme/Shop/Plugin/Old.php"
cat > "$OLD" <<'PHP'
<?php
namespace Acme\Shop\Plugin;

class Old
{
    public function aroundGetName($subject, callable $proceed)
    {
        $result = $proceed();
        return strtoupper($result);
    }
}
PHP
git -C "$TMP/proj" init -q && git -C "$TMP/proj" add -A && git -C "$TMP/proj" -c user.email=t@t -c user.name=t commit -qm base

echo "== playbook mode (no EasyAudit)"
export PATH="/usr/bin:/bin"; unset ARCHMAGE_EASYAUDIT || true
hook record <<< "{\"session_id\":\"a\",\"tool_input\":{\"file_path\":\"$TMP/proj/notes.txt\"}}"
[ -z "$(hook after-edit <<< '{"session_id":"a"}')" ] || fail "a non-Magento edit must not trigger the hook"
hook record <<< "{\"session_id\":\"a\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
[ "$(hook after-edit <<< '{"session_id":"a"}' | field decision)" = "block" ] || fail "a Magento edit must ask for a self-check"
[ -z "$(hook after-edit <<< '{"session_id":"a","stop_hook_active":true}')" ] || fail "the reminder must not repeat"
echo "OK"

echo "== project profile"
PROFILE="$TMP/proj/var/archmage/profile.json"; mkdir -p "$(dirname "$PROFILE")"
hook record <<< "{\"session_id\":\"p\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
hook after-edit <<< '{"session_id":"p"}' | grep -q '\[around-plugins.md\]' || fail "the checklist must name the around-plugins playbook"
# Every rule of a playbook disabled: the playbook leaves the checklist.
python3 - "$ROOT/skills/archmage/rules.tsv" > "$PROFILE" <<'PY'
import json, sys
rules = [line.split("\t")[0] for line in open(sys.argv[1]) if line.rstrip("\n").endswith("\taround-plugins.md")]
print(json.dumps({"disabled_rules": rules, "accepted": []}))
PY
hook record <<< "{\"session_id\":\"p\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
OUT="$(hook after-edit <<< '{"session_id":"p"}')"
echo "$OUT" | grep -q '\[around-plugins.md\]' && fail "a playbook whose rules are all disabled must leave the checklist"
echo "$OUT" | grep -q 'aroundToAfterPlugin' || fail "the disabled rules must be named"
# The profile sits in var/: warn while git does not ignore it, and when it is not valid.
hook session-start <<< '{}' | field systemMessage | grep -q 'not ignored by git' || fail "a profile git does not ignore must raise a warning"
echo 'var/' > "$TMP/proj/.gitignore"
hook session-start <<< '{}' | field systemMessage | grep -q 'not ignored by git' && fail "an ignored profile must not raise a warning"
echo '{"disabled_rules": "all"}' > "$PROFILE"
hook session-start <<< '{}' | field systemMessage | grep -q 'is not valid' || fail "a profile that is not valid must raise a warning"
rm -f "$PROFILE"
echo "OK"

echo "== scan summary"
SUM="$ROOT/skills/archmage/summarize.py"
echo '{"runs":[{"results":[{"ruleId":"a","level":"error","locations":[{"physicalLocation":{"artifactLocation":{"uri":"x.php"}}}]},{"ruleId":"a","level":"error"},{"ruleId":"b","level":"note"}]}]}' > "$TMP/r.sarif"
python3 "$SUM" "$TMP/r.sarif" | grep -Eq '^a \[error\] +2 +2$' || fail "the summary must count SARIF results by rule and level"
echo '{"0":{"ruleId":"a","files":[{"file":"/p/x.php","severity":"high","count":3},{"file":"/p/y.php","severity":"low"}]},"metadata":{}}' > "$TMP/r.json"
python3 "$SUM" "$TMP/r.json" | grep -q '^2 entries, 4 detections$' || fail "the summary must add the count of merged JSON entries"
echo "OK"

if [ -n "${EASYAUDIT_CMD:-}" ]; then
  echo "== EasyAudit mode"
  export PATH="$PATH:/usr/local/bin:$(dirname "$(command -v php 2>/dev/null || echo /usr/bin/php)")" ARCHMAGE_EASYAUDIT="$EASYAUDIT_CMD"
  # An edit elsewhere in a file that already has a finding: the old finding is not reported.
  printf '\n// a comment added at the end\n' >> "$OLD"
  hook record <<< "{\"session_id\":\"b\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
  OUT="$(hook after-edit <<< '{"session_id":"b"}')"
  [ -z "$(echo "$OUT" | field decision)" ] || fail "an old finding on untouched lines must not send the agent back"
  echo "$OUT" | field systemMessage | grep -q '1 finding(s) elsewhere' || fail "an old finding on untouched lines must be told to the user"
  # A new around plugin on new lines: reported, with its playbook.
  NEW="$TMP/proj/app/code/Acme/Shop/Plugin/Fresh.php"
  sed 's/class Old/class Fresh/' "$OLD" > "$NEW"
  hook record <<< "{\"session_id\":\"c\",\"tool_input\":{\"file_path\":\"$NEW\"}}"
  OUT="$(hook after-edit <<< '{"session_id":"c"}')"
  echo "$OUT" | grep -Eq '\[aroundToAfterPlugin, (error|warning|note)\]' || fail "the new finding must be reported with its level"
  echo "$OUT" | grep -q 'playbooks/around-plugins.md' || fail "the playbook must be named"
  # Fixed: the agent may stop.
  sed -i.bak 's/aroundGetName(\$subject, callable \$proceed)/afterGetName($subject, $result)/; s/        \$result = \$proceed();//' "$NEW" && rm -f "$NEW.bak"
  [ -z "$(hook after-edit <<< '{"session_id":"c","stop_hook_active":true}')" ] || fail "a fixed finding must let the agent stop"
  # A finding the project accepted in its profile does not send the agent back.
  KEPT="$TMP/proj/app/code/Acme/Shop/Plugin/Kept.php"
  sed 's/class Old/class Kept/' "$OLD" > "$KEPT"
  echo '{"accepted":[{"rule":"aroundToAfterPlugin","file":"app/code/Acme/Shop/Plugin/Kept.php","reason":"kept on purpose","by":"test"}]}' > "$PROFILE"
  hook record <<< "{\"session_id\":\"d\",\"tool_input\":{\"file_path\":\"$KEPT\"}}"
  [ -z "$(hook after-edit <<< '{"session_id":"d"}')" ] || fail "an accepted finding must not be reported"
  rm -f "$PROFILE"
  hook record <<< "{\"session_id\":\"d\",\"tool_input\":{\"file_path\":\"$KEPT\"}}"
  [ "$(hook after-edit <<< '{"session_id":"d"}' | field decision)" = "block" ] || fail "without the profile the same finding must be reported"
  echo "OK"
fi
echo "ALL HOOK CHECKS PASSED"
