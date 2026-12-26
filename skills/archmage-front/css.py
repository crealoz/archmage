#!/usr/bin/env python3
"""What CSS a Magento project already has, and which classes a change adds. Python 3, standard library only.

    css.py inventory --root <magento root> [--theme Vendor/name] [--module Vendor_Module]
    css.py check --root <magento root> [--theme Vendor/name] <file>...

`inventory` shows the themes, their variables, and how the existing templates write a button, a table, a field.
`check` lists the classes of the given templates that the project did not have, and the classes that the given
CSS files create. The project is what git HEAD holds for the given files, and the disk for the others.
Reads source files only: no compiled CSS is needed. Exit code: 0 nothing new, 1 something new, 2 cannot run.
"""
import argparse
import collections
import json
import os
import re
import subprocess
import sys

STYLES = (".css", ".less", ".scss")
TEMPLATES = (".phtml", ".html", ".xml")
SKIP = {"node_modules", ".git", "Test", "tests", "adminhtml", "i18n", "generated"}
PHP = re.compile(r"<\?(?:php|=).*?(?:\?>|\Z)", re.S)
CLASS_ATTR = re.compile(r"""(?<![\w:.-])class\s*=\s*(?:"([^"]*)"|'([^']*)')""", re.S)
BOUND_ATTR = re.compile(r"""(?:x-bind:class|(?<=\s):class|\bdata-bind)\s*=\s*(?:"([^"]*)"|'([^']*)')""", re.S)
XML_CLASS = re.compile(r"""<argument[^>]*name="(?:css_?class|class_name|additional_classes)"[^>]*>([^<]+)<""", re.I)
JS_CLASS = re.compile(r"""(?:classList\.\w+|(?:add|remove|toggle|has)Class)\(([^)]*)\)|(['"`])([^'"`\n]*\.[A-Za-z][\w-]*[^'"`\n]*)\2""")
WORD = re.compile(r"^-?[A-Za-z_@!*\[][^\s\"'<>{}$;]*$")
SELECTOR_CLASS = re.compile(r"\.((?:\\.|[A-Za-z_-]|[^\x00-\x7f])(?:\\.|[\w-]|[^\x00-\x7f]|@\{[\w-]+\})*|@\{[\w-]+\}[\w-]*)")
# Tailwind builds any utility on demand: one the project has not used yet is not new CSS. Its value is another matter.
UTILITY = re.compile(
    r"^-?(?:container|block|inline|flex|grid|table|contents|hidden|visible|invisible|collapse|static|fixed|absolute|relative|"
    r"sticky|isolate|truncate|underline|overline|uppercase|lowercase|capitalize|italic|antialiased|prose|group|peer|"
    r"sr-only|not-sr-only|not-italic|no-underline|line-through|normal-case|ordinal|tabular-nums|border|rounded|shadow|ring|"
    r"outline|blur|filter|transition|transform|grow|shrink|resize|appearance-none)$|"
    r"^-?(?:p|m|w|h|z|size|min|max|px|py|pt|pr|pb|pl|ps|pe|mx|my|mt|mr|mb|ml|ms|me|gap|space|inset|top|right|bottom|left|start|end|"
    r"flex|grid|inline|table|col|row|order|basis|grow|shrink|justify|items|content|self|place|float|clear|object|overflow|"
    r"overscroll|isolation|box|aspect|columns|break|text|font|leading|tracking|list|align|whitespace|hyphens|indent|decoration|"
    r"underline|line|bg|from|via|to|border|divide|rounded|outline|ring|shadow|opacity|mix|blur|brightness|contrast|"
    r"grayscale|invert|saturate|sepia|drop|backdrop|transition|duration|ease|delay|animate|scale|rotate|translate|skew|"
    r"origin|accent|appearance|cursor|caret|pointer|resize|scroll|snap|touch|select|will|fill|stroke|sr|prose|group|peer|"
    r"transform|perspective|wrap|field|mask|inset-shadow|inset-ring|forced)-[\w./%-]+$")
PALETTE = set("inherit current transparent black white slate gray zinc neutral stone red orange amber yellow lime green "
              "emerald teal cyan sky blue indigo violet purple fuchsia pink rose".split())
