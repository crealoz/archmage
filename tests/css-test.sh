#!/usr/bin/env bash
# Self-check for skills/archmage-front/css.py. Needs python3 and git.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $1"; exit 1; }
css() { python3 "$ROOT/skills/archmage-front/css.py" "$@"; }

echo "== reading stylesheets and templates"
python3 - "$ROOT/skills/archmage-front" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import css
less = r'''
// .comment { }
.lib-button() { .inside { color: red } }
.abs-model { color: red }
.a, .b { &-c { &.d { } } .e & { } @media (min-width: 1px) { .f { } } }
.icon { background: url("x.png"); content: '.nope{'; }
.md\:w-1\/2 { width: .5em }
.rating-@{n} { }
@utility tab { }
'''
assert set(css.css_classes(less)) == {"inside", "a", "b", "a-c", "b-c", "d", "e", "f", "icon", "md:w-1/2", "rating-*", "tab"}, css.css_classes(less)
assert css.css_classes("\n\n.x { }") == {"x": 3}
html = '''<!-- <i class="old"> --><p class="one <?= $x ? 'two' : '' ?> item-<?= $id ?>" :class="{'three': open, four: a}">
<b data-bind="css: {'five': on}, text: 'six'"></b>'''
assert {name for name, _ in css.template_classes(html)} == {"one", "two", "three", "four", "five"}, css.template_classes(html)
xml = '<block class="Acme\\Block"><container htmlClass="col main"/><argument name="css_class" xsi:type="string">nav</argument></block>'
assert {name for name, _ in css.template_classes(xml, "a.xml")} == {"col", "main", "nav"}
assert css.script_classes("a.querySelector('.js-x'); b.classList.add('on')") == {"js-x", "on"}
PY
echo "OK"

module() { # module <Name>
  mkdir -p "$TMP/app/code/Acme/$1/etc" "$TMP/app/code/Acme/$1/view/frontend/templates"
  echo "<config><module name=\"Acme_$1\"/></config>" > "$TMP/app/code/Acme/$1/etc/module.xml"
}
theme() { # theme <name> [parent]
  mkdir -p "$TMP/app/design/frontend/Acme/$1/web"
  echo "<theme><title>x</title>${2:+<parent>$2</parent>}</theme>" > "$TMP/app/design/frontend/Acme/$1/theme.xml"
}
git -C "$TMP" init -q
module Shop; module Luma; theme base; theme luma Acme/base; theme hyva
mkdir -p "$TMP/app/design/frontend/Acme/base/web/css/source" "$TMP/app/design/frontend/Acme/hyva/web/tailwind" "$TMP/app/design/frontend/Acme/hyva/web/css"
echo '.panel { }' > "$TMP/app/design/frontend/Acme/base/web/css/source/_a.less"
echo '@theme { --color-brand: red; } .btn { } .chip { }' > "$TMP/app/design/frontend/Acme/hyva/web/tailwind/a.css"
echo '.w-\[3px\] { }' > "$TMP/app/design/frontend/Acme/hyva/web/css/styles.css"
echo '<p class="only-luma"></p>' > "$TMP/app/code/Acme/Luma/view/frontend/templates/l.phtml"
VIEW="$TMP/app/code/Acme/Shop/view/frontend/templates"
expect() { # expect <message> <new classes> <file> [options]
  GOT="$(css check --root "$TMP" --json "${@:3}" | python3 -c 'import json,sys; print(" ".join(row["class"] for row in json.load(sys.stdin)))' || true)"
  [ "$GOT" = "$2" ] || fail "$1: got '$GOT'"
}

echo "== check"
echo '<p class="panel only-luma mystery"></p>' > "$VIEW/luma.phtml"
expect "the parent theme and the other modules are known" "mystery" "$VIEW/luma.phtml"
echo '<p x-data="a" class="btn mt-4 md:flex bg-brand bg-red-500 only-luma bg-acme-500 w-[3px]"></p>' > "$VIEW/hyva.phtml"
expect "Hyva: utilities pass, Luma classes, colours and values off the theme do not" "only-luma bg-acme-500 w-[3px]" "$VIEW/hyva.phtml"
git -C "$TMP" add -A; git -C "$TMP" -c user.email=t@t -c user.name=t commit -qm base
expect "what is in HEAD is not new" "" "$VIEW/luma.phtml"
sed -i.bak 's/mystery/mystery enigma/' "$VIEW/luma.phtml"; rm "$VIEW/luma.phtml.bak"
expect "only the added class is new" "enigma" "$VIEW/luma.phtml"
mkdir -p "$TMP/app/code/Acme/Shop/view/frontend/web/css/source"
LESS="$TMP/app/code/Acme/Shop/view/frontend/web/css/source/_module.less"
echo '.enigma { }' > "$LESS"
expect "a class created with its stylesheet is listed once" "enigma" "$VIEW/luma.phtml" "$LESS"
{ css check --root "$TMP" "$VIEW/luma.phtml" "$LESS" || true; } | grep -q '_module.less:1  enigma  (created here)' || fail "it is listed where it is created"
echo '.puzzle { }' > "$LESS"
expect "a class the new stylesheet does not create is still without CSS" "puzzle enigma" "$LESS" "$VIEW/luma.phtml"
echo '.chip { }' > "$LESS"
echo '<p class="panel chip"></p>' > "$VIEW/button.phtml"
{ css check --root "$TMP" "$VIEW/button.phtml" "$LESS" || true; } | grep -q 'button.phtml:1  chip  (created here)' || fail "a class only the other theme had is created for this one"
rm "$LESS" "$VIEW/button.phtml"
{ css check --root "$TMP" --theme Acme/none "$VIEW/luma.phtml" 2>&1 || true; } | grep -q 'there is: Acme/base' || fail "an unknown theme must be named"
echo "OK"

echo "== inventory"
OUT="$(css inventory --root "$TMP" --theme Acme/luma --module Acme_Luma)"
echo "$OUT" | grep -q '^parents: Acme/base' || fail "the parents must be shown"
echo "$OUT" | grep -q '^p: only-luma (1)' || fail "the classes of each tag must be shown"
echo "OK"
echo "ALL CSS CHECKS PASSED"
