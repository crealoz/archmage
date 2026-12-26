#!/usr/bin/env python3
"""Archmage hooks for Claude Code.

  session-start  say once whether EasyAudit is reachable
  record         remember each Magento file the agent edits (PostToolUse)
  after-edit     at the end of the turn, check those files (Stop)

With EasyAudit: run it, keep only findings on the lines the agent changed, hand them back with
the playbook for each rule. Without it: ask the agent to self-check the files against the playbooks.
A hook must never break a session, so every failure ends in a silent exit 0.
"""
import hashlib
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

PLUGIN_ROOT = os.environ.get("CLAUDE_PLUGIN_ROOT") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKILL_DIR = os.path.join(PLUGIN_ROOT, "skills", "archmage")
MAGENTO_EXT = (".php", ".phtml", ".xml", ".html")
STYLE_EXT = (".css", ".less", ".scss")  # recorded for the CSS check only: no playbook and no EasyAudit rule reads them
FRONT_DIR = os.path.join(PLUGIN_ROOT, "skills", "archmage-front")
CSS_RULE = "archmageNewCssClass"
CSS_TIMEOUT = 15      # seconds
SKIP_DIRS = ("/vendor/", "/generated/", "/var/", "/pub/static/", "/node_modules/", "/.git/")
MAX_ROUNDS = 3        # EasyAudit re-checks per turn before letting the agent stop
MAX_LISTED = 15       # findings shown per round
MAX_ELSEWHERE = 5     # files listed for the findings off the lines the agent changed
PROFILE = os.path.join("var", "archmage", "profile.json")  # in the project; see "Project profile" in SKILL.md
WARNINGS = []         # for the user, added to whatever this run answers
LEVELS = ("error", "warning", "note")  # SARIF levels, most serious first; EasyAudit sets them
SCAN_TIMEOUT = 120    # seconds
HEAD_SCAN_TIMEOUT = 20  # seconds, for the HEAD version of the edited files; the Stop hook has 150 in all


def data_dir():
    base = os.environ.get("CLAUDE_PLUGIN_DATA") or os.path.join(tempfile.gettempdir(), "archmage")
    os.makedirs(base, exist_ok=True)
    return base


def session_file(session_id, suffix):
    safe = re.sub(r"[^A-Za-z0-9_.-]", "_", session_id or "nosession")
    return os.path.join(data_dir(), safe + suffix)


def project_dir(payload):
    return os.environ.get("CLAUDE_PROJECT_DIR") or payload.get("cwd") or os.getcwd()


def is_magento_file(path):
    """A PHP/phtml/XML/CSS file that sits inside a Magento module, theme or app/ tree."""
    if not path.endswith(MAGENTO_EXT + STYLE_EXT):
        return False
    norm = path.replace(os.sep, "/")
    if any(part in norm for part in SKIP_DIRS):
        return False
    if path.endswith(".html") and "/web/template/" not in norm:
        return False  # only Knockout templates; not email templates or CMS content kept as files
    if "/app/code/" in norm or "/app/design/" in norm or "/app/etc/" in norm:
        return True
    folder = os.path.dirname(path)
    for _ in range(8):  # walk up looking for a module root
        if os.path.isfile(os.path.join(folder, "registration.php")) or os.path.isfile(os.path.join(folder, "etc", "module.xml")):
            return True
        parent = os.path.dirname(folder)
        if parent == folder:
            break
        folder = parent
    return False


def find_easyaudit(project):
    """Return the EasyAudit command as an argument list, or None. Never downloads or installs anything."""
    custom = os.environ.get("ARCHMAGE_EASYAUDIT", "").strip()
    if custom:
        return shlex.split(custom)
    local = os.path.join(project, "vendor", "bin", "easyaudit")
    if os.path.isfile(local):
        return [local] if os.access(local, os.X_OK) else ["php", local]
    on_path = shutil.which("easyaudit")
    if on_path:
        return [on_path]
    phar = shutil.which("easyaudit.phar") or (os.path.join(project, "easyaudit.phar") if os.path.isfile(os.path.join(project, "easyaudit.phar")) else None)
    if phar and shutil.which("php"):
        return ["php", phar]
    return None


