#!/usr/bin/env bash
# Checks skills/archmage-build/generate.py: output is valid, bad specs and existing files are refused.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $1" >&2; exit 1; }
generate() { python3 "$ROOT/skills/archmage-build/generate.py" "$@"; }

mkdir -p "$TMP/m/app"
# Labels with quotes and markup, an entity in two words, every field type.
cat > "$TMP/spec.json" <<'JSON'
{"vendor": "Acme", "module": "CarrierNote", "order_field": true,
 "entity": {"name": "carrier_note", "label": "L'avis \"X\" & <co>", "label_plural": "Notes", "fields": [
  {"name": "title", "type": "text", "label": "Title", "required": true, "unique": true},
  {"name": "body", "type": "textarea", "label": "Body"},
  {"name": "contact", "type": "email", "label": "Contact"},
  {"name": "weight", "type": "decimal", "label": "Weight"},
  {"name": "priority", "type": "int", "label": "Priority", "required": true},
  {"name": "is_active", "type": "bool", "label": "Active", "default": true}]}}
JSON
sed 's/"order_field": true/"order_field": false/; s/CarrierNote/Plain/; s/is_active/is_urgent/' "$TMP/spec.json" > "$TMP/plain.json"
sed 's/CarrierNote/NoActive/; s/is_active/is_urgent/' "$TMP/spec.json" > "$TMP/noactive.json"

echo "== dry run writes nothing"
generate "$TMP/spec.json" --root "$TMP/m" --tests --dry-run > /dev/null
[ -z "$(ls "$TMP/m/app")" ] || fail "a dry run must not write"

echo "== generated files are valid"
sed 's/"order_field": true/"order_field": false/; s/CarrierNote/Catalog/; s/"label_plural"/"menu_parent": "Magento_Catalog::inventory", "label_plural"/' "$TMP/spec.json" > "$TMP/catalog.json"
sed 's/"Magento_Catalog::inventory"/"Magento_Sales::sales_operation"/; s/"Catalog"/"Sales"/' "$TMP/catalog.json" > "$TMP/sales.json"
! generate "$TMP/spec.json" --root "$TMP/m" > /dev/null 2>&1 || fail "the tests come before the code"
for spec in spec plain noactive catalog sales; do
  generate "$TMP/$spec.json" --root "$TMP/m" --tests > /dev/null
  generate "$TMP/$spec.json" --root "$TMP/m" | tail -1 | grep -Eq "^[0-9]+ files written to $TMP/m/app/code/Acme/[A-Za-z]+$" || fail "the hook reads the last line"
done
CODE="$TMP/m/app/code/Acme"
! grep -rn '%%' "$CODE" || fail "a placeholder was left"
if command -v php > /dev/null; then
  while read -r file; do php -l "$file" > /dev/null || fail "invalid PHP: $file"; done < <(find "$CODE" -name '*.php' -o -name '*.phtml')
fi
python3 - "$CODE" <<'PY' || fail "invalid XML or JSON"
import json, pathlib, sys, xml.dom.minidom
for path in pathlib.Path(sys.argv[1]).rglob("*"):
    if path.suffix == ".xml": xml.dom.minidom.parse(str(path))
    if path.suffix == ".json": json.loads(path.read_text())
PY
[ ! -e "$CODE/Plain/etc/extension_attributes.xml" ] || fail "no order field was asked for"
! grep -rqi 'sales_order' "$CODE/Plain/etc/db_schema.xml" "$CODE/Plain/etc/di.xml" || fail "no order field was asked for"
! grep -E 'comment="[^"]*[^A-Za-z "]' "$CODE/CarrierNote/etc/db_schema.xml" || fail "Magento does not escape comments: no label there"
grep -q 'method="DELETE"' "$CODE/CarrierNote/etc/webapi.xml" && grep -q 'method="remove"' "$CODE/CarrierNote/etc/webapi.xml" || fail "removing is its own request"
[ -e "$CODE/Plain/etc/webapi_rest/di.xml" ] || fail "requests outside the contract must be refused"
grep -q 'getIsActive' "$CODE/CarrierNote/Model/OrderAssignment.php" || fail "an inactive entity must be refused"
! grep -q 'getIsActive' "$CODE/NoActive/Model/OrderAssignment.php" || fail "there is no is_active field"

