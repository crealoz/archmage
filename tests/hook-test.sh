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

echo "== playbooks and rules.tsv"
# The hook parses these: an error here breaks nothing visible, the playbook just drops out of the checks.
python3 - "$ROOT/skills/archmage" <<'PY' || fail "playbooks and rules.tsv do not agree"
import os, re, sys
skill = sys.argv[1]
errors, rules = [], {}
for number, line in enumerate(open(os.path.join(skill, "rules.tsv"), encoding="utf-8"), 1):
    parts = line.rstrip("\n").split("\t")
    if len(parts) != 2 or not all(parts):
        errors.append("rules.tsv:%d: expected <rule id><tab><playbook>" % number)
        continue
    rules[parts[0]] = parts[1]
names = sorted(name for name in os.listdir(os.path.join(skill, "playbooks")) if name.endswith(".md"))
for playbook in sorted(set(rules.values()) - set(names)):
    errors.append("rules.tsv: %s does not exist" % playbook)
for name in names:
    text = open(os.path.join(skill, "playbooks", name), encoding="utf-8").read()
    kinds = re.search(r"^file_type: (.+)$", text, re.M)
    if not kinds or not {k.strip() for k in kinds.group(1).split(",")} <= {"php", "phtml", "html", "di", "xml", "composer"}:
        errors.append("%s: file_type must list php, phtml, html, di, xml or composer" % name)
    if "\n## When this fires\n" not in text:
        errors.append("%s: no '## When this fires' section" % name)
    listed = re.search(r"^rules: (.+)$", text, re.M)
    for rule in (listed.group(1).split(",") if listed else []):
        if rules.get(rule.strip()) != name:
            errors.append("%s: rule %s is not mapped to it in rules.tsv" % (name, rule.strip()))
    if name not in rules.values():
        errors.append("%s: no rule in rules.tsv points at it" % name)
print("\n".join(errors))
sys.exit(1 if errors else 0)
PY
echo "OK"

echo "== playbook mode (no EasyAudit)"
# Hide any EasyAudit of the machine, keep the python3 in use (CI picks one per job).
export PATH="$(dirname "$(command -v python3)"):/usr/bin:/bin"; unset ARCHMAGE_EASYAUDIT || true
command -v easyaudit easyaudit.phar >/dev/null 2>&1 && fail "an easyaudit is on the reduced PATH: playbook mode cannot be tested"
hook record <<< "{\"session_id\":\"a\",\"tool_input\":{\"file_path\":\"$TMP/proj/notes.txt\"}}"
[ -z "$(hook after-edit <<< '{"session_id":"a"}')" ] || fail "a non-Magento edit must not trigger the hook"
hook record <<< "{\"session_id\":\"a\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
[ "$(hook after-edit <<< '{"session_id":"a"}' | field decision)" = "block" ] || fail "a Magento edit must ask for a self-check"
[ -z "$(hook after-edit <<< '{"session_id":"a","stop_hook_active":true}')" ] || fail "the reminder must not repeat"
# A Knockout template is checked against the html playbooks only; other .html files are not Magento code.
KO="$TMP/proj/app/code/Acme/Shop/view/frontend/web/template/box.html"; mkdir -p "$(dirname "$KO")"; echo '<div/>' > "$KO"
mkdir -p "$TMP/proj/app/code/Acme/Shop/view/frontend/email"; echo '<p/>' > "$TMP/proj/app/code/Acme/Shop/view/frontend/email/mail.html"
hook record <<< "{\"session_id\":\"h\",\"tool_input\":{\"file_path\":\"$TMP/proj/app/code/Acme/Shop/view/frontend/email/mail.html\"}}"
[ -z "$(hook after-edit <<< '{"session_id":"h"}')" ] || fail "an email template must not trigger the hook"
hook record <<< "{\"session_id\":\"h\",\"tool_input\":{\"file_path\":\"$KO\"}}"
OUT="$(hook after-edit <<< '{"session_id":"h"}')"
echo "$OUT" | grep -q '\[inline-styles.md\]' || fail "a Knockout template must be checked for inline styles"
echo "$OUT" | grep -q '\[around-plugins.md\]' && fail "a Knockout template must not get the PHP playbooks"
echo "OK"

