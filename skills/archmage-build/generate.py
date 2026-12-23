#!/usr/bin/env python3
"""Generate a Magento 2 module from a JSON spec. Python 3, standard library only.

    generate.py spec.json --root <magento root> [--dry-run]

The spec format is documented in SKILL.md. Nothing is written when the spec is wrong or when one of
the files already exists: the generated code belongs to the developer, it is never generated twice.
"""
import argparse
import hashlib
import json
import os
import re
import string
import sys
from xml.sax.saxutils import escape

TEMPLATES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "templates")
SNAKE = re.compile(r"^[a-z][a-z0-9]*(_[a-z0-9]+)*$")
PASCAL = re.compile(r"^[A-Z][A-Za-z0-9]*$")
# Fields the generated class or AbstractModel already uses.
RESERVED = {"id", "data", "resource", "collection", "created_at", "updated_at", "resource_collection",
            "resource_name", "id_field_name", "event_prefix", "stored_data", "orig_data", "cache_tags", "entity_id"}
# type: php type, db_schema column, form dataType, grid filter
TYPES = {
    "text": ("string", 'xsi:type="varchar" length="255"', "text", "text"),
    "email": ("string", 'xsi:type="varchar" length="255"', "text", "text"),
    "textarea": ("string", 'xsi:type="text"', "text", "text"),
    "bool": ("bool", 'xsi:type="boolean"', "boolean", "select"),
    "int": ("int", 'xsi:type="int" unsigned="false"', "number", "textRange"),
    "decimal": ("float", 'xsi:type="decimal" precision="20" scale="4" unsigned="false"', "number", "textRange"),
}
# Magento\Framework\DB\ExpressionConverter: how constraint names over 64 characters are shortened.
SHORT = dict(pair.split("=") for pair in (
    "address=addr admin=adm attribute=attr enterprise=ent catalog=cat category=ctgr customer=cstr notification=ntfc "
    "product=prd session=sess user=usr entity=entt datetime=dtime decimal=dec varchar=vchr index=idx compare=cmp "
    "bundle=bndl option=opt gallery=glr media=mda value=val link=lnk title=ttl super=spr label=lbl website=ws "
    "aggregat=aggr minimal=min inventory=inv status=sts agreement=agrt layout=lyt resource=res directory=dir "
    "downloadable=dl element=elm fieldset=fset checkout=chkt newsletter=nlttr shipping=shpp calculation=calc "
    "search=srch query=qr").split())


# ACL parents of the menus we know. Magento hides a menu entry when the role lacks the menu above it, and the
# role screen grants the parents of a ticked resource: the entity must sit under the same parents as its menu.
MENU_ACL = {
    "Magento_Sales::sales_operation": ("Magento_Sales::sales", "Magento_Sales::sales_operation"),
    "Magento_Backend::content_elements": ("Magento_Backend::content", "Magento_Backend::content_elements"),
    "Magento_Catalog::inventory": ("Magento_Catalog::catalog", "Magento_Catalog::catalog_inventory"),
    "Magento_Customer::customer": ("Magento_Customer::customer",),
    "Magento_Backend::marketing_user_content": ("Magento_Backend::marketing", "Magento_Backend::marketing_user_content"),
    "Magento_Backend::stores_attributes": ("Magento_Backend::stores", "Magento_Backend::stores_attributes"),
}


class SpecError(Exception):
    pass


class Template(string.Template):
    delimiter = "%%"  # "$" is everywhere in PHP
    pattern = r"%%(?:(?P<escaped>%%)|(?P<named>(?!))|\{(?P<braced>\w+)\}|(?P<invalid>(?!)))"


def pascal(name):
    return "".join(part[:1].upper() + part[1:] for part in name.split("_"))


def camel(name):
    return name[:1] + pascal(name)[1:]


def php(text):
    return text.replace("\\", "\\\\").replace("'", "\\'")


def xml(text):
    return escape(text, {'"': "&quot;"})


def constraint_name(prefix, *parts):
    name = "_".join(parts)
    if len(name) > 64:
        short = re.sub("|".join(sorted(SHORT, key=len, reverse=True)), lambda m: SHORT[m.group(0)], name)
        name = short if len(short) <= 64 else prefix + hashlib.md5(name.encode()).hexdigest()
    return name.upper()


