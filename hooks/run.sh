#!/bin/sh
# Archmage hook launcher. The hook logic is in archmage_hook.py (Python 3, standard library only).
# Without Python 3 the hooks do nothing; the skill and playbooks still work.
[ "${ARCHMAGE_HOOK:-on}" = "off" ] && exit 0
command -v python3 >/dev/null 2>&1 || exit 0
exec python3 "$(dirname "$0")/archmage_hook.py" "$@"
