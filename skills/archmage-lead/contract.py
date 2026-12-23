#!/usr/bin/env python3
"""Turn a contract between data and rendering into code both sides can start from. Python 3, standard library only.

    contract.py contract.json --root <magento root> [--dry-run]
    contract.py --clean <Vendor_Module> --root <magento root>       remove the preview module

In the module: the interface of each view model, the tests of the contract, and the contract itself.
Next to it, <Module>Preview: fake view models and actions that answer with the examples, to work on the
rendering before the data exists. It is thrown away at the end. The format is documented in SKILL.md.
Run again with a changed contract, it rewrites its own files and leaves the ones that were filled in.
"""
import argparse
import json
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "archmage-build"))
from generate import PASCAL, SNAKE, SpecError, camel, only_keys, pascal, php, read_json, render, text  # noqa: E402

SCALARS = {"string": str, "url": str, "int": int, "float": (int, float), "bool": bool}
TYPE = re.compile(r"^(string|url|int|float|bool)(?::(\d+))?(\?)?$")
# Written once, then filled in by hand.
FILLED = ("Test/Unit/ViewModel/", "Test/Unit/Action/")
MARK = "archmage-preview.json"


class Field:
    def __init__(self, where, name, kind):
        if not SNAKE.match(name) or name == "state":
            raise SpecError("%s: a field looks like preview_url, and is not `state`" % where)
        self.name, self.where, self.max, self.null, self.choices, self.rows = name, where, None, False, None, None
        if isinstance(kind, dict) and list(kind) == ["one_of"] and isinstance(kind["one_of"], list) and kind["one_of"]:
            self.kind, self.choices = "string", [text(where, value) for value in kind["one_of"]]
        elif isinstance(kind, dict) and list(kind) == ["rows"] and isinstance(kind["rows"], dict) and kind["rows"]:
            self.kind = "rows"
            self.rows = [Field("%s.%s" % (where, key), key, value) for key, value in kind["rows"].items()]
        else:
            match = TYPE.match(kind) if isinstance(kind, str) else None
            if not match or match.group(2) and match.group(1) != "string":
                raise SpecError("%s: unknown type %s" % (where, json.dumps(kind)))
            self.kind, self.null = match.group(1), bool(match.group(3))
            self.max = int(match.group(2)) if match.group(2) else None

    def check(self, where, value):
        if value is None and self.null:
            return
        if self.kind == "rows":
            if not isinstance(value, list):
                raise SpecError("%s must be a list" % where)
            for row in value:
                only_keys(where, row, [field.name for field in self.rows])
                for field in self.rows:
                    field.check("%s.%s" % (where, field.name), row[field.name])
            return
        if not isinstance(value, SCALARS[self.kind]) or isinstance(value, bool) != (self.kind == "bool"):
            raise SpecError("%s must be of type %s, not %s" % (where, self.kind, json.dumps(value)))
        if self.choices and value not in self.choices:
            raise SpecError("%s must be one of %s" % (where, ", ".join(self.choices)))
        if self.max and len(value) > self.max:
            raise SpecError("%s has more than %d characters" % (where, self.max))

    def tidy(self, row):
        """0 written for a float would not be the same value in PHP."""
        if self.kind == "float" and row[self.name] is not None:
            row[self.name] = float(row[self.name])
        for line in row[self.name] if self.kind == "rows" else []:
            for field in self.rows:
                field.tidy(line)

    def php_type(self):
        kind = {"rows": "array", "url": "string"}.get(self.kind, self.kind)
        return ("?" if self.null else "") + kind

    def doc_type(self):
        if self.kind != "rows":
            return self.php_type().replace("?", "") + ("|null" if self.null else "")
        return "array<int, array{%s}>" % ", ".join("%s: %s" % (row.name, row.doc_type()) for row in self.rows)

    def getter(self):
        if self.kind == "bool":
            return camel(self.name) if re.match(r"(is|has|can)_", self.name) else "is" + pascal(self.name)
        return "get" + pascal(self.name)

    def says(self):
        facts = [self.name.replace("_", " ").capitalize()]
        if self.max:
            facts.append("%d characters at most" % self.max)
        if self.choices:
            facts.append("one of: " + ", ".join(self.choices))
        return ", ".join(facts)


