# Triumvirate (WoW 3.3.5) — Linux Launcher with MPQ patch auto-update

Launches the Triumvirate server client (WoW 3.3.5a, ChromieCraft gamebase) on Linux (Wine/Proton) and **auto-checks/updates** an MPQ patch
hosted on Google Drive **before** starting the game. Progress popup via zenity.

## What it does

1. Lightweight HEAD request on the Google Drive file → gets `last-modified` + size.
2. Compares against a local cache (`.patch-4.meta`).
   - **Unchanged** → downloads nothing, launches the game directly.
   - **Changed** → downloads the new MPQ, validates it, replaces, launches.
3. Validation before replacing: curl exit code OK + size == `content-length` + `MPQ` magic.
   If the download fails, the old file is **kept** (never overwritten by a corrupt file).
4. zenity progress bar (%) during download.

## Requirements

```bash
# Arch / CachyOS
sudo pacman -S curl zenity
# Debian / Ubuntu
sudo apt install curl zenity
```

Plus: Wine GE (or Proton via umu), and a working WoW 3.3.5a client.

## Configuration

Edit the CONFIG block at the top of `triumvirate.sh`:

| Variable | Purpose |
|----------|---------|
| `GAMEDIR` | Game install folder (contains `Wow.exe` and `Data/`) |
| `GDRIVE_FILE_ID` | Google Drive file ID of the patch (see below) |
| `LAUNCHER` | `wine` or `umu` (Proton via `umu-run`) |
| `WINEPREFIX` | Wine prefix path |
| `WINE` | wine binary — **leave empty to auto-detect** (Lutris GE first, then system wine) |
| `XKB_LAYOUT` / `XKB_VARIANT` | Force a keyboard layout in-game; leave empty to keep your system one |
| `WOW_ARGS` | `Wow.exe` arguments (resolution etc) |

The script checks its dependencies (`curl`, `wine`/`umu-run`) and the game path on
startup, and shows a clear error (zenity popup if available) if something is missing.

**Get the `GDRIVE_FILE_ID`**: from the Drive share URL
`https://drive.google.com/file/d/`**`<ID_HERE>`**`/view`, copy the part between `/d/` and `/view`.

The Drive share must be set to **"Anyone with the link"**.

## Install

```bash
chmod +x triumvirate.sh

# Menu entry (optional)
mkdir -p ~/.local/share/applications
cp triumvirate.desktop ~/.local/share/applications/
# edit Exec= in the .desktop to point to your triumvirate.sh
```

## Run

```bash
./triumvirate.sh
```

## Notes / gotchas

- **Google Drive large files**: `curl -L` (follow redirects) is enough. The client is
  redirected to `drive.usercontent.google.com` which serves the binary directly. No need to
  deal with the "confirm" token for this case.
- **First run**: no cache → downloads once. After that, it skips as long as the Drive file
  doesn't change (`last-modified` identical).
- **Force a re-download**: delete the cache.
  ```bash
  rm "$GAMEDIR/Data/.patch-4.meta"
  ```
- **⚠️ Incompatible patch**: if after an update you get
  `Your login interface files are corrupt. Please reinstall the game.` —
  the MPQ contains a **modified GlueXML/FrameXML** that your `Wow.exe` rejects (signature check).
  You need the matching patched `Wow.exe`, or restore the old MPQ. The launcher breaks nothing:
  put back the old `GDRIVE_FILE_ID`, delete the cache, relaunch.

## License

Public domain / do whatever you want.
