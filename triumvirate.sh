#!/usr/bin/env bash
# Triumvirate (WoW 3.3.5) — Linux launcher with MPQ patch auto-update (Google Drive).
# Runs on a ChromieCraft 3.3.5a gamebase client.
# See README.md. Edit the CONFIG block below.

# --- CONFIG ------------------------------------------------------------------
# Game install folder (contains Wow.exe and Data/).
GAMEDIR="$HOME/Games/umu/umu-default/drive_c/Program Files/ChromieCraft_3.3.5a"

# Google Drive file ID of the patch (from .../file/d/<ID>/view).
GDRIVE_FILE_ID="REPLACE_WITH_YOUR_GOOGLE_DRIVE_ID"

# How to run the game. "wine" or "umu" (Proton via umu-run).
LAUNCHER="wine"

# Wine prefix (used by both wine and umu).
WINEPREFIX="$HOME/Games/umu/umu-default"

# wine binary. Leave empty to auto-detect (Lutris GE first, then system wine).
WINE=""

# Force a keyboard layout in-game (e.g. XKB_LAYOUT="fr" XKB_VARIANT="azerty").
# Leave empty to keep your system layout.
XKB_LAYOUT=""
XKB_VARIANT=""

# Wow.exe arguments (resolution etc).
WOW_ARGS=(-width 1920 -height 1080)
# -----------------------------------------------------------------------------

EXE="$GAMEDIR/Wow.exe"
MPQ_FILE="$GAMEDIR/Data/patch-4.MPQ"
GDRIVE_URL="https://drive.google.com/uc?export=download&id=${GDRIVE_FILE_ID}"
TEMP_MPQ="$GAMEDIR/Data/patch-4.MPQ.tmp"
META_CACHE="$GAMEDIR/Data/.patch-4.meta"

die() {
    echo "ERROR: $*" >&2
    command -v zenity >/dev/null 2>&1 && zenity --error --text="$*" --width=400 2>/dev/null
    exit 1
}

# --- Dependency checks -------------------------------------------------------
command -v curl >/dev/null 2>&1 || die "curl is not installed."
[[ -f "$EXE" ]] || die "Wow.exe not found: $EXE  (check GAMEDIR)"

# Auto-detect wine if needed (wine launcher only).
if [[ "$LAUNCHER" == "wine" && -z "$WINE" ]]; then
    WINE=$(ls -1 "$HOME"/.local/share/lutris/runners/wine/*/bin/wine 2>/dev/null | sort -V | tail -1)
    [[ -z "$WINE" ]] && WINE=$(command -v wine)
fi

case "$LAUNCHER" in
    wine) [[ -x "$WINE" ]] || die "wine not found. Set WINE= in the config." ;;
    umu)  command -v umu-run >/dev/null 2>&1 || die "umu-run not installed." ;;
    *)    die "LAUNCHER must be 'wine' or 'umu' (got '$LAUNCHER')." ;;
esac

cleanup() {
    [[ "$LAUNCHER" == "wine" ]] && WINEPREFIX="$WINEPREFIX" "$WINE" wineserver -k 2>/dev/null
}
trap cleanup EXIT

# --- Patch update ------------------------------------------------------------
# "last-modified|content-length" of the remote file (HEAD, follows redirects).
remote_meta() {
    curl -sIL "$GDRIVE_URL" 2>/dev/null | tr -d '\r' | awk '
        tolower($1)=="last-modified:" { sub(/^[^ ]+ /,""); lm=$0 }
        tolower($1)=="content-length:" && $2+0>0 { cl=$2 }
        END { print lm "|" cl }'
}

# Step stream consumed by zenity --progress.
run_pipeline() {
    echo "3"; echo "# Checking for updates..."

    local meta lm cl local_size cached
    meta=$(remote_meta); lm=${meta%|*}; cl=${meta#*|}
    [[ -z "$cl" || "$cl" == "$meta" ]] && cl=""

    local_size=0; [[ -f "$MPQ_FILE" ]] && local_size=$(stat -c%s "$MPQ_FILE")
    cached=""; [[ -f "$META_CACHE" ]] && cached=$(cat "$META_CACHE")

    if [[ -n "$lm" && "$cached" == "$meta" && "$local_size" == "$cl" && -f "$MPQ_FILE" ]]; then
        echo "100"; echo "# patch-4.MPQ already up to date."; return
    fi

    echo "8"; echo "# Downloading patch-4.MPQ..."
    curl -sL "$GDRIVE_URL" -o "$TEMP_MPQ" &
    local curl_pid=$!
    while kill -0 "$curl_pid" 2>/dev/null; do
        if [[ -n "$cl" && -f "$TEMP_MPQ" ]]; then
            local cur pct
            cur=$(stat -c%s "$TEMP_MPQ" 2>/dev/null || echo 0)
            pct=$(( cur * 100 / cl )); (( pct > 99 )) && pct=99
            echo "$(( 8 + pct * 82 / 100 ))"
            echo "# Downloading... ${pct}% ($(( cur/1048576 ))/$(( cl/1048576 )) MB)"
        fi
        sleep 0.5
    done
    wait "$curl_pid"; local rc=$?

    echo "92"; echo "# Verifying file..."
    local ok=1
    [[ $rc -ne 0 ]] && ok=0
    [[ ! -s "$TEMP_MPQ" ]] && ok=0
    [[ -n "$cl" && "$(stat -c%s "$TEMP_MPQ" 2>/dev/null)" != "$cl" ]] && ok=0
    if [[ -f "$TEMP_MPQ" ]]; then
        [[ "$(head -c4 "$TEMP_MPQ" | tr -d '\0')" != MPQ* ]] && ok=0
    fi

    if [[ $ok -eq 0 ]]; then
        echo "# Download failed — keeping existing file."
        rm -f "$TEMP_MPQ"; sleep 1.5; echo "100"; return
    fi

    echo "97"; echo "# Installing update..."
    mv "$TEMP_MPQ" "$MPQ_FILE"
    echo "$meta" > "$META_CACHE"
    echo "100"; echo "# patch-4.MPQ updated."
}

if command -v zenity >/dev/null 2>&1; then
    run_pipeline | zenity --progress --title="Triumvirate — Update" \
        --text="Initializing..." --width=440 --auto-close --no-cancel 2>/dev/null
else
    run_pipeline
fi

# --- Launch ------------------------------------------------------------------
env_args=(WINEPREFIX="$WINEPREFIX" WINEDLLOVERRIDES="d3d9=n")
[[ -n "$XKB_LAYOUT" ]]  && env_args+=("XKB_DEFAULT_LAYOUT=$XKB_LAYOUT")
[[ -n "$XKB_VARIANT" ]] && env_args+=("XKB_DEFAULT_VARIANT=$XKB_VARIANT")

cd "$GAMEDIR" || die "cannot cd to $GAMEDIR"

if [[ "$LAUNCHER" == "umu" ]]; then
    env "${env_args[@]}" GAMEID="${GAMEID:-0}" STORE="${STORE:-none}" \
        umu-run "$EXE" "${WOW_ARGS[@]}"
else
    WINEPREFIX="$WINEPREFIX" "$WINE" wineserver -k 2>/dev/null
    env "${env_args[@]}" "$WINE" "$EXE" "${WOW_ARGS[@]}"
fi