def php_value(value, indent=8):
    if isinstance(value, dict):
        pad = " " * (indent + 4)
        return "[\n" + "".join("%s'%s' => %s,\n" % (pad, php(str(key)), php_value(item, indent + 4))
                               for key, item in value.items()) + " " * indent + "]"
    if isinstance(value, list):
        pad = " " * (indent + 4)
        return "[\n" + "".join("%s%s,\n" % (pad, php_value(item, indent + 4)) for item in value) + " " * indent + "]" if value else "[]"
    if isinstance(value, str):
        return "'%s'" % php(value)
    return {None: "null", True: "true", False: "false"}[value] if value is None or isinstance(value, bool) else repr(value)


class View:
    def __init__(self, raw):
        only_keys("view", raw, ("name", "where", "data", "states", "examples"), ("actions",))
        self.name = raw["name"]
        if not isinstance(self.name, str) or not SNAKE.match(self.name):
            raise SpecError("view.name must look like order_engraving")
        text("view.where", raw["where"])
        where = self.name
        if not isinstance(raw["data"], dict) or not raw["data"]:
            raise SpecError("%s.data must be a non-empty object" % where)
        self.fields = [Field("%s.data.%s" % (where, name), name, kind) for name, kind in raw["data"].items()]
        self.states = self.names(where + ".states", raw["states"])
        if not self.states:
            raise SpecError("%s.states needs at least one state" % where)
        self.actions = {}
        if not isinstance(raw.get("actions", {}), dict) or not isinstance(raw["examples"], dict):
            raise SpecError("%s: actions and examples are objects" % where)
        for name, action in raw.get("actions", {}).items():
            at = "%s.actions.%s" % (where, name)
            only_keys(at, action, ("in", "errors"))
            if not SNAKE.match(name) or not isinstance(action["in"], dict):
                raise SpecError("%s: a name like save, and `in` is an object" % at)
            self.actions[name] = ([Field(at + ".in", key, kind) for key, kind in action["in"].items()],
                                  self.names(at + ".errors", action["errors"]))
        methods = ["getState"] + [field.getter() for field in self.fields] + ["get%sActionUrl" % pascal(name) for name in self.actions]
        twice = sorted({name for name in methods if methods.count(name) > 1})
        if twice:
            raise SpecError("%s: two names give the same method %s" % (where, ", ".join(twice)))
        self.examples = raw["examples"]
        self.check_examples()

    @staticmethod
    def names(where, value):
        if not isinstance(value, list) or any(not isinstance(name, str) or not SNAKE.match(name) for name in value):
            raise SpecError("%s is a list of names like too_long" % where)
        return value

    def check_examples(self):
        """The examples are what both sides build on: a case that is missing here comes back at the end."""
        for name, example in self.examples.items():
            at = "%s.examples.%s" % (self.name, name)
            if not SNAKE.match(name):
                raise SpecError("%s: a name like preview_missing" % at)
            only_keys(at, example, ["state"] + [field.name for field in self.fields])
            if example["state"] not in self.states:
                raise SpecError("%s: unknown state %s" % (at, json.dumps(example["state"])))
            for field in self.fields:
                field.check("%s.%s" % (at, field.name), example[field.name])
                field.tidy(example)
        values = list(self.examples.values())
        missing = ["the state %s" % state for state in self.states if state not in [row["state"] for row in values]]
        for field in self.fields:
            seen = [row[field.name] for row in values]
            if field.null and None not in seen:
                missing.append("%s empty (null)" % field.name)
            if field.max and field.max not in [len(value) for value in seen if value is not None]:
                missing.append("%s with %d characters, its longest" % (field.name, field.max))
            if field.kind == "rows" and [] not in seen:
                missing.append("%s with no row" % field.name)
            if field.kind == "rows" and not any(len(value) > 1 for value in seen):
                missing.append("%s with several rows" % field.name)
        if missing:
            raise SpecError("%s.examples must also show: %s" % (self.name, "; ".join(missing)))

    def variables(self, spec):
        errors = sorted({error for _, names in self.actions.values() for error in names})
        constants = ["    public const STATE_%s = '%s';" % (state.upper(), state) for state in self.states]
        constants += ["    public const ERROR_%s = '%s';" % (error.upper(), error) for error in errors]
        methods, fakes, getters = [], [], []
        everything = [("getState", "string", "string", "State, one of the STATE_ constants", "state")]
        everything += [(field.getter(), field.php_type(), field.doc_type(), field.says(), field.name) for field in self.fields]
        for getter, kind, doc, says, key in everything:
            methods.append("    /**\n     * %s\n     *\n     * @return %s\n     */\n    public function %s(): %s;" % (says, doc, getter, kind))
            fakes.append("    /**\n     * @inheritdoc\n     */\n    public function %s(): %s\n    {\n        return $this->example()['%s'];\n    }"
                         % (getter, kind, key))
            getters.append("            '%s' => $viewModel->%s()," % (key, getter))
        for name in self.actions:
            methods.append("    /**\n     * Where to POST `%s`\n     *\n     * @return string\n     */\n    public function get%sActionUrl(): string;" % (name, pascal(name)))
            fakes.append("    /**\n     * @inheritdoc\n     */\n    public function get%sActionUrl(): string\n    {\n        return $this->actionUrl('%s');\n    }"
                         % (pascal(name), name))
        return {
            "ns": "%s\\%s" % (spec["vendor"], spec["module"]), "module": "%s_%s" % (spec["vendor"], spec["module"]),
            "View": pascal(self.name), "view": self.name, "where": spec["where"][self.name],
            "constants": "\n".join(constants), "methods": "\n\n".join(methods), "fakes": "\n\n".join(fakes),
            "getters": "\n".join(getters), "examples": php_value(self.examples, 4),
            "types": php_value(dict([("state", "string")] + [(f.name, f.php_type()) for f in self.fields]), 4),
            "urls": "\n".join("        self::assertNotSame('', $viewModel->get%sActionUrl());" % pascal(name) for name in self.actions),
        }