COLOR = re.compile(r"^(?:bg|text|border|ring|fill|stroke|from|via|to|divide|outline|accent|caret|decoration|shadow)-"
                   r"(?:[trblxyse]-)?([a-z][a-z-]*?)-(\d{2,3})(?:/\d+)?$")


class CssError(Exception):
    pass


def read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            return handle.read()
    except OSError:
        return ""


def walk(folder, endings):
    for here, folders, names in os.walk(folder):
        folders[:] = sorted(name for name in folders if name not in SKIP)
        # Tailwind's output holds whatever the last build found, the change included: read its sources instead.
        built = os.path.basename(here) == "css" and os.path.isdir(os.path.join(os.path.dirname(here), "tailwind"))
        for name in sorted(names):
            if name.endswith(endings) and not name.endswith(".min.css") and not (built and name.endswith(".css")):
                yield os.path.join(here, name)


# --- CSS and LESS ---------------------------------------------------------------------------------------------

def blank(match):
    return re.sub(r"[^\n]", " ", match.group(0))


def css_classes(source):
    """{class: first line} defined by a stylesheet. LESS nesting (`&-suffix`) is resolved, mixins are not classes."""
    source = re.sub(r"/\*.*?\*/", blank, source, flags=re.S)
    source = re.sub(r"(?m)(?:^|(?<=[\s;{}]))//[^\n]*", blank, source)
    source = re.sub(r"\"[^\"\n]*\"|'[^'\n]*'|url\([^)\n]*\)", blank, source)
    found, stack, start, line = {}, [[""]], 0, 1
    for match in re.finditer(r"@\{[\w-]+\}|\\.|[{};]|\n", source):
        char = match.group(0)
        if char == "\n":
            line += 1
        if char not in "{};":
            continue
        head = source[start:match.start()].strip()
        start = match.end()
        if char == "}":
            if len(stack) > 1:
                stack.pop()
            continue
        if char == ";":
            continue
        parents = stack[-1]
        utility = re.match(r"@utility\s+([\w-]+\*?)", head)
        if utility:
            found.setdefault(utility.group(1), line)
        if head.startswith("@") and not head.startswith("@{") or not head or re.match(r"^[.#][\w-]+\s*\(", head):
            stack.append(parents)
            continue
        full = []
        for part in re.split(r",(?![^(]*\))", re.sub(r"\s+when\s.*", "", head, flags=re.S)):
            part = part.strip()
            full += [part.replace("&", parent) for parent in parents] if "&" in part else [part]
            for name in SELECTOR_CLASS.findall(" ".join(full[-len(parents):])):
                name = re.sub(r"@\{[\w-]+\}", "*", re.sub(r"\\(.)", r"\1", name))
                if name.strip("*-") and not name.startswith("abs-"):  # Magento's :extend() models, never output
                    found.setdefault(name, line)
        stack.append(full[:50] or [""])
    return found


def variables(source, kind):
    pattern = r"^\s*(--[\w-]+)\s*:\s*([^;{}]+);" if kind == "tailwind" else r"^\s*(@[\w-]+)\s*:\s*([^;{}]+);"
    return re.findall(pattern, re.sub(r"/\*.*?\*/", "", source, flags=re.S), re.M)


# --- templates ------------------------------------------------------------------------------------------------

def words(text):
    return [word for word in re.sub(r"\0\S*|\S*\0", " ", text).split() if WORD.match(word)]


def template_classes(source, path=""):
    """[(class, line)] written in a template or a layout file. A name completed by PHP is left out."""
    found = []

    def add(names, position):
        line = source.count("\n", 0, position) + 1
        found.extend((name, line) for name in names)

    source = re.sub(r"<!--(?!\s*ko\b).*?-->", blank, source, flags=re.S)
    if path.endswith(".xml"):  # there, class="..." is a PHP class
        for match in re.finditer(r"""\bhtmlClass\s*=\s*["']([^"']*)["']""", source):
            add(words(match.group(1)), match.start())
        for match in XML_CLASS.finditer(source):
            add(words(match.group(1)), match.start())
        return found
    hidden = PHP.sub(lambda m: re.sub(r"[^\n]", "\0", m.group(0)), source)
    for match in CLASS_ATTR.finditer(hidden):
        group = 1 if match.group(1) is not None else 2
        add(words(match.group(group)), match.start())
        # <?= $open ? 'active' : '' ?>
        for code in PHP.findall(source[match.start(group):match.end(group)]):
            for text in re.findall(r"[?:]\s*'([^']*)'", code):
                add(words(text), match.start())
    for match in BOUND_ATTR.finditer(hidden):
        value = match.group(1) or match.group(2) or ""
        if match.group(0).startswith("data-bind"):
            value = " ".join(re.findall(r"\bcss\s*:\s*(\{[^}]*\}|'[^']*')", value))
        for text in re.findall(r"'([^']*)'", value):
            add(words(text), match.start())
        for text in re.findall(r"[{,]\s*([\w-]+)\s*:", re.sub(r"'[^']*'", "", value)):
            add([text], match.start())
    return found