echo "== generated files"
MODULE="$TMP/proj/app/code/Acme/Shop"
bash_payload() { python3 -c 'import json,sys; print(json.dumps({"session_id": "g", "tool_name": "Bash", "tool_input": {"command": sys.argv[1]}, "tool_response": {"stdout": sys.argv[2]}}))' "$1" "$2"; }
bash_payload "ls" "Plugin/Old.php
1 files written to $MODULE" | hook record
[ -z "$(hook after-edit <<< '{"session_id":"g"}')" ] || fail "only the generator's output is read"
bash_payload "python3 x/generate.py s.json" "Plugin/Old.php
1 files written to $MODULE" | hook record
hook after-edit <<< '{"session_id":"g"}' | grep -q '\[around-plugins.md\]' || fail "generated files must be checked"
bash_payload "python3 x/generate.py s.json | tail -1" "1 files written to $MODULE" | hook record
hook after-edit <<< '{"session_id":"g"}' | grep -q '\[around-plugins.md\]' || fail "generated files must be checked when their list is cut"
bash_payload "python3 x/generate.py s.json --dry-run" "Plugin/Old.php
1 files would go to $MODULE" | hook record
[ -z "$(hook after-edit <<< '{"session_id":"g"}')" ] || fail "a dry run wrote nothing"
echo "OK"

echo "== new CSS classes"
THEME="$TMP/proj/app/design/frontend/Acme/shop"; VIEW="$TMP/proj/app/code/Acme/Shop/view/frontend"
mkdir -p "$THEME/web/css/source" "$VIEW/templates" "$VIEW/web/css/source"
echo '<theme><title>Shop</title></theme>' > "$THEME/theme.xml"
echo '.box { &-title { color: red; } }' > "$THEME/web/css/source/_theme.less"
css_turn() { # css_turn <file>...
  for file in "$@"; do hook record <<< "{\"session_id\":\"css\",\"tool_input\":{\"file_path\":\"$file\"}}"; done
  hook after-edit <<< '{"session_id":"css"}'
}
echo '<div class="box-title">x</div>' > "$VIEW/templates/a.phtml"
css_turn "$VIEW/templates/a.phtml" | grep -q 'new to the project' && fail "a class of the theme is not new"
echo '<div class="box-title engraving">x</div>' > "$VIEW/templates/a.phtml"
css_turn "$VIEW/templates/a.phtml" | grep -q 'class `engraving`' || fail "a class without CSS must be reported"
echo '.engraving { color: red; }' > "$VIEW/web/css/source/_module.less"
OUT="$(css_turn "$VIEW/web/css/source/_module.less")"
echo "$OUT" | grep -q 'class `engraving`: created here' || fail "a class created in a stylesheet must be reported"
echo "$OUT" | grep -q 'patterns below' && fail "a stylesheet alone needs no playbook checklist"
echo '.box { color: blue; }' > "$THEME/web/css/source/_extend.less"
echo '.box { color: green; }' > "$VIEW/web/css/source/_module.less"
[ -z "$(css_turn "$VIEW/web/css/source/_module.less")" ] || fail "a stylesheet without a new class must not send the agent back"
mkdir -p "$TMP/proj/var/archmage"
echo '{"accepted":[{"rule":"archmageNewCssClass","file":"app/code/Acme/Shop/view/frontend/templates/a.phtml"}]}' > "$TMP/proj/var/archmage/profile.json"
css_turn "$VIEW/templates/a.phtml" | grep -q 'new to the project' && fail "an accepted class must not be reported"
rm -rf "$TMP/proj/var"
# css.py that breaks is said to the user; css.py that has nothing to read (no theme) is not.
mkdir -p "$TMP/broken/skills" && cp -r "$ROOT/skills/archmage" "$ROOT/skills/archmage-front" "$TMP/broken/skills/"
echo 'raise ValueError' > "$TMP/broken/skills/archmage-front/css.py"
OUT="$(CLAUDE_PLUGIN_ROOT="$TMP/broken" css_turn "$VIEW/web/css/source/_module.less")"
echo "$OUT" | field systemMessage | grep -q 'CSS check failed' || fail "a CSS check that failed must be said"
[ -z "$(echo "$OUT" | field decision)" ] || fail "a CSS check that failed must not send the agent back"
OUT="$(CLAUDE_PLUGIN_ROOT="$TMP/broken" css_turn "$VIEW/templates/a.phtml")"
[ "$(echo "$OUT" | field decision)" = block ] && echo "$OUT" | field systemMessage | grep -q 'CSS check failed' || fail "a CSS check that failed must not hide the rest"
rm -rf "$TMP/proj/app/design"
[ -z "$(css_turn "$VIEW/web/css/source/_module.less")" ] || fail "a project without a theme has nothing to say"
rm -rf "$VIEW"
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

