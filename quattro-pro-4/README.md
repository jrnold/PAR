# Quattro Pro 4 in DOSBox-X

Borland Quattro Pro 4.0 for DOS, running under DOSBox-X, either in a Docker image or in a native
macOS window. Use it to open the `.WQ!` spreadsheets from the PAR diskettes, for example to export a
sheet that `sqz` can't read.

Both ways download Quattro Pro from WinWorld, so the image and `quattro-pro-4/emu/` contain
copyrighted software. Keep them local: never push the image to a public registry or commit `emu/`.

  | Way               | Start with                         | Use it for                                                           |
  | ----------------- | ---------------------------------- | -------------------------------------------------------------------- |
  | [Native](#native) | `just quattro-native LIVRMORE.WQ!` | macOS; screenshots of sheets with WYSIWYG fonts.                     |
  | [Docker](#build)  | `just quattro LIVRMORE.WQ!`        | Any host with Docker; headless runs. Sheets with WYSIWYG fonts hang. |

## Build

```sh
docker build -t qp4 quattro-pro-4/
```

The build runs `setup.sh`, which checks the download against a SHA-256, unpacks the two floppy
images, and drives `INSTALL.EXE` inside DOSBox-X with `KEYS.COM` feeding the keystrokes. It takes a
few minutes. To use a different download, set `QP4_SHA256` in the build.

## Run

The container has no native window. Docker Desktop on macOS can't show one, so there are two modes.

**In a browser.** DOSBox-X runs on a virtual display that is served through VNC and noVNC:

```sh
docker run -d --name qp4-gui -e GUI=1 -p 127.0.0.1:6080:6080 \
  -v "$PWD/sheets:/work" qp4 'Q BERNDT.WQ!'
docker logs qp4-gui    # prints the URL and a random VNC password
```

Open <http://localhost:6080/vnc.html?autoconnect=1&resize=scale> and enter the password. Each start
generates a new one. Always publish the port on `127.0.0.1`. Quitting Quattro Pro ends the
container. Remove it with `docker rm -f qp4-gui`.

**Headless.** Feed in keystrokes and save screenshots:

```sh
docker run --rm -e KEYS='{w5}/fr{enter}' -e SHOT_AT='8' -v "$PWD/sheets:/work" qp4
```

The screenshots land in the mounted folder as `shot-<seconds>.png`.

## Native

On macOS, `native.sh` runs Quattro Pro in a native DOSBox-X window, without Docker:

```sh
brew install curl sevenzip dosbox-x
just quattro-native 'LIVRMORE.WQ!'    # copies every sheet in data/raw into work/, then opens one
```

The first run installs Quattro Pro into `quattro-pro-4/emu/` with `setup.sh`, which takes a few
minutes and opens the installer in a window. Later runs start in seconds. Quit with `/fx` (File
Exit).

Use it for screenshots. In the container, Quattro Pro hangs at "Now building font" when it opens a
sheet with WYSIWYG fonts, such as LIVRMORE or CRETE, so its screenshots of those sheets are blank.
The native window builds the fonts:

```sh
quattro-pro-4/native.sh -o livermore.png -w 32 -k '{w22}{f5}E18{enter}' 'data/raw/dtic-adm000368/LIVRMORE.WQ!'
```

`-o` saves a screenshot of the window and quits, `-w` is the seconds to wait before it, and `-k` is
keystrokes to type first, in the `mk.py` syntax (here, go to cell `E18`). The terminal needs Screen
Recording permission for `screencapture`.

## Files

The host folder you mount at `/work` appears in DOS as `C:\WORK`, and the program starts there.
Quattro Pro writes backup and temporary files next to what it opens, so mount a copy of the
spreadsheets, not `data/raw/`.

Each argument after the image name is one DOS command, run from `C:\QPRO`. The default is `Q`.
`Q BERNDT.WQ!` opens a file at start. Inside Quattro Pro, `/File Retrieve` (`/fr`) opens others.

## Environment variables

  | Variable  | Meaning                                                                             |
  | --------- | ----------------------------------------------------------------------------------- |
  | `GUI`     | Set to `1` to serve the display on port 6080 with a password.                       |
  | `KEYS`    | Keystrokes to type after start, in the `mk.py` syntax (`{w5}`, `{enter}`, `{f10}`). |
  | `SHOT_AT` | Space-separated seconds after start at which to save `/work/shot-<s>.png`.          |
  | `TIMEOUT` | Kill DOSBox-X after this many seconds. Default 120, or never with `GUI`.            |

## Files in this folder

  | File            | Purpose                                                                                                                 |
  | --------------- | ----------------------------------------------------------------------------------------------------------------------- |
  | `Dockerfile`    | Installs the tools, runs `setup.sh`, and adds the VNC packages.                                                         |
  | `setup.sh`      | Downloads, verifies and installs Quattro Pro under DOSBox-X. Embeds the 213-byte `KEYS.COM` keystroke feeder as base64. |
  | `entrypoint.sh` | Writes the DOSBox-X config, starts the display, and runs the commands.                                                  |
  | `mk.py`         | Builds the `KEYS.DAT` file that `KEYS.COM` types into the session.                                                      |
  | `native.sh`     | Runs Quattro Pro in a native macOS DOSBox-X window, installing it with `setup.sh` first; can save a screenshot.         |