def script_classes(source):
    """Classes a script looks for: they are hooks, they need no CSS."""
    found = set()
    for names, _, selector in JS_CLASS.findall(source):
        found.update(word for text in re.findall(r"['\"`]([^'\"`]*)['\"`]", names) for word in text.split())
        found.update(re.findall(r"\.([A-Za-z][\w-]*)", selector))
    return found


# --- the project ----------------------------------------------------------------------------------------------

class Theme:
    def __init__(self, path):
        self.path = path
        self.name = "/".join(path.split(os.sep)[-2:])
        registered = re.search(r"['\"]frontend/([\w-]+/[\w.-]+)['\"]", read(os.path.join(path, "registration.php")))
        if registered:
            self.name = registered.group(1)
        parent = re.search(r"<parent>\s*([^<\s]+)\s*</parent>", read(os.path.join(path, "theme.xml")))
        self.parent = parent.group(1) if parent else None


def find_themes(root):
    themes = {}
    folders = []
    for base, depth in (("app/design/frontend", 2), ("vendor", 2), ("vendor", 3)):
        level = [os.path.join(root, base)]
        for _ in range(depth):
            level = [os.path.join(up, name) for up in level if os.path.isdir(up) for name in sorted(os.listdir(up))]
        folders += level
    for folder in folders:
        if os.path.isfile(os.path.join(folder, "theme.xml")):
            if "adminhtml/" in read(os.path.join(folder, "registration.php")):
                continue
            theme = Theme(folder)
            themes.setdefault(theme.name, theme)
    return themes


def chain(themes, name):
    """The theme, its parent, and so on."""
    found = []
    while name in themes and themes[name] not in found:
        found.append(themes[name])
        name = themes[name].parent
    return found


def kind_of(line):
    if any(os.path.isdir(os.path.join(theme.path, "web", "tailwind")) or theme.name.startswith("Hyva/") for theme in line):
        return "tailwind"
    return "breeze" if any("breeze" in theme.name.lower() for theme in line) else "luma"


def pick_themes(root, wanted):
    themes = find_themes(root)
    if not themes:
        raise CssError("no frontend theme found under %s" % root)
    if wanted:
        if wanted not in themes:
            raise CssError("theme %s not found; there is: %s" % (wanted, ", ".join(sorted(themes))))
        return [chain(themes, wanted)]
    parents = {theme.parent for theme in themes.values()}
    leaves = [name for name in themes if name not in parents]
    own = [name for name in leaves if themes[name].path.startswith(os.path.join(root, "app", "design"))]
    return [chain(themes, name) for name in (own or leaves)]


def module_views(root):
    """{module folder: Vendor_Module} for each installed module."""
    found = {}
    for base in ("app/code", "vendor"):
        top = os.path.join(root, base)
        for vendor in sorted(os.listdir(top)) if os.path.isdir(top) else []:
            up = os.path.join(top, vendor)
            for name in sorted(os.listdir(up)) if os.path.isdir(up) else []:
                for folder in (os.path.join(up, name), os.path.join(up, name, "src")):
                    module = re.search(r"<module\s[^>]*name=\"(\w+)\"", read(os.path.join(folder, "etc", "module.xml")))
                    if module:
                        found[folder] = module.group(1)
    return found


def made_for_hyva(folder, module):
    view = os.path.join(folder, "view", "frontend")
    layout = os.path.join(view, "layout")
    return (module.startswith("Hyva_") or "hyva" in os.path.basename(folder).lower() or os.path.isdir(os.path.join(view, "tailwind"))
            or os.path.isdir(layout) and any(name.startswith("hyva_") for name in os.listdir(layout)))


