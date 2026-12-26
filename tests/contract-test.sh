#!/usr/bin/env bash
# Self-check for skills/archmage-lead/contract.py. Needs python3; php when there is one.
# It proves that the files are well-formed: run the preview and the tests in a real Magento after a template change.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $1"; exit 1; }
contract() { python3 "$ROOT/skills/archmage-lead/contract.py" "$@" --root "$TMP"; }
mkdir -p "$TMP/app/code"
cat > "$TMP/ok.json" <<'JSON'
{"vendor": "Acme", "module": "Gift", "views": [{
  "name": "gift_card", "where": "Cart, under the items", "elsewhere": {"packing_slip": "The text, by Magento"},
  "data": {"text": "string:5?", "font": {"one_of": ["script", "block"]}, "is_open": "bool", "count": "int", "rate": "float", "preview_url": "url", "fee": "price?",
           "lines": {"rows": {"label": "string", "done": "bool?"}}},
  "states": ["empty", "ready"],
  "actions": {"preview": {"in": {"text": "string:5"}, "errors": {"too_long": "Five characters, \"no more\"."}}, "remove": {"in": {}, "errors": {}},
              "add_to_cart": {"by": "magento", "in": {"text": "string:5"}, "errors": {"sold_out": "It's sold out."}}},
  "examples": {
    "none": {"state": "empty", "text": null, "font": "script", "is_open": false, "count": 0, "rate": 0, "preview_url": "/a", "fee": null, "lines": []},
    "full": {"state": "ready", "text": "L'été", "font": "block", "is_open": true, "count": 2, "rate": 1.5, "preview_url": "/a", "fee": "€5.00",
             "lines": [{"label": "a", "done": null}, {"label": "b\\", "done": true}]},
    "free": {"state": "ready", "text": "a", "font": "block", "is_open": true, "count": 2, "rate": 1.5, "preview_url": "/a", "fee": null, "lines": [{"label": "a", "done": null}]}}}]}
JSON

echo "== writes a module and its preview"
contract "$TMP/ok.json" > "$TMP/out"
grep -q '/acme-gift-preview/sheet?view=gift_card' "$TMP/out" || fail "the address of the preview must be given"
grep -q 'packing_slip: The text, by Magento' "$TMP/out" || fail "the other places to check must be given"
grep -q "'rate' => 0.0" "$TMP/app/code/Acme/Gift/Test/Unit/Contract/GiftCardTestCase.php" || fail "a float must stay a float in PHP"
grep -rn '%%' "$TMP/app" && fail "a placeholder was left"
MODULE="$TMP/app/code/Acme/Gift"
for method in 'getText(): ?string' 'isOpen(): bool' 'getLines(): array' 'getPreviewUrl(): string' 'getPreviewActionUrl(): string' 'getFee(): ?string' "ERROR_SOLD_OUT = 'sold_out'"; do
  grep -qF "$method" "$MODULE/ViewModel/GiftCardInterface.php" || fail "the interface lacks $method"
done
grep -q 'AddToCart' -r "$TMP/app" && fail "an action that Magento answers has no controller of ours, hence no address and no test of it"
grep -q testNamesTheError "$MODULE/Test/Unit/Contract/GiftCardRemoveTestCase.php" && fail "PHPUnit refuses a test without data: none for an action that cannot fail"
grep -q testNamesTheError "$MODULE/Test/Unit/Contract/GiftCardPreviewTestCase.php" || fail "each error needs its test"
grep -q "'too_long' => 'Five characters, \"no more\".'" "$TMP/app/code/Acme/GiftPreview/Model/Examples.php" || fail "the preview must answer with the real message"
grep -q "'It\\\\'s sold out.'" "$MODULE/Test/Unit/Contract/GiftCardTestCase.php" || fail "the messages must be in the test of the translations"
if command -v php > /dev/null; then
  find "$TMP/app" -name '*.php' -print0 | xargs -0 -n1 -P4 php -l > "$TMP/lint" || { grep -v '^No syntax' "$TMP/lint"; fail "PHP does not parse"; }
fi
python3 - "$TMP/app" <<'PY'
import json, os, sys, xml.dom.minidom
for folder, _, names in os.walk(sys.argv[1]):
    for name in names:
        path = os.path.join(folder, name)
        if name.endswith(".xml"): xml.dom.minidom.parse(path)
        if name.endswith(".json"): json.load(open(path))
PY
echo "OK"