def only_keys(where, value, required, optional=()):
    if not isinstance(value, dict):
        raise SpecError("%s must be an object" % where)
    missing = [k for k in required if k not in value]
    unknown = [k for k in value if k not in required and k not in optional]
    if missing or unknown:
        raise SpecError("%s: missing %s, unknown %s" % (where, missing or "nothing", unknown or "nothing"))


def text(where, value):
    if not isinstance(value, str) or not value.strip() or re.search(r"[\x00-\x1f]", value):
        raise SpecError("%s must be a non-empty text on one line" % where)
    return value.strip()


def load_spec(path):
    """Read and check the spec, fill in the defaults."""
    try:
        with open(path, encoding="utf-8") as handle:
            spec = json.load(handle)
    except (OSError, ValueError) as error:
        raise SpecError("cannot read %s: %s" % (path, error))
    only_keys("spec", spec, ("vendor", "module", "entity"), ("order_field",))
    for key in ("vendor", "module"):
        if not isinstance(spec[key], str) or not PASCAL.match(spec[key]):
            raise SpecError("%s must look like Acme" % key)
    entity = spec["entity"]
    only_keys("entity", entity, ("name", "label", "label_plural", "fields"), ("api_path", "menu_parent"))
    if not isinstance(entity["name"], str) or not SNAKE.match(entity["name"]):
        raise SpecError("entity.name must look like delivery_slot")
    text("entity.label", entity["label"])
    text("entity.label_plural", entity["label_plural"])
    entity.setdefault("api_path", entity["name"].replace("_", "-") + "s")
    if not re.match(r"^[a-z][a-z0-9-]*$", str(entity["api_path"])):
        raise SpecError("entity.api_path must look like delivery-slots")
    order = spec.setdefault("order_field", False)
    if not isinstance(order, bool):
        raise SpecError("order_field is true or false")
    entity.setdefault("menu_parent", "Magento_Sales::sales_operation" if order else "Magento_Backend::content_elements")
    if not re.match(r"^\w+::\w+$", str(entity["menu_parent"])):
        raise SpecError("entity.menu_parent must look like Magento_Sales::sales_operation")
    if not isinstance(entity["fields"], list) or not entity["fields"]:
        raise SpecError("entity.fields must be a non-empty list")
    seen = {entity["name"] + "_id"}
    for field in entity["fields"]:
        only_keys("field", field, ("name", "type", "label"), ("required", "unique", "default"))
        name = field["name"]
        if not isinstance(name, str) or not SNAKE.match(name) or name in RESERVED or name in seen:
            raise SpecError("field name %r is invalid, reserved or used twice" % (name,))
        seen.add(name)
        if field["type"] not in TYPES:
            raise SpecError("field %s: type must be one of %s" % (name, ", ".join(TYPES)))
        text("label of " + name, field["label"])
        for flag in ("required", "unique"):
            if not isinstance(field.setdefault(flag, False), bool):
                raise SpecError("field %s: %s is true or false" % (name, flag))
        if field["unique"] and field["type"] in ("textarea", "bool"):
            raise SpecError("field %s: a %s cannot be unique" % (name, field["type"]))
        if "default" in field and not (field["type"] == "bool" and isinstance(field["default"], bool)):
            raise SpecError("field %s: only a bool takes a default, true or false" % name)
    first = entity["fields"][0]
    if first["type"] != "text" or not first["required"]:
        raise SpecError("the first field is the title of the entity: it must be a required text")
    return spec


def accessors(fields, interface):
    """Constants and typed accessors, for the interface or for the model."""
    out = []
    for field in fields:
        name, kind = field["name"], TYPES[field["type"]][0]
        nullable = kind != "bool"
        hint, doc = ("?" + kind, kind + "|null") if nullable else (kind, kind)
        const, var, method = "self::" + name.upper(), camel(name), pascal(name)
        get = "    public function get%s(): %s" % (method, hint)
        put = "    public function set%s(%s $%s): self" % (method, hint, var)
        if interface:
            out.append("    /**\n     * Get %s\n     *\n     * @return %s\n     */\n%s;\n" % (name, doc, get))
            out.append("    /**\n     * Set %s\n     *\n     * @param %s $%s\n     * @return $this\n     */\n%s;\n" % (name, doc, var, put))
            continue
        read = ("        return (bool)$this->getData(%s);" % const if not nullable else
                "        $value = $this->getData(%s);\n        return $value === null ? null : (%s)$value;" % (const, kind))
        out.append("    /**\n     * @inheritDoc\n     */\n%s\n    {\n%s\n    }\n" % (get, read))
        out.append("    /**\n     * @inheritDoc\n     */\n%s\n    {\n        return $this->setData(%s, $%s);\n    }\n" % (put, const, var))
    return "\n".join(out).rstrip("\n")


