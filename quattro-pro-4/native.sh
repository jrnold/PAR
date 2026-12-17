#!/usr/bin/env bash
# native.sh [-o OUT.png] [-w SECONDS] [-k KEYS] [SHEET]
#
# Run Quattro Pro 4 in a native DOSBox-X window, without Docker. On first use it installs Quattro Pro
# into quattro-pro-4/emu with setup.sh. Needs: brew install curl sevenzip dosbox-x
#
#   SHEET  a .WQ! file to open: a path, or a file name in quattro-pro-4/work. A path is copied into
#          work first, because Quattro Pro writes backups next to what it opens.
#   -o     save a screenshot of the window to OUT.png, then quit. Without -o, Quattro Pro stays open
#          until you exit it.
#   -w     seconds from launch to the screenshot (default 25)
#   -k     keystrokes to type after launch, in the mk.py syntax, e.g. '{w22}{f5}E18{enter}'
#
# Screenshots need Screen Recording permission for the terminal (System Settings > Privacy &
# Security). Unlike the Docker image, the native window builds Quattro Pro's WYSIWYG fonts, so
# sheets that use them show up.
set -euo pipefail

usage() { sed -n '2,16s/^# \{0,1\}//p' "$0" >&2; exit 2; }
out='' wait_s=25 keys=''
while getopts 'o:w:k:h' opt; do
    case $opt in
        o) out=$OPTARG ;;
        w) wait_s=$OPTARG ;;
        k) keys=$OPTARG ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))
[ $# -le 1 ] || usage
sheet=${1:-}

here=$(cd "$(dirname "$0")" && pwd)
emu=$here/emu     # the Quattro Pro install; it's copyrighted, so it stays out of git
c=$emu/c
work=$here/work

command -v dosbox-x >/dev/null || { echo "dosbox-x not found; run: brew install dosbox-x" >&2; exit 1; }
[ -s "$c/QPRO/Q.EXE" ] || "$here/setup.sh" "$emu"

mkdir -p "$work"
name=''
if [ -n "$sheet" ]; then
    name=$(basename "$sheet")
    if [ -f "$sheet" ]; then
        [ "$(cd "$(dirname "$sheet")" && pwd)" = "$work" ] || cp "$sheet" "$work/$name"
    elif [ ! -f "$work/$name" ]; then
        echo "no such sheet: $sheet" >&2
        exit 1
    fi
fi
rm -rf "$c/WORK" && ln -s "$work" "$c/WORK"   # DOSBox-X follows the symlink

rm -f "$c/KEYS.DAT"
[ -n "$keys" ] && python3 "$here/mk.py" "$c/KEYS.DAT" "$keys"

conf=$(mktemp -t qp4-dosbox.XXXXXX)
trap 'rm -f "$conf"' EXIT
{
    cat <<CONF
[sdl]
autolock=false
[dosbox]
memsize=16
machine=svga_s3
quit warning=false
[cpu]
cycles=max
[dos]
files=60
[autoexec]
mount c "$c" -nocachedir
c:
set PATH=C:\\QPRO;%PATH%
CONF
    [ -n "$keys" ] && echo 'KEYS.COM'
    echo 'cd \WORK'
    echo "Q $name"
    echo 'exit'
} >"$conf"

if [ -z "$out" ]; then
    dosbox-x -conf "$conf" -nopromptfolder -fastlaunch >/dev/null 2>&1
    exit
fi

dosbox-x -conf "$conf" -nopromptfolder -fastlaunch >/dev/null 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; rm -f "$conf"' EXIT

sleep "$wait_s"
kill -0 "$pid" 2>/dev/null || { echo "DOSBox-X exited before the screenshot" >&2; exit 1; }

# The window ID of DOSBox-X's main window, found by its process ID.
wid=$(osascript -l JavaScript - "$pid" <<'JXA'
ObjC.import('CoreGraphics');
function run(argv) {
  const pid = Number(argv[0]);
  const windows = ObjC.deepUnwrap(ObjC.castRefToObject(
    $.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly, $.kCGNullWindowID)));
  const w = windows.find(w => w.kCGWindowOwnerPID === pid && w.kCGWindowLayer === 0);
  return w ? String(w.kCGWindowNumber) : '';
}
JXA
)
[ -n "$wid" ] || { echo "no DOSBox-X window found for process $pid" >&2; exit 1; }

mkdir -p "$(dirname "$out")"
screencapture -l "$wid" "$out"
echo "wrote $out"