echo "== a second run keeps what was filled in"
echo '// mine' >> "$MODULE/Test/Unit/ViewModel/GiftCardTest.php"
echo '<!-- mine -->' >> "$MODULE/etc/module.xml"
echo '// lost' >> "$MODULE/ViewModel/GiftCardInterface.php"
contract "$TMP/ok.json" > /dev/null
grep -q mine "$MODULE/Test/Unit/ViewModel/GiftCardTest.php" && grep -q mine "$MODULE/etc/module.xml" || fail "a file filled in by hand was overwritten"
grep -q lost "$MODULE/ViewModel/GiftCardInterface.php" && fail "the interface must follow the contract"
echo "OK"

echo "== refuses a contract that would come back"
refuse() { # refuse <expected words> <python change to c, view v and examples e>
  python3 - "$TMP/ok.json" "$TMP/bad.json" "$2" <<'PY'
import json, sys
c = json.load(open(sys.argv[1])); v = c["views"][0]; e = v["examples"]
exec(sys.argv[3])
json.dump(c, open(sys.argv[2], "w"))
PY
  { contract "$TMP/bad.json" 2>&1 && echo ACCEPTED || true; } | grep -q "$1" || fail "must refuse: $1"
}
refuse "the state locked" 'v["states"].append("locked")'
refuse "text empty (null)" 'e["none"]["text"] = "a"'
refuse "text with 5 characters" 'e["full"]["text"] = "a"'
refuse "more than 5 characters" 'e["full"]["text"] = "abcdef"'
refuse "lines.done empty (null)" '[line.update(done=True) for row in e.values() for line in row["lines"]]'
refuse "lines.label with 9 characters" 'v["data"]["lines"]["rows"]["label"] = "string:9"'
refuse "lines.cost both paid and free (null) in the same state" 'v["data"]["lines"]["rows"]["cost"] = "price?"; [line.update(cost=None) for row in e.values() for line in row["lines"]]'
refuse "already use the name Return" 'v["name"] = "return"'
refuse "already use the name Url" 'v["name"] = "url"'
refuse "lines with no row" 'e["none"]["lines"] = [{"label": "a", "done": None}]'
refuse "lines with several rows" 'e["full"]["lines"].pop()'
refuse "must be one of script, block" 'e["full"]["font"] = "gothic"'
refuse "must be of type int" 'e["full"]["count"] = True'
refuse "unknown state" 'e["full"]["state"] = "gone"'
refuse "missing \['rate'\]" 'del e["full"]["rate"]'
refuse "missing \['elsewhere'\]" 'del v["elsewhere"]'
refuse "elsewhere.cart" 'v["elsewhere"] = {"cart": ""}'
refuse "missing \['actions'\]" 'del v["actions"]'
refuse "errors gives each error its message" 'v["actions"]["preview"]["errors"] = ["too_long"]'
refuse "errors.too_long" 'v["actions"]["preview"]["errors"]["too_long"] = ""'
refuse "by is magento" 'v["actions"]["preview"]["by"] = "me"'
refuse "fee both paid and free (null) in the same state" 'del e["free"]'
refuse "fee.*not an empty text" 'e["full"]["fee"] = ""'
refuse "price?. when it can be free" 'v["data"]["total_price"] = "string"; [row.update(total_price="a") for row in e.values()]'
refuse "data.total_price: the type is .price" 'v["data"]["total_price"] = "float"; [row.update(total_price=1.5) for row in e.values()]'
refuse "data.lines.cost: the type is .price" 'v["data"]["lines"]["rows"]["cost"] = "float"; [line.update(cost=1.5) for row in e.values() for line in row["lines"]]'
refuse "^ACCEPTED" 'v["actions"]["preview"]["in"]["price"] = "float"; v["data"]["total"] = "int"; [row.update(total=2) for row in e.values()]'  # an amount sent, a count shown
refuse "unknown type" 'v["data"]["count"] = "integer"'
refuse "same method getPreviewUrl, getPreviewurl" 'v["data"]["previewurl"] = "url"; [row.update(previewurl="/a") for row in e.values()]'
refuse "same method getPreviewActionUrl" 'v["data"]["preview_action_url"] = "url"; [row.update(preview_action_url="/a") for row in e.values()]'
echo "OK"

echo "== removes the preview, and nothing else"
mkdir -p "$TMP/app/code/Acme/OtherPreview"
contract --clean Acme_Other 2>&1 | grep -q 'not a preview' || true
[ -d "$TMP/app/code/Acme/OtherPreview" ] || fail "a module that is not ours was removed"
contract --clean Acme_Gift > /dev/null
[ ! -d "$TMP/app/code/Acme/GiftPreview" ] && [ -d "$MODULE" ] || fail "only the preview must go"
echo "OK"
echo "ALL CONTRACT CHECKS PASSED"