def schema_columns(fields):
    out = []
    for field in fields:
        line = '        <column %s name="%s"' % (TYPES[field["type"]][1], field["name"])
        if field["type"] == "bool":
            line += ' nullable="false" default="%s"' % str(field.get("default", False)).lower()
        else:
            line += ' nullable="%s"' % ("false" if field["required"] else "true")
        # Not the label: Magento puts the comment in the SQL without escaping it.
        out.append(line + ' comment="%s"/>' % pascal(field["name"]))
    return "\n".join(out)


def schema_unique(fields):
    return "".join(
        '\n        <constraint xsi:type="unique" referenceId="%s">\n            <column name="%s"/>\n        </constraint>'
        % (field["name"].upper() + "_UNIQUE", field["name"]) for field in fields if field["unique"])


def unique_checks(fields):
    """Lines of the resource model: which unique fields to check before a save."""
    return "\n".join("            '%s' => __('%s')," % (f["name"], php(f["label"])) for f in fields if f["unique"])


def dependencies(menu_parent, order):
    """Modules to load before this one, and their composer packages."""
    modules = {"Magento_Backend", "Magento_Ui", "Magento_Webapi", menu_parent.split("::")[0]} | ({"Magento_Sales"} if order else set())
    # Magento_Config is used by the grid (Yesno). The package name of another vendor cannot be guessed from its module name.
    packages = ["magento/module-" + re.sub(r"(?<=[a-z0-9])(?=[A-Z])", "-", m.split("_")[1]).lower()
                for m in modules | {"Magento_Config"} if m.startswith("Magento_")]
    return ("\n".join('            <module name="%s"/>' % m for m in sorted(modules)),
            ",\n".join('        "%s": "*"' % p for p in sorted(packages)))


def validation(fields):
    out = []
    for field in fields:
        value, label = "$%%{entityVar}->get" + pascal(field["name"]) + "()", php(field["label"])
        if field["required"] and field["type"] != "bool":
            test = "trim((string)%s) === ''" % value if TYPES[field["type"]][0] == "string" else "%s === null" % value
            out.append("        if (%s) {\n            throw new InputException(__('\"%%1\" is required.', __('%s')));\n        }" % (test, label))
        if field["type"] in ("text", "email"):
            # Magento cuts what does not fit in the column, without a word.
            out.append("        if (mb_strlen((string)%s) > 255) {\n            throw new InputException(__('\"%%1\" is limited to %%2 characters.', __('%s'), 255));\n        }" % (value, label))
        if field["type"] in ("int", "decimal"):
            # Same silence: an int too large is stored as the largest one. The cast matters: null < -1 is true in PHP.
            test = "abs((float)%s) >= 1e16" % value if field["type"] == "decimal" else "abs((int)%s) > 2147483647" % value
            out.append("        if (%s) {\n            throw new InputException(__('\"%%1\" is out of range.', __('%s')));\n        }" % (test, label))
        if field["type"] == "email":
            guard = "" if field["required"] else "(string)%s !== '' && " % value
            out.append("        if (%s!filter_var((string)%s, FILTER_VALIDATE_EMAIL)) {\n            throw new InputException(__('\"%%1\" is not a valid email address.', __('%s')));\n        }" % (guard, value, label))
    return "\n".join(out)


def form_setters(fields):
    out = []
    for field in fields:
        raw, kind = "$data['%s'] ?? ''" % field["name"], TYPES[field["type"]][0]
        if kind == "string":
            value = "trim((string)(%s))" % raw
        elif kind == "bool":
            value = "(bool)(int)(%s)" % raw.replace("''", "0")
        else:
            value = "(%s) === '' ? null : (%s)$data['%s']" % (raw, kind, field["name"])
        out.append("            $%%%%{entityVar}->set%s(%s);" % (pascal(field["name"]), value))
    return "\n".join(out)


