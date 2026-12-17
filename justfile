# Lint baseline recipes. The hooks in .pre-commit-config.yaml are the single source of truth;
# these just run them.

# Install the git hooks (pre-commit and pre-push)
setup:
    prek install

# Every check, including the slow pre-push ones
lint:
    prek run --all-files
    prek run --all-files --hook-stage pre-push

# Apply fixes: formatters, then ruff's and typos' safe fixes
fix:
    -prek run --all-files
    -ruff check --fix .
    -typos --write-changes

# Run one hook on every file, e.g. `just hook ruff-check`
hook id:
    prek run {{id}} --all-files

# Open Quattro Pro 4 in the browser on copies of the sheets, e.g. `just quattro BERNDT.WQ!`
quattro sheet="":
    #!/usr/bin/env bash
    set -euo pipefail
    docker image inspect qp4 >/dev/null 2>&1 || docker build -t qp4 quattro-pro-4/
    # Quattro Pro writes backups next to what it opens, so give it copies, never data/raw.
    work=quattro-pro-4/work
    mkdir -p "$work"
    n=0
    while IFS= read -r f; do
        [ -e "$work/$(basename "$f")" ] || cp "$f" "$work/"
        n=$((n + 1))
    done < <(find data/raw -iname '*.wq!')
    [ "$n" -gt 0 ] || echo "warning: no .WQ! files in data/raw; run: dvc pull data/raw/dtic-adm000368.dvc" >&2
    docker rm -f qp4-gui >/dev/null 2>&1 || true
    docker run -d --rm --name qp4-gui -e GUI=1 -p 127.0.0.1:6080:6080 \
        -v "$PWD/$work:/work" qp4 "Q {{ sheet }}" >/dev/null
    for _ in $(seq 30); do
        line=$(docker logs qp4-gui 2>&1 | grep -m1 'password:' || true)
        [ -n "$line" ] && break
        sleep 0.5
    done
    [ -n "$line" ] || { echo "qp4-gui did not start; see: docker logs qp4-gui" >&2; exit 1; }
    pass=${line##*password: }
    echo "Sheets in $work (C:\\WORK). VNC password: $pass. Stop with: docker rm -f qp4-gui"
    # noVNC reads the password from the URL, so the page connects without asking.
    open "http://localhost:6080/vnc.html?autoconnect=1&resize=scale&password=$pass"

# Installs it on first use (brew install curl sevenzip dosbox-x); see quattro-pro-4/native.sh for screenshots.
# Open Quattro Pro 4 in a native DOSBox-X window, without Docker, e.g. `just quattro-native LIVRMORE.WQ!`
quattro-native sheet="":
    #!/usr/bin/env bash
    set -euo pipefail
    # Quattro Pro writes backups next to what it opens, so give it copies, never data/raw.
    work=quattro-pro-4/work
    mkdir -p "$work"
    n=0
    while IFS= read -r f; do
        [ -e "$work/$(basename "$f")" ] || cp "$f" "$work/"
        n=$((n + 1))
    done < <(find data/raw -iname '*.wq!')
    [ "$n" -gt 0 ] || echo "warning: no .WQ! files in data/raw; run: dvc pull data/raw/dtic-adm000368.dvc" >&2
    echo "Sheets in $work (C:\\WORK). Quit Quattro Pro with /fx (File Exit) to close the window."
    quattro-pro-4/native.sh {{ if sheet == "" { "" } else { quote(sheet) } }}