def has_fixer(cmd):
    try:
        out = subprocess.run(cmd + ["--help"], capture_output=True, text=True, timeout=20).stdout
    except Exception:
        return False
    return "fix-apply" in out


def load_rules():
    rules = {}
    try:
        with open(os.path.join(SKILL_DIR, "rules.tsv"), encoding="utf-8") as handle:
            for line in handle:
                parts = line.rstrip("\n").split("\t")
                if len(parts) == 2:
                    rules[parts[0]] = parts[1]
    except OSError:
        pass
    return rules


def load_profile(project):
    """The project's profile: (disabled rule ids, accepted findings, broken).
    No file is an empty profile; a file that cannot be understood is an empty profile with broken=True."""
    try:
        with open(os.path.join(project, PROFILE), encoding="utf-8") as handle:
            data = json.load(handle)
    except OSError:
        return set(), [], False
    except ValueError:
        return set(), [], True
    disabled = data.get("disabled_rules", []) if isinstance(data, dict) else None
    accepted = data.get("accepted", []) if isinstance(data, dict) else None
    if not isinstance(disabled, list) or not isinstance(accepted, list):
        return set(), [], True
    return ({rule for rule in disabled if isinstance(rule, str)},
            [entry for entry in accepted if isinstance(entry, dict) and entry.get("rule") and entry.get("file")],
            False)


def accepted_for(accepted, rule, rel_path):
    """The profile entry that accepts this rule on this file (path relative to the project), or None."""
    for entry in accepted:
        if entry["rule"] == rule and os.path.normpath(str(entry["file"])) == rel_path:
            return entry
    return None


def profile_warnings(project):
    """What the user must know about the profile at the start of a session."""
    if not os.path.isfile(os.path.join(project, PROFILE)):
        return []
    warnings = []
    if load_profile(project)[2]:
        warnings.append("Archmage: %s is not valid (expected JSON with `disabled_rules` and `accepted` lists). "
                        "It is ignored: no rule is disabled, no finding is accepted." % PROFILE)
    try:
        ignored = subprocess.run(["git", "-C", project, "check-ignore", "-q", PROFILE],
                                 capture_output=True, timeout=10).returncode
    except Exception:
        ignored = 0
    if ignored == 1:  # 0: ignored; 128: not a git repository
        warnings.append("Archmage: %s is not ignored by git. `var/` is normally untracked; ignore it, or the "
                        "profile will be committed with the project." % PROFILE)
    return warnings


def playbook_text(name):
    """A playbook without its header, or '' if it cannot be read."""
    try:
        with open(os.path.join(SKILL_DIR, "playbooks", name), encoding="utf-8") as handle:
            text = handle.read()
    except OSError:
        return ""
    return re.sub(r"\A---\n.*?\n---\n", "", text, flags=re.S).strip()


def file_kind(path):
    if path.endswith(".phtml"):
        return "phtml"
    if path.endswith(".html"):
        return "html"
    if path.endswith(".php"):
        return "php"
    return "di" if os.path.basename(path) == "di.xml" else "xml"


def checklist(kinds, disabled=()):
    """For a self-check: what each playbook of these file kinds looks for, taken from its 'When this fires'.
    A playbook is left out when the project's profile disables every rule mapped to it in rules.tsv."""
    items = []
    by_playbook = {}
    for rule, playbook in load_rules().items():
        by_playbook.setdefault(playbook, []).append(rule)
    folder = os.path.join(SKILL_DIR, "playbooks")
    try:
        names = sorted(os.listdir(folder))
    except OSError:
        return ""
    for name in names:
        if not name.endswith(".md"):
            continue
        if by_playbook.get(name) and all(rule in disabled for rule in by_playbook[name]):
            continue
        try:
            with open(os.path.join(folder, name), encoding="utf-8") as handle:
                text = handle.read()
        except OSError:
            continue
        kind = re.search(r"^file_type: *(.+)$", text, re.M)
        if not kind or not kinds & {value.strip() for value in kind.group(1).split(",")}:
            continue
        fires = re.search(r"^## When this fires\n(.*?)(?=^## |\Z)", text, re.M | re.S)
        if fires:
            items.append("[%s] %s" % (name, " ".join(fires.group(1).split())[:420]))
    return "\n".join(items)


