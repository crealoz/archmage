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
  echo "OK"
fi
echo "ALL HOOK CHECKS PASSED"