python3 - "$CODE" <<'PY' || fail "the ACL of the entity must be under its menu's parents"
import sys, xml.etree.ElementTree as E
for module, ids, menu in (("CarrierNote", ["carrier_note", "carrier_note_save", "order_assign"], "Magento_Sales::sales_operation"),
                          ("Catalog", ["carrier_note"], "Magento_Catalog::catalog_inventory"),
                          ("Sales", ["carrier_note"], "Magento_Sales::sales_operation"),
                          ("Plain", ["carrier_note", "carrier_note_delete"], "Magento_Backend::content_elements")):
    tree = E.parse("%s/%s/etc/acl.xml" % (sys.argv[1], module))
    every = [r.get("id") for r in tree.iter("resource")]
    assert len(every) == len(set(every)), every
    parent = next(r for r in tree.iter("resource") if r.get("id") == menu)
    for name in ids:
        assert any(r.get("id") == "Acme_%s::%s" % (module, name) for r in parent.iter("resource")), (module, name)
PY

for module in Catalog Sales; do
  grep -q "\"Magento_$module\"" "$CODE/$module/etc/module.xml" || fail "the module of the menu must be loaded first"
  grep -q "\"magento/module-${module,,}\"" "$CODE/$module/composer.json" || fail "the module of the menu must be required"
done
! grep -q 'Magento_Sales' "$CODE/Plain/etc/module.xml" || fail "Plain does not use the orders"
grep -q 'abs((int)$carrierNote->getPriority())' "$CODE/CarrierNote/Model/CarrierNoteRepository.php" || fail "an empty int is not out of range"
grep -q "'title' => __('Title')" "$CODE/CarrierNote/Model/ResourceModel/CarrierNote.php" || fail "a duplicate must name its field"

[ -s "$CODE/CarrierNote/Test/Unit/Model/OrderAssignmentTest.php" ] && [ ! -e "$CODE/Plain/Test/Unit/Model/OrderAssignmentTest.php" ] || fail "the tests follow the spec"
grep -q '/carrier-notes' "$CODE/CarrierNote/API.md" || fail "the API page is missing"

echo "== a changed spec is merged"
MODEL="$CODE/CarrierNote/Model/CarrierNote.php"; REPO="$CODE/CarrierNote/Model/CarrierNoteRepository.php"
generate "$TMP/spec.json" --root "$TMP/m" | grep -q '^0 files written' || fail "the same spec changes nothing"
sed -i 's|^class CarrierNoteRepository|// kept by hand\n&|' "$REPO"
sed 's/{"name": "is_active"/{"name": "color", "type": "text", "label": "Color"},\n  &/' "$TMP/spec.json" > "$TMP/more.json"
! generate "$TMP/more.json" --root "$TMP/m" > /dev/null 2>&1 || fail "the tests come before the code, for a change too"
generate "$TMP/more.json" --root "$TMP/m" --tests > /dev/null
! grep -q 'getColor' "$MODEL" || fail "--tests must not touch the code"
generate "$TMP/more.json" --root "$TMP/m" > "$TMP/out"
! grep -q CONFLICT "$TMP/out" || fail "nothing conflicts here"
grep -q 'getColor' "$MODEL" && grep -q '"color"' "$CODE/CarrierNote/view/adminhtml/ui_component/acme_carrier_note_form.xml" || fail "the field was not added"
grep -q 'kept by hand' "$REPO" && grep -q 'getColor' "$REPO" || fail "a change made by hand was lost"
# Same lines changed on both sides.
sed -i "s/Color/Hue/" "$CODE/CarrierNote/view/adminhtml/ui_component/acme_carrier_note_form.xml"
sed 's/"label": "Color"/"label": "Tint"/' "$TMP/more.json" > "$TMP/tint.json"
generate "$TMP/tint.json" --root "$TMP/m" --tests > /dev/null; generate "$TMP/tint.json" --root "$TMP/m" > "$TMP/out"
grep -q '^! CONFLICT in view/adminhtml/ui_component/acme_carrier_note_form.xml' "$TMP/out" || fail "a conflict must be reported"
grep -q 'Hue' "$CODE/CarrierNote/view/adminhtml/ui_component/acme_carrier_note_form.xml" || fail "the line of the developer was lost"
for change in 's/"name": "body"/"name": "text"/' 's/"type": "decimal"/"type": "int"/' 's/"order_field": true/"order_field": false/' 's/"carrier_note"/"other_note"/'; do
  sed "$change" "$TMP/tint.json" > "$TMP/loss.json"
  ! generate "$TMP/loss.json" --root "$TMP/m" --tests > /dev/null 2>&1 || fail "data would be lost: $change"
