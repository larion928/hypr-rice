# Restore points: every path rice may touch, its absence or contents, and the system/package state.
# The baseline is immutable; daily snapshots contain user files only and need no administrator rights.

SNAPSHOT_STORE="$HOME/.local/share/hypr-rice/snapshots"
PACKAGE_JOURNAL="$HOME/.local/share/hypr-rice/package-journal"
SYSTEM_ROOT=${RICE_SYSTEM_ROOT:-/}
SNAPSHOT_CREATED=""

snapshot_create() {  # snapshot_create baseline|daily|manual|pre-uninstall [ID]
    local kind=$1 id=${2:-} snapshot
    if [ -z "$id" ]; then
        id="$(date +%Y%m%d-%H%M%S)-$kind"
    fi
    snapshot="$SNAPSHOT_STORE/$id"
    [ ! -e "$snapshot" ] || die "снимок уже существует: $snapshot"
    mkdir -p "$snapshot" || return 1
    chmod 700 "$SNAPSHOT_STORE" "$snapshot" || return 1

    snapshot_home_files "$snapshot" "$kind" || return 1
    snapshot_packages "$snapshot" "$kind" || return 1
    if [ "$kind" != daily ]; then
        snapshot_system_files "$snapshot" || return 1
        snapshot_services "$snapshot" || return 1
        snapshot_gsettings "$snapshot" || return 1
    fi
    printf '%s\n' "format=1" "kind=$kind" "created=$(date --iso-8601=seconds)" > "$snapshot/meta"
    snapshot_seal "$snapshot" || return 1
    SNAPSHOT_CREATED=$snapshot
    [ "$kind" = daily ] && snapshot_prune
    return 0
}

snapshot_home_paths() {  # snapshot_home_paths KIND: paths relative to $HOME
    local kind=$1
    if [ "$kind" != daily ]; then
        (cd "$SRC/home" && find . -type f -print0 -o -type l -print0) | tr '\0' '\n' | sed 's|^\./||'
        printf '%s\n' ".config/hypr-rice"
        local d
        for d in "${RICE_DIRS[@]}"; do printf '.config/%s\n' "$d"; done
    else
        printf '%s\n' ".config/hypr-rice" ".config/hypr/binds-user.lua" ".config/hypr/user.lua" \
            ".config/hypr/monitors.lua" ".config/hypr/devices.lua"
    fi
    snapshot_external_paths
}

snapshot_external_paths() {
    printf '%s\n' \
        ".config/Code - OSS/User/settings.json" ".config/Code - OSS/User/keybindings.json" \
        ".claude/settings.json" ".claude/statusline.sh" \
        ".config/gtk-3.0/settings.ini" ".config/gtk-3.0/gtk.css" \
        ".config/gtk-4.0/settings.ini" ".config/gtk-4.0/gtk.css" ".config/gtk-4.0/gtk-dark.css" \
        ".config/mimeapps.list" ".config/gamemode.ini" ".config/drift/config.toml" \
        ".config/obsidian/obsidian.json" ".config/chromium-flags.conf" ".config/brave-flags.conf" \
        ".config/chrome-flags.conf" ".local/share/applications/umu-run.desktop" \
        ".local/share/hypr-themes" ".config/vesktop/themes/hypr-rice.theme.css" \
        ".config/vesktop/settings/settings.json" \
        ".var/app/dev.vencord.Vesktop/config/vesktop/themes/hypr-rice.theme.css" \
        ".var/app/dev.vencord.Vesktop/config/vesktop/settings/settings.json"
    snapshot_browser_paths
    snapshot_obsidian_paths
}