echo "== rounds, with a stand-in for EasyAudit"
# It reports each line "// FIND <rule> <level>" of a PHP file.
cat > "$TMP/fake.py" <<'PY'
import glob, json, re, sys
found = []
for path in glob.glob(sys.argv[2] + "/**/*.php", recursive=True):
    for number, line in enumerate(open(path, encoding="utf-8"), 1):
        match = re.search(r"// FIND (\S+) (\w+)", line)
        if match:
            found.append({"ruleId": match[1], "level": match[2], "message": {"text": match[1]}, "locations": [{"physicalLocation": {
                "artifactLocation": {"uri": path}, "region": {"startLine": number}}}]})
json.dump({"runs": [{"results": found}]}, open([arg for arg in sys.argv if arg.startswith("--output=")][0][9:], "w"))
PY
ONE="$TMP/proj/app/code/Acme/Shop/One.php"; TWO="$TMP/proj/app/code/Acme/Shop/Two.php"
begin() { # begin <session> <finding of One> <finding of Two>
  echo "<?php // FIND $2" > "$ONE"; echo "<?php // FIND $3" > "$TWO"
  for file in "$ONE" "$TWO"; do hook record <<< "{\"session_id\":\"$1\",\"tool_input\":{\"file_path\":\"$file\"}}"; done
}
stop() { ARCHMAGE_EASYAUDIT="python3 $TMP/fake.py" hook after-edit <<< "{\"session_id\":\"$1\",\"stop_hook_active\":${2:-true}}"; }
blocked() { [ "$(echo "$OUT" | field decision)" = "block" ]; }
begin r1 "slow warning" "odd warning"
OUT="$(stop r1 false)"; blocked || fail "new findings must send the agent back"
OUT="$(stop r1)"; [ -n "$OUT" ] && ! blocked || fail "findings left as they are must not send the agent back again"
echo "$OUT" | field systemMessage | grep -q '^Archmage: 2 finding(s) remain' || fail "the user must be told what was left"
begin r2 "slow warning" "odd warning"
OUT="$(stop r2 false)"; echo '<?php' > "$TWO"
OUT="$(stop r2)"; [ -n "$OUT" ] && ! blocked || fail "a warning left in an untouched file must not come back when another one is fixed"
begin r3 "slow warning" "odd warning"
OUT="$(stop r3 false)"; echo '// tried' >> "$TWO"
OUT="$(stop r3)"; blocked || fail "a fix that did not work must send the agent back"
echo "$OUT" | field reason | grep -q 'Two.php:1' || fail "the finding that was not fixed must be listed"
echo "$OUT" | field reason | grep -q 'One.php:1' && fail "a finding left on purpose must not be listed again"
echo "$OUT" | field reason | grep -q '^1 finding(s) you left' || fail "the agent must know that the other one is settled"
echo '// tried' >> "$TWO"; OUT="$(stop r3)"; blocked || fail "third round"
echo '// tried' >> "$TWO"; OUT="$(stop r3)"; blocked && fail "never more than three rounds"
begin r4 "broken error" "odd warning"
OUT="$(stop r4 false)"; echo '<?php' > "$TWO"
OUT="$(stop r4)"; blocked || fail "an error may depend on another file: it must come back when one changed"
OUT="$(stop r4)"; [ -n "$OUT" ] && ! blocked || fail "an error left with nothing changed must let the agent stop"
rm -f "$ONE" "$TWO"
echo "OK"

if [ -n "${EASYAUDIT_CMD:-}" ]; then
  echo "== EasyAudit mode"
  # A rule added to the CLI needs a playbook. Checked from the CLI source when EASYAUDIT_CMD points at a checkout:
  # the literal 'ruleId' of every class under src/Core/Scan (processors, the sponsors ones in Processor/Sponsor,
  # and checks outside Processor/ such as the version check), or the getIdentifier() of a processor that has
  # none. Rule ids built at run time (hard-written-sql-<type>) are not seen.
  EA_SRC="$(dirname "$(dirname "${EASYAUDIT_CMD##* }")")/src/Core/Scan"
  if [ -d "$EA_SRC" ]; then
    python3 - "$EA_SRC" "$ROOT/skills/archmage/rules.tsv" <<'PY' || fail "EasyAudit has rule ids without a playbook in rules.tsv"
import glob, re, sys
mapped = {line.split("\t")[0] for line in open(sys.argv[2], encoding="utf-8")}
missing = set()
for path in glob.glob(sys.argv[1] + "/**/*.php", recursive=True):
    text = open(path, encoding="utf-8").read()
    ids = re.findall(r"'ruleId'\s*=>\s*'([^']+)'", text) \
        or re.findall(r"function getIdentifier\(\): string\s*\{\s*return '([^']+)'", text)
    missing |= set(ids) - mapped
