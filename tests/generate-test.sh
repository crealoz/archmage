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
generate "$TMP/spec.json" --root "$TMP/m" --dry-run > /dev/null
[ -z "$(ls "$TMP/m/app")" ] || fail "a dry run must not write"

echo "== generated files are valid"
sed 's/"order_field": true/"order_field": false/; s/CarrierNote/Catalog/; s/"label_plural"/"menu_parent": "Magento_Catalog::inventory", "label_plural"/' "$TMP/spec.json" > "$TMP/catalog.json"
sed 's/"Magento_Catalog::inventory"/"Magento_Sales::sales_operation"/; s/"Catalog"/"Sales"/' "$TMP/catalog.json" > "$TMP/sales.json"
for spec in spec plain noactive catalog sales; do generate "$TMP/$spec.json" --root "$TMP/m" > /dev/null; done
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

echo "== existing files are never overwritten"
echo changed > "$CODE/CarrierNote/registration.php"; rm "$CODE/CarrierNote/composer.json"
! generate "$TMP/spec.json" --root "$TMP/m" > /dev/null 2>&1 || fail "existing files must be refused"
[ "$(cat "$CODE/CarrierNote/registration.php")" = changed ] || fail "a file was overwritten"
[ ! -e "$CODE/CarrierNote/composer.json" ] || fail "a refused run must write nothing"

echo "== bad specs are refused"
bad() { sed "$1" "$TMP/spec.json" > "$TMP/bad.json"; ! generate "$TMP/bad.json" --root "$TMP/m" --dry-run > /dev/null 2>&1 || fail "accepted: $1"; }
bad 's/"Acme"/"..\/Acme"/'
bad 's/"carrier_note"/"Carrier"/'
bad 's/"type": "int"/"type": "money"/'
bad 's/"name": "body"/"name": "title"/'
bad 's/"name": "body"/"name": "data"/'
bad 's/"order_field"/"orderfield"/'
bad 's/"required": true, "unique": true/"required": false/'
echo "ALL GENERATOR CHECKS PASSED"