snapshot_browser_paths() {
    local root prefs profile
    local roots=(.config/mozilla/firefox .mozilla/firefox .librewolf
        .var/app/io.gitlab.librewolf-community/.librewolf .zen .config/zen)
    for root in "${roots[@]}"; do
        for prefs in "$HOME/$root"/*/prefs.js; do
            [ -f "$prefs" ] || continue
            profile=${prefs#"$HOME"/}
            profile=${profile%/prefs.js}
            printf '%s\n' "$profile/chrome" "$profile/user.js"
        done
    done
    for root in .config/chromium .config/BraveSoftware/Brave-Browser .config/google-chrome; do
        for prefs in "$HOME/$root"/Default/Preferences "$HOME/$root"/Profile\ */Preferences; do
            [ -f "$prefs" ] || continue
            profile=${prefs#"$HOME"/}
            printf '%s\n' "$profile" "${profile%/Preferences}/background.jpg"
        done
    done
}

snapshot_obsidian_paths() {
    local config="$HOME/.config/obsidian/obsidian.json" vault
    [ -f "$config" ] || return 0
    while IFS= read -r vault; do
        [ -n "$vault" ] || continue
        case "$vault" in "$HOME"/*) printf '%s\n' "${vault#"$HOME"/}/.obsidian/snippets/hypr-rice.css" \
            "${vault#"$HOME"/}/.obsidian/appearance.json" ;; esac
    done < <(python3 - "$config" <<'PY' 2>/dev/null
import json, sys
try:
    with open(sys.argv[1], encoding="utf-8") as source:
        vaults = json.load(source).get("vaults", {})
    for vault in vaults.values():
        print(vault["path"])
except (OSError, ValueError, KeyError, TypeError, AttributeError):
    pass
PY
)
}

snapshot_home_files() {
    local snapshot=$1 kind=$2 path
    local paths=() existing=() absent=()
    mapfile -t paths < <(snapshot_home_paths "$kind" | sed '/^$/d' | sort -u)
    printf '%s\n' "${paths[@]}" > "$snapshot/home.paths"
    for path in "${paths[@]}"; do
        if [ -e "$HOME/$path" ] || [ -L "$HOME/$path" ]; then
            existing+=("$path")
        else
            absent+=("$path")
        fi
    done
    printf '%s\n' "${absent[@]}" > "$snapshot/home.absent"
    if [ ${#existing[@]} -gt 0 ]; then
        tar -C "$HOME" -czf "$snapshot/home.tar.gz" -- "${existing[@]}"
    else
        tar -C "$HOME" -czf "$snapshot/home.tar.gz" -T /dev/null
    fi
}

snapshot_system_paths() {
    printf '%s\n' "$SDDM_CONF" "$DISPLAY_MANAGER_UNIT" "$THEME_ROOT" "$SUDOERS_RULE" "$CACHE_TRIM" \
        "$CACHE_TRIM_HOOK" "$PACMAN_CONF" "$MIRRORLIST" "$ZRAM_CONF" "$ZRAM_SYSCTL" "$EARLYOOM_CONF" \
        "$PROTON_BINFMT" "$NTSYNC_LOAD" "$NTSYNC_RULE" \
        "$SYSTEM_ROOT/etc/sddm.conf.d" "$SYSTEM_ROOT/etc/tmpfiles.d/fn-lock.conf" \
        "$SYSTEM_ROOT/etc/tmpfiles.d/hypr-rice-power.conf" "$SYSTEM_ROOT/etc/tmpfiles.d/hypr-rice-battery.conf" \
        "$SYSTEM_ROOT/var/lib/sddm/state.conf"
}

snapshot_system_files() {
    local snapshot=$1 path relative
    local paths=() existing=() absent=()
    mapfile -t paths < <(snapshot_system_paths | sed '/^$/d' | sort -u)
    for path in "${paths[@]}"; do
        relative=${path#"$SYSTEM_ROOT"/}
        [ "$SYSTEM_ROOT" = / ] && relative=${path#/}
        printf '%s\n' "$relative" >> "$snapshot/system.paths"
        if [ -e "$path" ] || [ -L "$path" ]; then
            existing+=("$relative")
        else
            printf '%s\n' "$relative" >> "$snapshot/system.absent"
        fi
    done
    touch "$snapshot/system.absent"
    if [ ${#existing[@]} -gt 0 ]; then
        sudo tar -C "$SYSTEM_ROOT" -czf "$snapshot/system.tar.gz" -- "${existing[@]}"
    else
        tar -C "$SYSTEM_ROOT" -czf "$snapshot/system.tar.gz" -T /dev/null
    fi
}

snapshot_packages() {
    local snapshot=$1 kind=${2:-} name
    local bootstrap="$HOME/.cache/hypr-rice/bootstrap"
    if [ "$kind" = baseline ] && [ -f "$bootstrap/packages.all" ]; then
        for name in all explicit versions; do cp "$bootstrap/packages.$name" "$snapshot/packages.$name"; done
        return 0
    fi
    pacman -Qq 2>/dev/null | sort > "$snapshot/packages.all" || return 1
    pacman -Qqe 2>/dev/null | sort > "$snapshot/packages.explicit" || return 1
    pacman -Q 2>/dev/null > "$snapshot/packages.versions" || return 1
}

snapshot_services() {
    local snapshot=$1 unit state active
    local system_units=(NetworkManager.service bluetooth.service sddm.service gdm.service fstrim.timer earlyoom.service)
    local user_units=(pipewire.socket pipewire-pulse.socket wireplumber.service cache-trim.timer
        rice-doctor.timer rice-backup.timer histuid.service portal-restart.timer syncthing.service
        rice-clipboard.service rice-udiskie.service rice-kdeconnect.service rice-layout-fixer.service)
    : > "$snapshot/services"
    for unit in "${system_units[@]}"; do
        state=$(sudo systemctl is-enabled "$unit" 2>/dev/null || true)
        active=$(sudo systemctl is-active "$unit" 2>/dev/null || true)
        printf 'system\t%s\t%s\t%s\n' "$unit" "$state" "$active" >> "$snapshot/services"
    done
    for unit in "${user_units[@]}"; do
        state=$(systemctl --user is-enabled "$unit" 2>/dev/null || true)
        active=$(systemctl --user is-active "$unit" 2>/dev/null || true)
        printf 'user\t%s\t%s\t%s\n' "$unit" "$state" "$active" >> "$snapshot/services"
    done
}

snapshot_gsettings() {
    local snapshot=$1 key value
    local keys=(gtk-theme icon-theme cursor-theme cursor-size color-scheme font-name document-font-name monospace-font-name)
    : > "$snapshot/gsettings"
    command -v gsettings >/dev/null || return 0
    for key in "${keys[@]}"; do
        value=$(gsettings get org.gnome.desktop.interface "$key" 2>/dev/null || true)
        [ -n "$value" ] && printf '%s\t%s\n' "$key" "$value" >> "$snapshot/gsettings"
    done
    return 0
}

snapshot_seal() {
    local snapshot=$1
    (cd "$snapshot" && find . -maxdepth 1 -type f ! -name checksums ! -name complete -print0 \
        | sort -z | xargs -0 sha256sum > checksums) || return 1
    touch "$snapshot/complete"
}

snapshot_verify() {
    local snapshot=$1
    [ -f "$snapshot/complete" ] && [ -f "$snapshot/home.paths" ] && [ -f "$snapshot/home.tar.gz" ] || return 1
    (cd "$snapshot" && sha256sum -c checksums >/dev/null 2>&1)
}

snapshot_restore_home() {
    local snapshot=$1 current=${2:-} path paths
    for paths in "$snapshot/home.paths" "${current:+$current/home.paths}"; do
        [ -n "$paths" ] || continue
        while IFS= read -r path; do
            case "$path" in ""|/*|../*|*/../*) die "небезопасный путь в снимке: $path" ;; esac
            rm -rf -- "$HOME/$path" || return 1
        done < "$paths"
    done
    tar -C "$HOME" -xzf "$snapshot/home.tar.gz"
}

snapshot_restore_system() {
    local snapshot=$1 relative
    [ -f "$snapshot/system.tar.gz" ] || return 0
    while IFS= read -r relative; do
        case "$relative" in ""|/*|../*|*/../*) die "небезопасный системный путь в снимке: $relative" ;; esac
        sudo rm -rf -- "$SYSTEM_ROOT/$relative" || return 1
    done < "$snapshot/system.paths"
    sudo tar -C "$SYSTEM_ROOT" -xzf "$snapshot/system.tar.gz"
}

snapshot_restore_services() {
    local snapshot=$1 scope unit state active
    [ -f "$snapshot/services" ] || return 0
    while IFS=$'\t' read -r scope unit state active; do
        snapshot_restore_service "$scope" "$unit" "$state" "$active" || return 1
    done < "$snapshot/services"
}

snapshot_restore_service() {
    local scope=$1 unit=$2 state=$3 active=$4
    local command=(systemctl)
    [ "$scope" = user ] && command+=(--user)
    [ "$scope" = system ] && command=(sudo systemctl)
    case "$state" in
        enabled|enabled-runtime) "${command[@]}" enable "$unit" >/dev/null 2>&1 || return 1 ;;
        disabled) "${command[@]}" disable "$unit" >/dev/null 2>&1 || return 1 ;;
        masked|masked-runtime) "${command[@]}" mask "$unit" >/dev/null 2>&1 || return 1 ;;
    esac
    case "$active" in
        active) "${command[@]}" start "$unit" >/dev/null 2>&1 || return 1 ;;
        inactive|failed) "${command[@]}" stop "$unit" >/dev/null 2>&1 || return 1 ;;
    esac
    return 0
}

snapshot_restore_gsettings() {
    local snapshot=$1 key value
    [ -f "$snapshot/gsettings" ] || return 0
    command -v gsettings >/dev/null || return 0
    while IFS=$'\t' read -r key value; do
        [ -n "$key" ] && set_interface "$key" "$value"
    done < "$snapshot/gsettings"
}

snapshot_restore() {
    local snapshot=$1 current=${2:-}
    snapshot_verify "$snapshot" || die "снимок повреждён или неполон: $snapshot"
    snapshot_restore_home "$snapshot" "$current" || return 1
    snapshot_restore_system "$snapshot" || return 1
    snapshot_restore_services "$snapshot" || return 1
    snapshot_restore_gsettings "$snapshot"
}

snapshot_prune() {
    local keep_daily=7 keep_weekly=4 snapshot name week
    local -A weeks=()
    local count=0
    while IFS= read -r snapshot; do
        name=${snapshot##*/}
        count=$((count + 1))
        [ "$count" -le "$keep_daily" ] && continue
        week=$(date -d "${name:0:8}" +%G-W%V 2>/dev/null || true)
        if [ -n "$week" ] && [ -z "${weeks[$week]:-}" ] && [ ${#weeks[@]} -lt "$keep_weekly" ]; then
            weeks[$week]=1
        else
            rm -rf -- "$snapshot"
        fi
    done < <(find "$SNAPSHOT_STORE" -mindepth 1 -maxdepth 1 -type d -name '*-daily' | sort -r)
}

baseline_snapshot() {
    local snapshot
    snapshot=$(install_setting snapshot)
    if [ -z "$snapshot" ] && snapshot_verify "$SNAPSHOT_STORE/baseline" 2>/dev/null; then
        snapshot="$SNAPSHOT_STORE/baseline"
    fi
    [ -n "$snapshot" ] && snapshot_verify "$snapshot" 2>/dev/null && printf '%s\n' "$snapshot"
}

prepare_baseline_snapshot() {
    if [ -f "$MARKER" ]; then
        BASELINE_SNAPSHOT=$(baseline_snapshot)
        return 0
    fi
    if snapshot_verify "$SNAPSHOT_STORE/baseline" 2>/dev/null; then
        BASELINE_SNAPSHOT="$SNAPSHOT_STORE/baseline"
    else
        if [ -e "$SNAPSHOT_STORE/baseline" ] && [ ! -e "$SNAPSHOT_STORE/baseline/complete" ]; then
            rm -rf -- "$SNAPSHOT_STORE/baseline"
        fi
        step "Снимок состояния до rice"
        snapshot_create baseline baseline || die "не удалось создать снимок до установки; ничего не изменено"
        BASELINE_SNAPSHOT=$SNAPSHOT_CREATED
    fi
    snapshot_verify "$BASELINE_SNAPSHOT" || die "снимок до установки повреждён; ничего не изменено"
    ok "точка возврата: $BASELINE_SNAPSHOT"
}

cmd_snapshot() {
    local kind=${1:-manual}
    case "$kind" in baseline|daily|manual|pre-uninstall) ;; *) die "rice snapshot [manual|daily]" ;; esac
    [ "$kind" = daily ] || need_sudo
    snapshot_create "$kind" || die "не удалось создать снимок"
    ok "снимок сохранён: $SNAPSHOT_CREATED"
}