def sources(root, line, modules):
    """Folders a page of this theme takes its files from."""
    folders, tailwind = [theme.path for theme in line], kind_of(line) == "tailwind"
    for folder, module in modules.items():
        if not tailwind or made_for_hyva(folder, module):  # Hyva does not load the CSS written for Luma
            folders += [os.path.join(folder, "view", area) for area in ("frontend", "base")]
    if not tailwind:
        folders.append(os.path.join(root, "lib", "web", "css"))
    return [folder for folder in folders if os.path.isdir(folder)]


def in_head(path):
    """The file as committed, "" when git does not have it."""
    done = subprocess.run(["git", "-C", os.path.dirname(path), "show", "HEAD:./" + os.path.basename(path)],
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    return done.stdout.decode("utf-8", "replace") if done.returncode == 0 else ""


class Known:
    """Classes of the project, without what the changed files bring."""

    def __init__(self, folders, changed=()):
        self.styled, self.used, self.wild, self.colors = {}, set(), [], set()
        self.created = Known(()) if changed else None  # what the changed stylesheets define
        for folder in folders:
            for path in walk(folder, STYLES + TEMPLATES + (".js",)):
                self.add(path, in_head(path) if path in changed else read(path))
                if path in changed and path.endswith(STYLES):
                    self.created.add(path, read(path))

    def add(self, path, source):
        if path.endswith(STYLES):
            for name, line in css_classes(source).items():
                if "*" in name:
                    self.wild.append(re.compile("^" + ".+".join(map(re.escape, name.split("*"))) + "$"))
                self.styled.setdefault(name, "%s:%d" % (path, line))
            self.colors.update(re.findall(r"--color-([\w-]+?)(?:-\d+)?\s*:", source))
        elif path.endswith(".js"):
            self.used.update(script_classes(source))
        else:
            self.used.update(name for name, _ in template_classes(source, path))

    def has(self, name):
        return name in self.styled or name in self.used or any(pattern.match(name) for pattern in self.wild)


def judge(name, known, kind):
    """None when the project has the class, else why it is new."""
    if known.has(name):
        return None
    if kind == "tailwind":
        base = re.split(r":(?![^\[]*\])", name)[-1].strip("!")
        if "[" in base or re.search(r"-\(", base):
            return "value outside the theme's scale"
        color = COLOR.match(base)
        if color and color.group(1) not in PALETTE and color.group(1) not in known.colors:
            return "colour not in the theme"
        if known.has(base) or UTILITY.match(base):
            return None
    return "no CSS and no other use in the project"


def is_hyva(path, source):
    """`path` is relative to the project."""
    return "hyva" in path.lower() or bool(re.search(r"\bx-(?:data|show|on|bind|text)\b|hyvaCsp|HyvaCsp", source))


def check(root, wanted, files):
    files = [os.path.abspath(path) for path in files]
    missing = [path for path in files if not os.path.isfile(path)]
    if missing:
        raise CssError("no such file: %s" % ", ".join(missing))
    lines, modules = pick_themes(root, wanted), module_views(root)
    changed = {path: read(path) for path in files}
    hooks = set().union(*[script_classes(source) for source in changed.values()]) if changed else set()
    knowns, result = [], []
    for line in lines:
        knowns.append((kind_of(line), Known(sources(root, line, modules), changed)))
    listed = set()  # classes already shown in the stylesheet that creates them
    for path, source in sorted(changed.items(), key=lambda pair: not pair[0].endswith(STYLES)):
        before = in_head(path)
        if path.endswith(STYLES):
            old = css_classes(before)
            for name, line in css_classes(source).items():
                if name not in old and not any(name in known.styled for _, known in knowns):
                    result.append((path, line, name, "created here"))
                    listed.add(name)
            continue
        if not path.endswith(TEMPLATES):
            continue
        fit = [pair for pair in knowns if (pair[0] == "tailwind") == is_hyva(os.path.relpath(path, root), source)] or knowns
        old, seen = {name for name, _ in template_classes(before, path)}, set()
        for name, line in template_classes(source, path):
            if name in seen or name in old or name in hooks:
                continue
            seen.add(name)
            reasons = [judge(name, known, kind) for kind, known in fit]
            if not all(reasons):
                continue
            if not any(known.created.has(name) for _, known in fit):
                result.append((path, line, name, reasons[0]))
            elif name not in listed:
                result.append((path, line, name, "created here"))
    return result


def inventory(root, wanted, module):
    modules = module_views(root)
    if module and module not in modules.values() and not module.startswith("Hyva_"):
        raise CssError("module %s has no view folder" % module)
    short = lambda path: os.path.relpath(path, root)
    for line in pick_themes(root, wanted):
        kind = kind_of(line)
        print("# Theme %s (%s)" % (line[0].name, kind))
        print("parents: %s" % (", ".join(theme.name for theme in line[1:]) or "none"))
        print("folder: %s" % short(line[0].path))
        known = Known(sources(root, line, modules))
        print("\n## Variables of the theme")
        shown = 0
        for theme in line:
            for path in walk(theme.path, STYLES):
                names = [pair for pair in variables(read(path), kind) if not pair[0].startswith("@_")]
                if names and shown < 8:
                    shown += 1
                    print("%s: %s%s" % (short(path), ", ".join("%s: %s" % (n, " ".join(v.split())[:30]) for n, v in names[:12]),
                                        " (+%d)" % (len(names) - 12) if len(names) > 12 else ""))
        # A theme's version of a template hides the module's.
        chosen = {}
        for folder, name in modules.items():
            if kind == "tailwind" and not made_for_hyva(folder, name):
                continue
            for area in ("frontend", "base"):
                base = os.path.join(folder, "view", area)
                for part in ("templates", os.path.join("web", "template")):
                    for path in walk(os.path.join(base, part), (".phtml", ".html")):
                        chosen.setdefault((name, os.path.relpath(path, base)), path)
        for theme in reversed(line):
            for path in walk(theme.path, (".phtml", ".html")):
                name, _, rest = os.path.relpath(path, theme.path).partition(os.sep)
                if "_" in name:
                    chosen[(name, rest)] = path
        chosen = {key: path for key, path in chosen.items()
                  if (not module or key[0] == module) and not re.search(r"\bemail\b", key[1])}
        tags = collections.defaultdict(collections.Counter)
        sizes = []
        for path in chosen.values():
            source = PHP.sub("\0", read(path))
            sizes.append((len(source), short(path)))
            for tag, rest in re.findall(r"<([a-z][a-z0-9]*)\b((?:\"[^\"]*\"|'[^']*'|[^>\"'])*)>", source):
                value = CLASS_ATTR.search(rest)
                names = words(value.group(1) or value.group(2) or "") if value else []
                if names:
                    tags[tag][" ".join(names)] += 1
        print("\n## How %s writes" % (module or "the project"))
        for tag in ("button", "a", "input", "select", "label", "table", "td", "h1", "h2", "h3", "div", "span", "ul", "p", "img", "dl"):
            top = tags[tag].most_common(6)
            if top:
                print("%s: %s" % (tag, " | ".join("%s (%d)" % pair for pair in top)))
        single = collections.Counter(name for counter in tags.values() for value, count in counter.items()
                                     for name in value.split() for _ in range(count))
        print("\n## Most used classes, and where their CSS is")
        for name, count in single.most_common(25):
            where = known.styled.get(name)
            print("%s (%d): %s" % (name, count, short(where) if where else
                                   "utility" if kind == "tailwind" and UTILITY.match(name.split(":")[-1]) else "no CSS found"))
        if module:
            print("\n## Templates in use")
            for _, path in sorted(sizes, key=lambda pair: pair[1]):
                print(path)
        print("")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=("inventory", "check"))
    parser.add_argument("files", nargs="*")
    parser.add_argument("--root", required=True)
    parser.add_argument("--theme")
    parser.add_argument("--module")
    parser.add_argument("--json", action="store_true", help="check only")
    args = parser.parse_intermixed_args()  # parse_args() of Python 3.9 refuses files written after the options
    root = os.path.abspath(args.root)
    try:
        if args.action == "inventory":
            inventory(root, args.theme, args.module)
            return 0
        found = check(root, args.theme, args.files)
    except CssError as error:
        print("css.py: %s" % error, file=sys.stderr)
        return 2
    if args.json:
        print(json.dumps([dict(zip(("file", "line", "class", "why"), row)) for row in found]))
    else:
        for path, line, name, why in found:
            print("%s:%d  %s  (%s)" % (os.path.relpath(path, root), line, name, why))
        print("%d new class(es)" % len(found))
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