def form_fields(fields):
    out = []
    for order, field in enumerate(fields, 1):
        kind = field["type"]
        rules = (['<rule name="required-entry" xsi:type="boolean">true</rule>'] if field["required"] and kind != "bool" else []) + {
            "email": ['<rule name="validate-email" xsi:type="boolean">true</rule>'],
            "int": ['<rule name="validate-integer" xsi:type="boolean">true</rule>'],
            "decimal": ['<rule name="validate-number" xsi:type="boolean">true</rule>'],
        }.get(kind, [])
        element = {"bool": "checkbox", "textarea": "textarea"}.get(kind, "input")
        lines = ['        <field name="%s" sortOrder="%d" formElement="%s">' % (field["name"], order * 10, element)]
        if kind == "bool":
            lines += ['            <argument name="data" xsi:type="array">', '                <item name="config" xsi:type="array">',
                      '                    <item name="default" xsi:type="number">%d</item>' % field.get("default", False),
                      '                </item>', '            </argument>']
        lines += ['            <settings>']
        if rules:
            lines += ['                <validation>'] + ["                    " + rule for rule in rules] + ['                </validation>']
        lines += ['                <dataType>%s</dataType>' % TYPES[kind][2],
                  '                <label translate="true">%s</label>' % xml(field["label"]),
                  '                <dataScope>%s</dataScope>' % field["name"], '            </settings>']
        if kind == "bool":
            lines += ['            <formElements>', '                <checkbox>', '                    <settings>',
                      '                        <valueMap>', '                            <map name="false" xsi:type="number">0</map>',
                      '                            <map name="true" xsi:type="number">1</map>', '                        </valueMap>',
                      '                        <prefer>toggle</prefer>', '                    </settings>',
                      '                </checkbox>', '            </formElements>']
        out += lines + ['        </field>']
    return "\n".join(out)


def grid_columns(fields):
    out = []
    for field in fields:
        select = field["type"] == "bool"
        out += ['        <column name="%s"%s>' % (field["name"], ' component="Magento_Ui/js/grid/columns/select"' if select else ""), '            <settings>']
        if select:
            out += ['                <options class="Magento\\Config\\Model\\Config\\Source\\Yesno"/>']
        out += ['                <filter>%s</filter>' % TYPES[field["type"]][3]]
        if select:
            out += ['                <dataType>select</dataType>']
        out += ['                <label translate="true">%s</label>' % xml(field["label"]), '            </settings>', '        </column>']
    return "\n".join(out)


def acl(names, order):
    """The content of <resource id="Magento_Backend::admin">."""
    tree = {}

    def add(path, title, sort):
        node = tree
        for resource in path[:-1]:
            node = node.setdefault(resource, ("", {}))[1]
        node[path[-1]] = (' title="%s" translate="title" sortOrder="%d"' % (title, sort), {})

    def draw(node, depth):
        out = []
        for resource, (attributes, children) in node.items():
            line = "    " * depth + '<resource id="%s"%s' % (resource, attributes)
            out += [line + ">"] + draw(children, depth + 1) + ["    " * depth + "</resource>"] if children else [line + "/>"]
        return out

    entity = MENU_ACL.get(names["menuParent"], ()) + (names["module"] + "::" + names["entity"],)
    add(entity, names["labelsXml"], 100)
    add(entity + (entity[-1] + "_save",), "Save", 10)
    add(entity + (entity[-1] + "_delete",), "Delete", 20)
    if order:
        sales = MENU_ACL["Magento_Sales::sales_operation"] + ("Magento_Sales::sales_order",)
        add(sales + (names["module"] + "::order_assign",), "Assign: " + names["labelXml"], 100)
    return "\n".join(draw(tree, 4))


def whitelist(names, fields, order):
    table, key = names["table"], names["pk"]
    tables = {table: {"column": {name: True for name in [key] + [f["name"] for f in fields] + ["created_at", "updated_at"]},
                      "constraint": {"PRIMARY": True}}}
    for field in fields:
        if field["unique"]:
            tables[table]["constraint"][constraint_name("UNQ_", table, field["name"])] = True
    for sales in ("sales_order", "sales_order_grid") if order else ():
        tables[sales] = {"column": {key: True}, "constraint": {constraint_name("FK_", sales, key, table, key): True}}
    return json.dumps(tables, indent=4)