cmd_snapshots() {
    local snapshot name kind created
    while IFS= read -r snapshot; do
        [ -f "$snapshot/complete" ] || continue
        name=${snapshot##*/}
        kind=$(sed -n 's/^kind=//p' "$snapshot/meta")
        created=$(sed -n 's/^created=//p' "$snapshot/meta")
        printf '%s\t%s\t%s\n' "$name" "$kind" "$created"
    done < <(find "$SNAPSHOT_STORE" -mindepth 1 -maxdepth 1 -type d | sort)
}

PACKAGE_STATE_BEFORE=""
PACKAGE_JOURNAL_DEPTH=0
journal_packages_before() {
    if [ "$PACKAGE_JOURNAL_DEPTH" -eq 0 ]; then
        PACKAGE_STATE_BEFORE=$(mktemp)
        if ! pacman -Qq 2>/dev/null | sort > "$PACKAGE_STATE_BEFORE"; then
            rm -f "$PACKAGE_STATE_BEFORE"
            PACKAGE_STATE_BEFORE=""
            return 1
        fi
    fi
    PACKAGE_JOURNAL_DEPTH=$((PACKAGE_JOURNAL_DEPTH + 1))
}

journal_packages_after() {
    local status=0
    PACKAGE_JOURNAL_DEPTH=$((PACKAGE_JOURNAL_DEPTH - 1))
    [ "$PACKAGE_JOURNAL_DEPTH" -eq 0 ] || return 0
    journal_packages_from "$PACKAGE_STATE_BEFORE" || status=$?
    rm -f "$PACKAGE_STATE_BEFORE"
    PACKAGE_STATE_BEFORE=""
    return "$status"
}

journal_packages_from() {  # remember every package added or removed since this package list
    local before=$1 current
    [ -f "$before" ] || return 0
    current=$(mktemp)
    if ! pacman -Qq 2>/dev/null | sort > "$current"; then
        rm -f "$current"
        return 1
    fi
    mkdir -p "$(dirname "$PACKAGE_JOURNAL")"
    comm -13 "$before" "$current" | sed 's/^/installed\t/' >> "$PACKAGE_JOURNAL"
    comm -23 "$before" "$current" | sed 's/^/removed\t/' >> "$PACKAGE_JOURNAL"
    rm -f "$current"
}

PACKAGE_TO_REMOVE=()
PACKAGE_TO_INSTALL=()
PACKAGE_TO_DEPS=()
PACKAGE_TO_EXPLICIT=()

snapshot_package_plan() {
    local snapshot=$1 action name current
    local -A seen=()
    PACKAGE_TO_REMOVE=()
    PACKAGE_TO_INSTALL=()
    PACKAGE_TO_DEPS=()
    PACKAGE_TO_EXPLICIT=()
    [ -f "$snapshot/packages.all" ] || return 0
    current=$(mktemp)
    if ! pacman -Qq 2>/dev/null | sort > "$current"; then
        rm -f "$current"
        return 1
    fi
    while IFS=$'\t' read -r action name; do
        case "$action" in installed|removed|wanted) ;; *) continue ;; esac
        [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9@._+:-]*$ ]] || die "некорректное имя пакета в журнале: $name"
        [ -z "${seen[$name]:-}" ] || continue
        seen[$name]=1
        if grep -qxF "$name" "$snapshot/packages.all"; then
            if ! grep -qxF "$name" "$current"; then
                [ "$action" = wanted ] && continue
                PACKAGE_TO_INSTALL+=("$name")
            fi
            if grep -qxF "$name" "$snapshot/packages.explicit"; then
                PACKAGE_TO_EXPLICIT+=("$name")
            else
                PACKAGE_TO_DEPS+=("$name")
            fi
        elif [ "$action" != wanted ] && grep -qxF "$name" "$current"; then
            PACKAGE_TO_REMOVE+=("$name")
        fi
    done < <(cat "$PACKAGE_JOURNAL" 2>/dev/null; { list "$SRC/packages/base.txt"; list "$SRC/packages/aur.txt"; } \
        | sed 's/^/wanted\t/')
    rm -f "$current"
    return 0
}