def changed_lines(project, path):
    """Line ranges the working tree changed in `path` compared with HEAD.
    Returns None when every line counts as changed (new file, no git, or git failed)."""
    try:
        inside = subprocess.run(["git", "-C", project, "rev-parse", "--is-inside-work-tree"],
                                capture_output=True, text=True, timeout=10)
        if inside.returncode != 0:
            return None
        tracked = subprocess.run(["git", "-C", project, "ls-files", "--error-unmatch", "--", path],
                                 capture_output=True, text=True, timeout=10)
        if tracked.returncode != 0:
            return None
        diff = subprocess.run(["git", "-C", project, "diff", "-U0", "HEAD", "--", path],
                              capture_output=True, text=True, timeout=20)
        if diff.returncode != 0:
            return None
    except Exception:
        return None
    ranges = []
    for match in re.finditer(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@", diff.stdout, re.M):
        start, count = int(match.group(1)), int(match.group(2) or "1")
        # A pure deletion (count 0) still touches the line it was removed from.
        ranges.append((start, start + max(count, 1) - 1))
    return ranges


def touches(ranges, start, end):
    if ranges is None:
        return True
    return any(start <= hi and end >= lo for lo, hi in ranges)


def run_scan(cmd, project, timeout=SCAN_TIMEOUT):
    """Run EasyAudit on the project; return SARIF results with absolute file paths, or None on failure."""
    out_dir = tempfile.mkdtemp(prefix="archmage-")
    sarif = os.path.join(out_dir, "scan.sarif")
    # Under GitHub Actions EasyAudit writes paths relative to GITHUB_WORKSPACE, not to the scanned path.
    env = {name: value for name, value in os.environ.items() if name != "GITHUB_WORKSPACE"}
    try:
        subprocess.run(cmd + ["scan", project, "--format=sarif", "--output=" + sarif],
                       capture_output=True, text=True, timeout=timeout, cwd=project, env=env)
        with open(sarif, encoding="utf-8") as handle:
            runs = json.load(handle).get("runs", [])
    except Exception:
        return None
    finally:
        shutil.rmtree(out_dir, ignore_errors=True)
    findings = []
    for run in runs:
        for result in run.get("results", []):
            for location in result.get("locations", [])[:1]:
                physical = location.get("physicalLocation", {})
                uri = physical.get("artifactLocation", {}).get("uri", "")
                if uri.startswith("file://"):
                    uri = uri[len("file://"):]
                region = physical.get("region", {})
                start = int(region.get("startLine", 1) or 1)
                findings.append({
                    "rule": result.get("ruleId", ""),
                    "level": result.get("level") or "warning",
                    # Merged detections repeat the message once per line: keep the first.
                    "message": ((result.get("message", {}).get("text", "") or "").strip().splitlines() or [""])[0],
                    "file": os.path.normpath(uri if os.path.isabs(uri) else os.path.join(project, uri)),
                    "start": start,
                    "end": int(region.get("endLine", start) or start),
                })
    return findings


def new_css(project, paths):
    """Classes the edited storefront files add to the project's CSS (skills/archmage-front/css.py), as findings."""
    front = [path for path in paths if path.endswith(STYLE_EXT + (".phtml", ".html"))
             and re.search(r"/view/(?:frontend|base)/|/design/frontend/", path.replace(os.sep, "/"))]
    if not front:
        return []
    try:
        done = subprocess.run([sys.executable, os.path.join(FRONT_DIR, "css.py"), "check", "--json", "--root", project]
                              + front, capture_output=True, text=True, timeout=CSS_TIMEOUT)
        rows = [] if done.returncode == 2 else json.loads(done.stdout)  # 2: css.py says why not, no theme for example
    except Exception:
        WARNINGS.append("Archmage: the CSS check failed or timed out; new classes were not looked for this turn.")
        return []
    return [{"rule": CSS_RULE, "level": "note", "message": "class `%s`: %s" % (row["class"], row["why"]),
             "file": row["file"], "start": row["line"], "end": row["line"]} for row in rows]


def already_in_head(cmd, project, paths):
    """How many times each (file, rule, message) is reported on the HEAD version of these files, scanned
    alone. Empty when that cannot be told: then nothing is taken for old. A cross-file rule (ACL, cron)
    usually disappears in a scan of one file, so its findings stay with the agent."""
    head_dir = tempfile.mkdtemp(prefix="archmage-head-")
    counts = {}
    try:
        for path in paths:
            relative = os.path.relpath(path, project)
            shown = subprocess.run(["git", "-C", project, "show", "HEAD:./" + relative.replace(os.sep, "/")],
                                   capture_output=True, timeout=10)
            if shown.returncode != 0:
                continue
            target = os.path.join(head_dir, relative)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            with open(target, "wb") as handle:
                handle.write(shown.stdout)
        for finding in run_scan(cmd, head_dir, timeout=HEAD_SCAN_TIMEOUT) or []:
            key = (os.path.normpath(os.path.join(project, os.path.relpath(finding["file"], head_dir))), finding["rule"], finding["message"])
            counts[key] = counts.get(key, 0) + 1
    except Exception:
        return {}
    finally:
        shutil.rmtree(head_dir, ignore_errors=True)
    return counts


def emit(obj):
    if WARNINGS:
        obj = dict(obj, systemMessage="\n".join(filter(None, [obj.get("systemMessage")] + WARNINGS)))
    sys.stdout.write(json.dumps(obj))
    sys.exit(0)


def read_edits(session_id):
    try:
        with open(session_file(session_id, ".edits"), encoding="utf-8") as handle:
            return sorted({line.strip() for line in handle if line.strip()})
    except OSError:
        return []


def load_rounds(session_id):
    """Rounds done this turn, the files as they were at the last one, and the findings shown so far."""
    try:
        with open(session_file(session_id, ".rounds"), encoding="utf-8") as handle:
            state = json.load(handle)
        return int(state["rounds"]), dict(state["files"]), {tuple(key) for key in state["seen"]}
    except Exception:
        return 0, {}, set()


def digest(path):
    try:
        with open(path, "rb") as handle:
            return hashlib.sha256(handle.read()).hexdigest()
    except OSError:
        return ""


def clear_turn(session_id):
    for suffix in (".edits", ".rounds"):
        try:
            os.remove(session_file(session_id, suffix))
        except OSError:
            pass


# --- hook entry points ---------------------------------------------------------------------------

def forget_old_sessions(days=2):
    """Per-session files are removed at the end of a turn; drop the ones a crashed session left behind."""
    import time
    limit = time.time() - days * 86400
    for name in os.listdir(data_dir()):
        if name.endswith((".edits", ".rounds")):
            path = os.path.join(data_dir(), name)
            try:
                if os.path.getmtime(path) < limit:
                    os.remove(path)
            except OSError:
                pass


def session_start(payload):
    forget_old_sessions()
    project = project_dir(payload)
    cmd = find_easyaudit(project)
    warnings = profile_warnings(project)

    def say(text, notice=None):
        messages = ([notice] if notice else []) + warnings
        out = {"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": " ".join([text] + warnings)}}
        if messages:
            out["systemMessage"] = "\n".join(messages)
        emit(out)

    if cmd:
        fixer = has_fixer(cmd)
        text = ("Archmage: EasyAudit is available (`%s`). After you edit Magento files, they are checked with it "
                "at the end of your turn." % " ".join(shlex.quote(part) for part in cmd))
        if fixer:
            text += " The sponsors fixer (`fix-apply`) is available: see 'Using the fixer' in the archmage skill."
        say(text)
    text = ("Archmage: EasyAudit was not found. After you edit Magento files, self-check them with the archmage "
            "skill's playbooks. Do not install EasyAudit yourself.")
    notice = None
    marker = os.path.join(data_dir(), "notice-shown")
    if not os.path.exists(marker):  # tell the user once, not every session
        notice = ("Archmage works on its own. Findings are exact with EasyAudit (free): "
                  "https://github.com/crealoz/easyaudit-cli")
        try:
            open(marker, "w").close()
        except OSError:
            pass
    say(text, notice)