def check_contract(raw):
    only_keys("contract", raw, ("vendor", "module", "views"))
    for key in ("vendor", "module"):
        if not isinstance(raw[key], str) or not PASCAL.match(raw[key]):
            raise SpecError("%s must look like Acme" % key)
    if not isinstance(raw["views"], list) or not raw["views"]:
        raise SpecError("views must be a non-empty list")
    views = [View(view) for view in raw["views"]]
    if len({view.name for view in views}) != len(views):
        raise SpecError("two views have the same name")
    return views


def template(name, values):
    with open(os.path.join(HERE, "templates", name + ".tpl"), encoding="utf-8") as handle:
        return render(handle.read(), values, {})


def build(raw):
    """Return the files of the module and those of its preview, {relative path: content}."""
    views = check_contract(raw)
    spec = dict(raw, where={view["name"]: view["where"] for view in raw["views"]})
    module = {"archmage-contract.json": json.dumps(raw, indent=2, ensure_ascii=False) + "\n"}
    route = "%s_%s_preview" % (raw["vendor"].lower(), raw["module"].lower())
    common = {"ns": "%s\\%s" % (raw["vendor"], raw["module"]), "module": "%s_%s" % (raw["vendor"], raw["module"]),
              "nsJson": "%s\\\\%s" % (raw["vendor"], raw["module"]), "vendor": raw["vendor"].lower(), "package": re.sub(r"(?<!^)(?=[A-Z])", "-", raw["module"]).lower(), "route": route,
              "front": route.replace("_", "-"),
              "preferences": "\n".join('    <preference for="%s\\%s\\ViewModel\\%sInterface" type="%s\\%sPreview\\ViewModel\\%s"/>'
                                       % (raw["vendor"], raw["module"], pascal(v.name), raw["vendor"], raw["module"], pascal(v.name)) for v in views),
              "views": php_value({v.name: "%s\\%s\\ViewModel\\%sInterface" % (raw["vendor"], raw["module"], pascal(v.name)) for v in views}, 4),
              "answers": php_value({v.name: {name: errors for name, (_, errors) in v.actions.items()} for v in views}, 4),
              "examples": php_value({v.name: v.examples for v in views}, 4)}
    preview = {MARK: json.dumps({"module": common["module"]}) + "\n"}
    for name in ("registration.php", "etc/module.xml", "etc/frontend/di.xml", "etc/frontend/routes.xml",
                 "Controller/Index/Index.php", "Controller/Act/Index.php", "Controller/Sheet/Index.php", "Model/Examples.php"):
        preview[name] = template("preview/" + name, common)
    preview["view/frontend/layout/%s_index_index.xml" % route] = template("preview/view/frontend/layout/index.xml", common)
    for name in ("registration.php", "etc/module.xml", "composer.json"):
        module[name] = template("module/" + name, common)
    for view in views:
        values = dict(view.variables(spec), front=common["front"], route=route)
        module["ViewModel/%sInterface.php" % values["View"]] = template("module/ViewModel/Interface.php", values)
        module["Test/Unit/Contract/%sTestCase.php" % values["View"]] = template("module/Test/Unit/Contract/ViewTestCase.php", values)
        module["Test/Unit/ViewModel/%sTest.php" % values["View"]] = template("module/Test/Unit/ViewModel/ViewTest.php", values)
        preview["ViewModel/%s.php" % values["View"]] = template("preview/ViewModel/View.php", values)
        for name, (fields, errors) in view.actions.items():
            more = dict(values, Action=pascal(name), action=name, errors=php_value(errors, 4),
                        inputs="\n".join(" * - %s: %s%s" % (f.name, f.doc_type(), " (%s)" % f.says() if f.max or f.choices else "") for f in fields) or " * - nothing")
            module["Test/Unit/Contract/%s%sTestCase.php" % (values["View"], more["Action"])] = template("module/Test/Unit/Contract/ActionTestCase.php", more)
            module["Test/Unit/Action/%s%sTest.php" % (values["View"], more["Action"])] = template("module/Test/Unit/Action/ActionTest.php", more)
    return module, preview