snapshot_restore_packages() {
    local snapshot=$1
    snapshot_verify "$snapshot" || die "нельзя вернуть пакеты по повреждённому снимку"
    snapshot_package_plan "$snapshot" || return 1
    if [ ${#PACKAGE_TO_REMOVE[@]} -gt 0 ]; then
        info "Пакеты, установленные rice: ${PACKAGE_TO_REMOVE[*]}"
        sudo pacman -R --noconfirm -- "${PACKAGE_TO_REMOVE[@]}" || return 1
    fi
    if [ ${#PACKAGE_TO_INSTALL[@]} -gt 0 ]; then
        info "Пакеты, удалённые rice: ${PACKAGE_TO_INSTALL[*]}"
        sudo pacman -S --needed --noconfirm -- "${PACKAGE_TO_INSTALL[@]}" || return 1
    fi
    [ ${#PACKAGE_TO_DEPS[@]} -eq 0 ] || sudo pacman -D --asdeps -- "${PACKAGE_TO_DEPS[@]}" >/dev/null || return 1
    [ ${#PACKAGE_TO_EXPLICIT[@]} -eq 0 ] \
        || sudo pacman -D --asexplicit -- "${PACKAGE_TO_EXPLICIT[@]}" >/dev/null || return 1
    return 0
}