def variables(spec):
    entity, fields, order = spec["entity"], spec["entity"]["fields"], spec["order_field"]
    name, module = entity["name"], spec["vendor"] + "_" + spec["module"]
    key = name + "_id"
    prefix = spec["vendor"].lower() + "_"
    names = {
        "Vendor": spec["vendor"], "Module": spec["module"], "vendorLower": spec["vendor"].lower(),
        "moduleKebab": re.sub(r"(?<=[a-z0-9])(?=[A-Z])", "-", spec["module"]).lower(),
        "module": module, "ns": spec["vendor"] + "\\" + spec["module"], "nsJson": spec["vendor"] + "\\\\" + spec["module"],
        "Entity": pascal(name), "entity": name, "entityVar": camel(name), "entityUrl": name.replace("_", ""),
        "entityPath": name.replace("_", "-"), "route": module.lower(), "component": prefix + name,
        "table": prefix + name, "pk": key, "PK": key.upper(), "Pk": pascal(key), "pkVar": camel(key),
        "apiPath": entity["api_path"], "menuParent": entity["menu_parent"], "titleField": fields[0]["name"],
        "TitleField": pascal(fields[0]["name"]),
    }
    for var, value in (("label", entity["label"]), ("labels", entity["label_plural"])):
        names[var + "Xml"], names[var + "Php"] = xml(value), php(value)
    active = any(f["name"] == "is_active" and f["type"] == "bool" for f in fields)
    flags = {"order": order, "active": active, "always": not active, "unique": any(f["unique"] for f in fields)}
    sequence, packages = dependencies(entity["menu_parent"], order)
    blocks = {
        "fieldConstants": "\n".join("    public const %s = '%s';" % (f["name"].upper(), f["name"]) for f in fields),
        "interfaceAccessors": accessors(fields, True), "modelAccessors": accessors(fields, False),
        "schemaColumns": schema_columns(fields), "schemaUnique": schema_unique(fields),
        "validation": Template(validation(fields)).substitute(names), "formSetters": Template(form_setters(fields)).substitute(names),
        "formFields": form_fields(fields), "gridColumns": grid_columns(fields), "whitelist": whitelist(names, fields, order),
        "aclResources": acl(names, order), "sequence": sequence, "packages": packages, "uniqueChecks": unique_checks(fields),
        "columns": ", ".join("'%s'" % c for c in [key] + [f["name"] for f in fields] + ["created_at", "updated_at"]),
    }
    return dict(names, **blocks), flags


def render(template, values, flags):
    """%%{name} is a value; the lines between %%[flag and %%]flag stay only when the flag is on."""
    for flag, on in flags.items():
        template = re.sub(r"(?ms)^[ ]*%%\[" + flag + r"\n(.*?)^[ ]*%%\]" + flag + r"\n", (lambda m: m.group(1)) if on else "", template)
    return Template(template).substitute(values)


def build(spec):
    """Return {path relative to the module: content}."""
    values, flags = variables(spec)
    files = {}
    for brick in ["entity"] + (["order-field"] if flags["order"] else []):
        base = os.path.join(TEMPLATES, brick)
        for folder, _, names in os.walk(base):
            for name in sorted(names):
                source = os.path.join(folder, name)
                target = os.path.relpath(source, base).replace(os.sep, "/")[:-len(".tpl")]
                for key in ("Entity", "entityUrl", "component", "route"):
                    target = target.replace("__%s__" % key, values[key])
                with open(source, encoding="utf-8") as handle:
                    files[target] = render(handle.read(), values, flags)
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("spec")
    parser.add_argument("--root", default=".", help="Magento root (default: current folder)")
    parser.add_argument("--dry-run", action="store_true", help="list the files, write nothing")
    args = parser.parse_args()
    try:
        spec = load_spec(args.spec)
        files = build(spec)
    except SpecError as error:
        sys.exit("spec error: %s" % error)
    if not os.path.isdir(os.path.join(args.root, "app")):
        sys.exit("%s has no app/ folder: give the Magento root with --root" % os.path.abspath(args.root))
    module = os.path.join(args.root, "app", "code", spec["vendor"], spec["module"])
    existing = [path for path in sorted(files) if os.path.lexists(os.path.join(module, path))]
    if existing:
        sys.exit("nothing written, these files already exist in %s:\n  %s" % (module, "\n  ".join(existing)))
    for path in sorted(files):
        if not args.dry_run:
            target = os.path.join(module, path)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            with open(target, "x", encoding="utf-8") as handle:
                handle.write(files[path])
        print(path)
    print("%d files %s %s" % (len(files), "would go to" if args.dry_run else "written to", module))


if __name__ == "__main__":
    main()