def generated_files(payload):
    """Files written by skills/archmage-build/generate.py: it runs in Bash, no Write is seen. Read its output."""
    response = payload.get("tool_response")
    output = response.get("stdout") if isinstance(response, dict) else response
    if "generate.py" not in str((payload.get("tool_input") or {}).get("command")) or not isinstance(output, str):
        return []
    found, listed = [], []
    for line in output.splitlines():
        done = re.match(r"^\d+ files written to (/.+)$", line)
        if not done:
            listed.append(line)
            continue
        module = done.group(1)
        paths = [os.path.join(module, name) for name in listed]
        paths = [path for path in paths if os.path.isfile(path)]
        if not paths and not line.startswith("0 "):  # the list was cut, by a "| tail" for example: take the module
            paths = [os.path.join(folder, name) for folder, _, names in os.walk(module) for name in names]
        found, listed = found + paths, []
    return found


def record(payload):
    generated = [path for path in generated_files(payload) if is_magento_file(path)]
    if generated:
        with open(session_file(payload.get("session_id"), ".edits"), "a", encoding="utf-8") as handle:
            handle.write("".join(path + "\n" for path in generated))
        return
    path = (payload.get("tool_input") or {}).get("file_path") or (payload.get("tool_input") or {}).get("notebook_path")
    if not path:
        return
    path = os.path.normpath(path if os.path.isabs(path) else os.path.join(project_dir(payload), path))
    if is_magento_file(path):
        with open(session_file(payload.get("session_id"), ".edits"), "a", encoding="utf-8") as handle:
            handle.write(path + "\n")