done
# From no order field to one.
sed 's/"order_field": false/"order_field": true/' "$TMP/plain.json" > "$TMP/order.json"
generate "$TMP/order.json" --root "$TMP/m" --tests > /dev/null; generate "$TMP/order.json" --root "$TMP/m" > /dev/null
[ -e "$CODE/Plain/etc/extension_attributes.xml" ] && grep -q sales_order "$CODE/Plain/etc/db_schema.xml" || fail "the order field was not added"

echo "== files that were not generated are never overwritten"
mkdir -p "$TMP/n/app/code/Acme/CarrierNote/Test"; echo mine > "$TMP/n/app/code/Acme/CarrierNote/registration.php"
touch "$TMP/n/app/code/Acme/CarrierNote/Test/MineTest.php"
! generate "$TMP/spec.json" --root "$TMP/n" > /dev/null 2>&1 || fail "existing files must be refused"
[ "$(cat "$TMP/n/app/code/Acme/CarrierNote/registration.php")" = mine ] || fail "a file was overwritten"
[ ! -e "$TMP/n/app/code/Acme/CarrierNote/composer.json" ] || fail "a refused run must write nothing"

echo "== bad specs are refused"
mkdir -p "$TMP/b/app"
bad() { sed "$1" "$TMP/spec.json" > "$TMP/bad.json"; ! generate "$TMP/bad.json" --root "$TMP/b" --tests --dry-run > /dev/null 2>&1 || fail "accepted: $1"; }
bad 's/"Acme"/"..\/Acme"/'
bad 's/"carrier_note"/"Carrier"/'
bad 's/"type": "int"/"type": "money"/'
bad 's/"name": "body"/"name": "title"/'
bad 's/"name": "body"/"name": "data"/'
bad 's/"name": "body"/"name": "class"/'
bad 's/"name": "body"/"name": "a_1"/; s/"name": "contact"/"name": "a1"/'
for name in return list is_set collection order; do bad "s/\"carrier_note\"/\"$name\"/"; done
bad 's/"order_field"/"orderfield"/'
bad 's/"required": true, "unique": true/"required": false/'
# A template that imports a new class can make another entity name impossible: TAKEN must follow.
python3 - "$ROOT/skills" "$TMP/spec.json" <<'PY' || fail "add this entity name to TAKEN in generate.py, or import the class under another name"
import json, pathlib, re, sys
sys.path.insert(0, sys.argv[1] + "/archmage-build")
import generate as g
raw, names = json.load(open(sys.argv[2])), set()
def short(text): return re.findall(r"^use [\w\\]*?(?:\w+ as )?(\w+);", text, re.M)
for path in pathlib.Path(g.TEMPLATES).rglob("*.php.tpl"):
    for name in short(path.read_text()):
        words = re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower().split("_")
        names |= {"_".join(words[:i + 1]) for i in range(len(words))}
clash = set()
for name in filter(g.SNAKE.match, names):
    raw["entity"]["name"] = name
    try: spec = g.check_spec(raw)
    except g.SpecError: continue
    for path, text in [pair for part in ("tests", "code") for pair in g.build(spec, part).items() if pair[0].endswith(".php")]:
        used = [n.lower() for n in short(text) + re.findall(r"^(?:abstract |final )*(?:class|interface) (\w+)", text, re.M)]
        if len(set(used)) < len(used): clash.add("%s: %s" % (name, path))
print("\n".join(sorted(clash)), end="")
sys.exit(bool(clash) or len(names) < 50)
PY
echo "ALL GENERATOR CHECKS PASSED"