def write(folder, files, keep=()):
    for name, content in sorted(files.items()):
        path = os.path.join(folder, name)
        if os.path.isfile(path) and (name.startswith(FILLED) or name in keep):
            print("kept    %s" % path)
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(content)
        print("written %s" % path)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("contract", nargs="?")
    parser.add_argument("--root", required=True)
    parser.add_argument("--clean", metavar="Vendor_Module")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    code = os.path.join(os.path.abspath(args.root), "app", "code")
    try:
        if not os.path.isdir(code):
            raise SpecError("%s does not exist" % code)
        if args.clean:
            if not re.match(r"^[A-Za-z0-9]+_[A-Za-z0-9]+$", args.clean):
                raise SpecError("--clean takes a name like Acme_Shop")
            folder = os.path.join(code, *args.clean.split("_")) + "Preview"
            if not os.path.isfile(os.path.join(folder, MARK)):
                raise SpecError("%s is not a preview module written by this script" % folder)
            shutil.rmtree(folder)
            print("removed %s\nIf it was enabled: bin/magento module:disable %sPreview, before the next setup:upgrade" % (folder, args.clean))
            return 0
        if not args.contract:
            raise SpecError("which contract?")
        raw = read_json(args.contract)
        module, preview = build(raw)
        folder = os.path.join(code, raw["vendor"], raw["module"])
        if os.path.isdir(folder + "Preview") and not os.path.isfile(os.path.join(folder + "Preview", MARK)):
            raise SpecError("%sPreview exists and is not ours" % folder)
        if args.dry_run:
            print("\n".join(sorted(module) + ["Preview/" + name for name in sorted(preview)]))
            return 0
        # The module may exist: generated by archmage-build, or the project's own.
        write(folder, module, keep=("registration.php", "etc/module.xml", "composer.json"))
        write(folder + "Preview", preview)
    except SpecError as error:
        print("contract.py: %s" % error, file=sys.stderr)
        return 1
    route = "%s-%s-preview" % (raw["vendor"].lower(), raw["module"].lower())
    print("\nPreview, once %s_%sPreview is enabled:" % (raw["vendor"], raw["module"]))
    for view in raw["views"]:
        print("/%s?view=%s&example=<%s>" % (route, view["name"], "|".join(view["examples"])))
        print("/%s/sheet?view=%s&width=390,1280   all the examples at once" % (route, view["name"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