def after_edit(payload):
    session_id = payload.get("session_id")
    edits = [path for path in read_edits(session_id) if os.path.isfile(path)]
    if not edits:
        clear_turn(session_id)
        return
    project = project_dir(payload)
    rel = lambda path: os.path.relpath(path, project) if path.startswith(project) else path
    cmd = find_easyaudit(project)
    disabled, accepted, _ = load_profile(project)
    css = [] if CSS_RULE in disabled else [finding for finding in new_css(project, edits)
                                           if not accepted_for(accepted, CSS_RULE, rel(finding["file"]))]
    edits = [path for path in edits if not path.endswith(STYLE_EXT)]
    if not edits and not css:
        clear_turn(session_id)
        return

    if not cmd:
        # Playbook mode: one reminder per turn, never a second block.
        clear_turn(session_id)
        if payload.get("stop_hook_active"):
            return
        added = ""
        if css:
            added = ("\n\nThese classes are new to the project. Use one it already has, or say in one line why a new one is "
                     "needed (method: %s):\n%s" % (os.path.join(FRONT_DIR, "SKILL.md"), "\n".join(
                         "- %s:%d %s" % (rel(row["file"]), row["start"], row["message"]) for row in css[:MAX_LISTED])))
        if not edits:
            emit({"decision": "block", "reason": "Archmage: you edited stylesheets this turn." + added})
        listed = "\n".join("- " + rel(path) for path in edits[:30])
        profile = ""
        if disabled:
            profile += "\n\nRules this project disabled (%s), skip them: %s" % (PROFILE, ", ".join(sorted(disabled)))
        kept = [entry for entry in accepted if os.path.normpath(str(entry["file"])) in {rel(path) for path in edits}]
        if kept:
            profile += "\n\nFindings this project accepted (%s), do not report or fix them:\n%s" % (PROFILE, "\n".join(
                "- %s on %s: %s" % (entry["rule"], entry["file"], entry.get("reason") or "no reason given") for entry in kept))
        emit({"decision": "block", "reason": (
            "Archmage: you edited Magento files this turn:\n%s\n\n"
            "Before you finish, check your change against the patterns below (one per playbook; cross-file ones "
            "mean opening the other file). Fix anything your change introduced, using the playbook named in "
            "brackets (folder: %s), and tell the user in one line what you checked. Older problems are not yours: "
            "mention them, do not fix them unasked. If you already did this for these files, say so and finish.\n\n%s"
        ) % (listed, os.path.join(SKILL_DIR, "playbooks"), checklist({file_kind(path) for path in edits}, disabled) + profile + added)})

    rounds, before, seen = load_rounds(session_id)
    findings = run_scan(cmd, project) if edits else []
    if findings is None:  # scan failed or timed out: do not hold the agent hostage
        clear_turn(session_id)
        emit({"systemMessage": "Archmage: the EasyAudit scan failed or timed out; nothing was checked this turn."})

    findings += css  # already compared with HEAD, by css.py
    edited = set(edits) | {finding["file"] for finding in css}
    ranges = {path: changed_lines(project, path) for path in edited}
    mine, older, set_aside = [], [], 0
    for finding in findings:
        if finding["file"] not in edited:
            continue
        if finding["rule"] in disabled or accepted_for(accepted, finding["rule"], rel(finding["file"])):
            set_aside += 1
            continue
        if finding["rule"] == CSS_RULE or touches(ranges[finding["file"]], finding["start"], finding["end"]):
            mine.append(finding)
        else:
            older.append(finding)
    # A finding on a changed line may have been there before the change (a line reformatted, a comment
    # added). When HEAD already had as many of the same rule and message in that file, it is not the agent's.
    tracked = sorted({finding["file"] for finding in mine
                      if ranges[finding["file"]] is not None and finding["rule"] != CSS_RULE})
    if tracked:
        head = already_in_head(cmd, project, tracked)
        now = {}
        for finding in mine + older:
            key = (finding["file"], finding["rule"], finding["message"])
            now[key] = now.get(key, 0) + 1
        old = [finding for finding in mine
               if head.get((finding["file"], finding["rule"], finding["message"]), 0)
               >= now[(finding["file"], finding["rule"], finding["message"])]]
        mine = [finding for finding in mine if finding not in old]
        older += old
    by_level = lambda finding: LEVELS.index(finding["level"]) if finding["level"] in LEVELS else len(LEVELS)
    mine.sort(key=by_level)   # stable: errors first, so the cut at MAX_LISTED never drops them
    older.sort(key=by_level)
    where = lambda finding: "%s:%d" % (rel(finding["file"]), finding["start"])
    tag = lambda finding: "[%s, %s]" % (finding["rule"], finding["level"])
    # Grouped by file: "path: rule [level] line 6, rule [level] x12"
    by_file = {}
    for finding in older:
        by_file.setdefault(rel(finding["file"]), {}).setdefault(tag(finding), []).append(finding["start"])
    elsewhere = "; ".join("%s: %s" % (path, ", ".join(
        "%s line %d" % (key, starts[0]) if len(starts) == 1 else "%s x%d" % (key, len(starts))
        for key, starts in tags.items())) for path, tags in list(by_file.items())[:MAX_ELSEWHERE])
    if len(by_file) > MAX_ELSEWHERE:
        elsewhere += " (+%d file(s))" % (len(by_file) - MAX_ELSEWHERE)

    # Shown in an earlier round, in a file not touched since: the agent chose to leave it, asking again only buries its
    # report. An error can be fixed from another file (an ACL, a cron class), so it comes back as long as one changed.
    identity = lambda finding: (finding["file"], finding["rule"], finding["message"])
    files = {path: digest(path) for path in edited}
    changed = {path for path in files if files[path] != before.get(path)}
    left = [finding for finding in mine if identity(finding) in seen and finding["file"] not in changed
            and not (changed and finding["level"] == "error")]
    pending = [finding for finding in mine if finding not in left]
    # A `note` may stay with a reason, so notes alone send the agent back once per turn, not until they are gone.
    only_notes = all(finding["level"] == "note" for finding in pending)
    if not pending or rounds >= MAX_ROUNDS or (rounds and only_notes):
        clear_turn(session_id)
        if mine:
            emit({"systemMessage": "Archmage: %d finding(s) remain on the edited lines after %d round(s). To keep one for good, "
                                   "ask for it to be recorded as `accepted` in %s." % (len(mine), rounds, PROFILE)})
        if older and not payload.get("stop_hook_active"):
            # Not on the changed lines, so the agent is not sent back; the user still gets to know.
            emit({"systemMessage": "Archmage: nothing on the lines changed this turn. %d finding(s) elsewhere in "
                                   "the edited files: %s" % (len(older), elsewhere)})
        return

    with open(session_file(session_id, ".rounds"), "w", encoding="utf-8") as handle:
        json.dump({"rounds": rounds + 1, "files": files, "seen": sorted(seen | {identity(finding) for finding in mine})}, handle)
    mine = pending
    rules = load_rules()
    lines = []
    for finding in mine[:MAX_LISTED]:
        playbook = rules.get(finding["rule"])
        guide = os.path.join(SKILL_DIR, "playbooks", playbook) if playbook else (
            os.path.join(FRONT_DIR, "SKILL.md") if finding["rule"] == CSS_RULE else "no playbook")
        lines.append("- %s  %s  %s\n  playbook: %s" % (where(finding), tag(finding), finding["message"], guide))
    more = len(mine) - MAX_LISTED
    reason = "The Archmage has notes. %d issue(s) on the lines you changed:\n%s" % (len(mine), "\n".join(lines))
    if more > 0:
        reason += "\n(+%d more of the same kind)" % more
    reason += ("\n\nThe level after each rule id is EasyAudit's: fix every `error`, then the `warning`s; a `note` may "
               "stay if you say why in one line. Follow each playbook, then finish. If a playbook's edge case applies, "
               "leave the code and tell the user why. A finding left in place comes back at the next edit of its file: "
               "to keep it for good, ask the user whether to record it as `accepted` in %s (format: 'Project profile' "
               "in %s). Do not write there unasked." % (PROFILE, os.path.join(SKILL_DIR, "SKILL.md")))
    if left:
        reason += "\n\n%d finding(s) you left in an earlier round are settled: do not go back to them." % len(left)
    if older:
        reason += ("\n\nElsewhere in the files you edited, not on your lines (%d): %s\nThese are not yours unless your "
                   "change caused one (a finding can sit on another line than its cause). Mention the count, do not "
                   "fix them unasked." % (len(older), elsewhere))
    if set_aside:
        reason += "\n\n%d finding(s) in these files are disabled or accepted in %s and were left out." % (set_aside, PROFILE)
    shown = []
    for finding in mine:
        playbook = rules.get(finding["rule"])
        if playbook and playbook not in shown and len(shown) < 3:
            shown.append(playbook)
    for playbook in shown:  # inline, so the agent does not need to open a file outside the project
        text = playbook_text(playbook)
        if text:
            reason += "\n\n===== playbook: %s =====\n%s" % (playbook, text)
    emit({"decision": "block", "reason": reason})


def main():
    try:
        payload = json.load(sys.stdin)
    except Exception:
        payload = {}
    action = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        {"session-start": session_start, "record": record, "after-edit": after_edit}.get(action, lambda _: None)(payload)
    except SystemExit:
        raise
    except Exception:
        pass
    if WARNINGS:
        emit({})
    sys.exit(0)


if __name__ == "__main__":
    main()