print(" ".join(sorted(missing)))
sys.exit(1 if missing else 0)
PY
  fi
  export PATH="$PATH:/usr/local/bin:$(dirname "$(command -v php 2>/dev/null || echo /usr/bin/php)")" ARCHMAGE_EASYAUDIT="$EASYAUDIT_CMD"
  # The hook hides a failed scan from the session; here it must show.
  (cd "$TMP/proj" && $EASYAUDIT_CMD scan "$TMP/proj" --format=sarif --output="$TMP/check.sarif" > "$TMP/scan.log" 2>&1) || true
  [ -s "$TMP/check.sarif" ] || { tail -20 "$TMP/scan.log"; fail "EasyAudit wrote no report: see its output above"; }
  # An edit elsewhere in a file that already has a finding: the old finding is not reported.
  printf '\n// a comment added at the end\n' >> "$OLD"
  hook record <<< "{\"session_id\":\"b\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
  OUT="$(hook after-edit <<< '{"session_id":"b"}')"
  if [ -z "$OUT" ]; then  # the hook swallows its errors: call it again without the guard to see why
    hook record <<< "{\"session_id\":\"b\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
    ls -la "$CLAUDE_PLUGIN_DATA"; cat "$CLAUDE_PLUGIN_DATA"/b.edits || true
    python3 -c "import sys; sys.path.insert(0, '$ROOT/hooks'); import archmage_hook as h; h.after_edit({'session_id': 'b'})" || true
    fail "the hook printed nothing after an edit"
  fi
  [ -z "$(echo "$OUT" | field decision)" ] || fail "an old finding on untouched lines must not send the agent back"
  echo "$OUT" | field systemMessage | grep -q '1 finding(s) elsewhere' || fail "an old finding on untouched lines must be told to the user"
  echo "$OUT" | field systemMessage | grep -q 'Old.php: \[aroundToAfterPlugin, warning\] line 6' || fail "findings elsewhere must be grouped by file"
  # The line of an old finding reformatted: the finding was in HEAD already, it is not the agent's.
  cp "$OLD" "$TMP/old.php"
  sed -i.bak 's/aroundGetName(\$subject, callable \$proceed)/aroundGetName( $subject, callable $proceed )/' "$OLD" && rm -f "$OLD.bak"
  hook record <<< "{\"session_id\":\"r\",\"tool_input\":{\"file_path\":\"$OLD\"}}"
  OUT="$(hook after-edit <<< '{"session_id":"r"}')"
  [ -z "$(echo "$OUT" | field decision)" ] || fail "a finding already in HEAD must not send the agent back when its line is touched"
  echo "$OUT" | field systemMessage | grep -q 'aroundToAfterPlugin' || fail "a finding already in HEAD must still be told to the user"
  cp "$TMP/old.php" "$OLD"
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
  # Only notes left: the agent is sent back once, with the way to accept them, then may stop.
  mkdir -p "$TMP/proj/app/code/Acme/Shop/Service"
  printf '<?php\nnamespace Acme\\Shop\\Service;\n\nclass Pricer\n{\n}\n' > "$TMP/proj/app/code/Acme/Shop/Service/Pricer.php"
  USER_OF="$TMP/proj/app/code/Acme/Shop/Service/Cart.php"
  cat > "$USER_OF" <<'PHP'
<?php
namespace Acme\Shop\Service;

use Acme\Shop\Service\Pricer;

class Cart
{
    public function __construct(private Pricer $pricer)
    {
    }
}
PHP
  hook record <<< "{\"session_id\":\"n\",\"tool_input\":{\"file_path\":\"$USER_OF\"}}"
  OUT="$(hook after-edit <<< '{"session_id":"n"}')"
  [ "$(echo "$OUT" | field decision)" = "block" ] || fail "a new note must be shown to the agent once"
  echo "$OUT" | field reason | grep -q '\[specificClassInjection, note\]' || fail "the injected class without interface must be a note"
  echo "$OUT" | field reason | grep -q 'accepted. in var/archmage/profile.json' || fail "the agent must be told how to keep a finding"
  OUT="$(hook after-edit <<< '{"session_id":"n","stop_hook_active":true}')"
  [ -z "$(echo "$OUT" | field decision)" ] || fail "notes alone must not send the agent back twice"
  echo "$OUT" | field systemMessage | grep -q 'profile.json' || fail "the user must be told about the notes that stay"
  echo "OK"
fi
echo "ALL HOOK CHECKS PASSED"
