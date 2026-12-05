# Restore points: complete file restoration, missing paths, integrity checks and package history.

test_snapshot_restores_quickshell_browser_and_absent_files() {
    load_rice
    local quickshell="$HOME/.config/quickshell/shell.qml"
    local chrome="$HOME/.mozilla/firefox/person/chrome"
    local settings="$HOME/.config/Code - OSS/User/settings.json"
    mkdir -p "$(dirname "$quickshell")" "$chrome"
    touch "$HOME/.mozilla/firefox/person/prefs.js"
    echo old-shell > "$quickshell"
    echo old-css > "$chrome/userChrome.css"

    snapshot_create baseline
    local baseline=$SNAPSHOT_CREATED
    mkdir -p "$HOME/.config/Code - OSS/User"
    echo rice-shell > "$quickshell"
    echo rice-css > "$chrome/userChrome.css"
    echo rice-theme > "$chrome/hypr-rice.css"
    echo rice-settings > "$settings"
    snapshot_create pre-uninstall
    local safety=$SNAPSHOT_CREATED

    snapshot_restore "$baseline"
    [ "$(cat "$quickshell")" = old-shell ] || fail "Quickshell не восстановлен"
    [ "$(cat "$chrome/userChrome.css")" = old-css ] || fail "userChrome.css не восстановлен"
    [ ! -e "$chrome/hypr-rice.css" ] || fail "созданный райсом CSS остался"
    [ ! -e "$settings" ] || fail "созданный райсом settings.json остался"
    snapshot_verify "$safety" || fail "страховочный снимок повреждён"
}

test_snapshot_refuses_a_changed_archive() {
    load_rice
    mkdir -p "$HOME/.config/quickshell"
    echo old > "$HOME/.config/quickshell/shell.qml"
    snapshot_create baseline
    echo corrupt >> "$SNAPSHOT_CREATED/home.tar.gz"
    ! snapshot_verify "$SNAPSHOT_CREATED" || fail "повреждённый архив принят"
}

test_daily_snapshot_needs_no_system_files() {
    load_rice
    mkdir -p "$HOME/.config/hypr-rice"
    echo mine > "$HOME/.config/hypr-rice/settings"
    snapshot_create daily today
    [ -f "$SNAPSHOT_CREATED/home.tar.gz" ] || fail "нет пользовательского архива"
    [ ! -e "$SNAPSHOT_CREATED/system.tar.gz" ] || fail "ежедневный снимок потребовал системные файлы"
    echo changed > "$HOME/.config/hypr-rice/settings"
    snapshot_restore "$SNAPSHOT_CREATED"
    [ "$(cat "$HOME/.config/hypr-rice/settings")" = mine ] || fail "ежедневный снимок не восстановлен"
}

test_first_install_creates_an_immutable_baseline() {
    load_rice
    mkdir -p "$HOME/.config/quickshell"
    echo old > "$HOME/.config/quickshell/shell.qml"
    inspect_existing_desktop >/dev/null
    prepare_baseline_snapshot >/dev/null
    [ "$BASELINE_SNAPSHOT" = "$SNAPSHOT_STORE/baseline" ] || fail "базовый снимок не создан"
    snapshot_verify "$BASELINE_SNAPSHOT" || fail "базовый снимок неполон"
    mkdir -p "$HOME/.config/hypr"
    record_install
    grep -qx "snapshot=$BASELINE_SNAPSHOT" "$HOME/.config/hypr-rice/install.conf" \
        || fail "снимок не записан в install.conf"
    local stored=$BASELINE_SNAPSHOT
    prepare_baseline_snapshot >/dev/null
    [ "$BASELINE_SNAPSHOT" = "$stored" ] || fail "повторная подготовка заменила базовый снимок"
}

test_package_journal_records_both_directions() {
    load_rice
    export PACKAGES="$HOME/packages"
    pacman() { [ "$1" = -Qq ] && cat "$PACKAGES"; }
    printf 'old\n' > "$PACKAGES"
    mkdir -p "$HOME/before"
    snapshot_packages "$HOME/before"
    printf 'old\nnew\n' > "$PACKAGES"
    journal_packages_from "$HOME/before/packages.all"
    grep -qx $'installed\tnew' "$PACKAGE_JOURNAL" || fail "не записан установленный пакет"
    printf 'new\n' > "$PACKAGES"
    journal_packages_from "$HOME/before/packages.all"
    grep -qx $'removed\told' "$PACKAGE_JOURNAL" || fail "не записан удалённый пакет"
}


test_uninstall_restores_the_new_baseline_end_to_end() {
    load_rice
    local chrome="$HOME/.mozilla/firefox/person/chrome"
    local settings="$HOME/.config/Code - OSS/User/settings.json"
    mkdir -p "$HOME/.config/quickshell" "$chrome" "$(dirname "$settings")"
    touch "$HOME/.mozilla/firefox/person/prefs.js"
    echo old-shell > "$HOME/.config/quickshell/shell.qml"
    echo old-css > "$chrome/userChrome.css"
    echo '{"editor.fontSize": 17}' > "$settings"
    cp "$settings" "$HOME/code-before.json"

    inspect_existing_desktop >/dev/null
    prepare_baseline_snapshot >/dev/null
    copy_rice_files >/dev/null
    record_install
    echo '@import "hypr-rice.css";' > "$chrome/userChrome.css"
    echo rice > "$chrome/hypr-rice.css"
    echo '{"workbench.colorTheme":"Hypr claude"}' > "$settings"

    RICE_PACKAGE_POLICY=keep cmd_uninstall >/dev/null
    [ "$(cat "$HOME/.config/quickshell/shell.qml")" = old-shell ] || fail "Quickshell не вернулся"
    [ "$(cat "$chrome/userChrome.css")" = old-css ] || fail "браузер не вернулся"
    [ ! -e "$chrome/hypr-rice.css" ] || fail "CSS райса остался"
    cmp -s "$HOME/code-before.json" "$settings" || fail "Code-OSS не вернулся"
    [ ! -e "$HOME/.local/bin/rice" ] || fail "менеджер остался"
    [ ! -e "$MARKER" ] || fail "маркер установки остался"
}

test_package_restore_uses_only_the_rice_journal() {
    load_rice
    export PACKAGES="$HOME/packages" EXPLICIT="$HOME/explicit"
    pacman() {
        case "$1" in
            -Qq) cat "$PACKAGES" ;;
            -Qqe) cat "$EXPLICIT" ;;
            -Q) : ;;
        esac
        return 0
    }
    printf 'gone\nold\nreason\n' > "$PACKAGES"
    printf 'old\n' > "$EXPLICIT"
    snapshot_create baseline baseline
    local baseline=$SNAPSHOT_CREATED
    printf 'new\nold\nreason\nuser-package\n' > "$PACKAGES"
    printf 'installed\tnew\nremoved\tgone\nremoved\treason\n' > "$PACKAGE_JOURNAL"
    sudo() { printf '%s\n' "$*" >> "$HOME/package-calls"; }

    snapshot_restore_packages "$baseline"
    grep -qx -- 'pacman -R --noconfirm -- new' "$HOME/package-calls" || fail "удаляются не только пакеты rice"
    grep -qx -- 'pacman -S --needed --noconfirm -- gone' "$HOME/package-calls" || fail "удалённый пакет не возвращён"
    grep -qx -- 'pacman -D --asdeps -- gone reason' "$HOME/package-calls" || fail "не возвращена причина dependency"
    ! grep -q 'user-package' "$HOME/package-calls" || fail "затронут пакет пользователя"
}


test_package_reminder_schedules_the_snapshot_plan() {
    load_rice
    export PACKAGES="$HOME/packages" EXPLICIT="$HOME/explicit"
    pacman() {
        case "$1" in
            -Qq) cat "$PACKAGES" ;;
            -Qqe) cat "$EXPLICIT" ;;
            -Q) : ;;
        esac
    }
    printf 'new\nold\nreason\n' > "$PACKAGES"
    printf 'old\n' > "$EXPLICIT"
    mkdir -p "$HOME/point" "$(dirname "$PACKAGE_JOURNAL")"
    printf 'gone\nold\nreason\n' > "$HOME/point/packages.all"
    printf 'old\n' > "$HOME/point/packages.explicit"
    printf 'installed\tnew\nremoved\tgone\nremoved\treason\nremoved\told\n' > "$PACKAGE_JOURNAL"
    systemctl() { printf '%s\n' "$*" >> "$HOME/systemctl-calls"; }

    RICE_REMIND_DAYS=3 schedule_package_reminder "$HOME/point"
    local reminder="$HOME/.local/share/hypr-rice-package-reminder"
    local expected
    expected=$(date -d '+3 days' '+%Y-%m-%d %H:%M:%S')
    grep -qxF "OnCalendar=$expected" "$HOME/.config/systemd/user/rice-package-reminder.timer" \
        || fail "неверная дата напоминания"
    [ "$(cat "$reminder/remove")" = new ] || fail "неверный список удаления"
    [ "$(cat "$reminder/install")" = gone ] || fail "неверный список установки"
    [ "$(cat "$reminder/as-deps")" = $'gone\nreason' ] || fail "неверный список зависимостей"
    [ "$(cat "$reminder/as-explicit")" = old ] || fail "неверный список explicit"
    [ -x "$reminder/remind" ] || fail "напоминание не исполняемое"
    grep -qx -- '--user enable --now rice-package-reminder.timer' "$HOME/systemctl-calls" \
        || fail "таймер не включён"

    cancel_package_reminder
    [ ! -e "$reminder" ] || fail "данные напоминания не удалены"
    [ ! -e "$HOME/.config/systemd/user/rice-package-reminder.timer" ] || fail "таймер не удалён"
    grep -qx -- '--user disable --now rice-package-reminder.timer' "$HOME/systemctl-calls" \
        || fail "таймер не выключен"
}

test_package_reminder_applies_only_the_saved_plan() {
    load_rice
    local reminder="$HOME/reminder"
    mkdir -p "$reminder" "$HOME/bin" "$HOME/.config/systemd/user"
    cp "$SRC/system/rice-package-reminder" "$reminder/remind"
    printf 'new\nuser-package\n' > "$reminder/remove"
    printf 'gone\n' > "$reminder/install"
    printf 'reason\n' > "$reminder/as-deps"
    printf 'old\n' > "$reminder/as-explicit"
    printf 'new\nreason\nold\n' > "$HOME/installed"
    cat > "$HOME/bin/pacman" <<'EOF'
#!/usr/bin/env bash
[ "$1" = -Qq ] && grep -qxF "$2" "$HOME/installed"
EOF
    cat > "$HOME/bin/pkexec" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$HOME/package-calls"
EOF
    cat > "$HOME/bin/zenity" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
    cat > "$HOME/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$HOME/systemctl-calls"
EOF
    chmod +x "$HOME/bin/"* "$reminder/remind"
    touch "$HOME/.config/systemd/user/rice-package-reminder.service" \
        "$HOME/.config/systemd/user/rice-package-reminder.timer"

    PATH="$HOME/bin:$PATH" "$reminder/remind"
    grep -qx -- 'pacman -R --noconfirm -- new' "$HOME/package-calls" || fail "удалён лишний пакет"
    grep -qx -- 'pacman -S --needed --noconfirm -- gone' "$HOME/package-calls" || fail "пакет не возвращён"
    grep -qx -- 'pacman -D --asdeps -- reason' "$HOME/package-calls" || fail "не возвращён dependency"
    grep -qx -- 'pacman -D --asexplicit -- old' "$HOME/package-calls" || fail "не возвращён explicit"
    ! grep -q user-package "$HOME/package-calls" || fail "удалён пакет, который уже не входил в план"
    [ ! -e "$reminder" ] || fail "выполненное напоминание осталось"
    [ ! -e "$HOME/.config/systemd/user/rice-package-reminder.timer" ] || fail "unit напоминания остался"
}

test_clean_uninstall_removes_only_rice_data() {
    load_rice
    pacman() {
        case "$1" in
            -Qq|-Qqe) printf 'old\n' ;;
            -Q) : ;;
        esac
    }
    mkdir -p "$HOME/.config/quickshell" "$HOME/Documents" "$HOME/Pictures/screenshots"
    echo old > "$HOME/.config/quickshell/shell.qml"
    echo mine > "$HOME/Documents/note"
    echo mine > "$HOME/Pictures/screenshots/screen.png"
    inspect_existing_desktop >/dev/null
    prepare_baseline_snapshot >/dev/null
    mkdir -p "$HOME/.config/hypr"
    record_install
    echo rice > "$HOME/.config/quickshell/shell.qml"
    mkdir -p "$HOME/.cache/hypr-rice" "$HOME/.rice-backup-old" "$HOME/.local/share/hypr-rice-package-reminder"
    echo old > "$HOME/.rice-backup-old/file"
    echo reminder > "$HOME/.local/share/hypr-rice-package-reminder/remind"

    RICE_RESTORE_POINT=clean cmd_uninstall >/dev/null
    [ "$(cat "$HOME/.config/quickshell/shell.qml")" = old ] || fail "настройки не восстановлены"
    [ ! -e "$HOME/.local/share/hypr-rice" ] || fail "снимки rice остались"
    [ ! -e "$HOME/.cache/hypr-rice" ] || fail "кэш rice остался"
    [ ! -e "$HOME/.config/hypr-rice" ] || fail "настройки rice остались"
    [ ! -e "$HOME/.rice-backup-old" ] || fail "старый бэкап rice остался"
    [ ! -e "$HOME/.local/share/hypr-rice-package-reminder" ] || fail "напоминание осталось"
    [ "$(cat "$HOME/Documents/note")" = mine ] || fail "удалены документы"
    [ "$(cat "$HOME/Pictures/screenshots/screen.png")" = mine ] || fail "удалены скриншоты"
}


test_baseline_uses_package_state_before_bootstrap_installs_git() {
    load_rice
    local bootstrap="$HOME/.cache/hypr-rice/bootstrap"
    mkdir -p "$bootstrap"
    printf 'old\n' > "$bootstrap/packages.all"
    printf 'old\n' > "$bootstrap/packages.explicit"
    printf 'old 1\n' > "$bootstrap/packages.versions"
    pacman() {
        case "$1" in
            -Qq|-Qqe) printf 'git\nold\n' ;;
            -Q) printf 'git 1\nold 1\n' ;;
        esac
    }

    snapshot_create baseline baseline
    ! grep -qx git "$SNAPSHOT_CREATED/packages.all" || fail "git попал в исходное состояние"
    journal_packages_from "$SNAPSHOT_CREATED/packages.all"
    grep -qx $'installed\tgit' "$PACKAGE_JOURNAL" || fail "git загрузчика не записан в журнал"
}


test_restore_removes_rice_files_from_profiles_created_after_baseline() {
    load_rice
    snapshot_create baseline baseline
    local baseline=$SNAPSHOT_CREATED
    local profile="$HOME/.mozilla/firefox/new-profile"
    mkdir -p "$profile/chrome"
    touch "$profile/prefs.js"
    echo rice > "$profile/chrome/userChrome.css"
    echo rice > "$profile/user.js"
    snapshot_create pre-uninstall current
    local current=$SNAPSHOT_CREATED

    snapshot_restore "$baseline" "$current"
    [ ! -e "$profile/chrome" ] || fail "тема нового профиля браузера осталась"
    [ ! -e "$profile/user.js" ] || fail "user.js нового профиля остался"
    [ -f "$profile/prefs.js" ] || fail "удалён сам профиль браузера"
}

test_uninstall_none_does_not_apply_a_legacy_backup() {
    load_rice
    local backup="$HOME/.rice-backup-old"
    mkdir -p "$backup/hypr" "$HOME/.config/hypr" "$HOME/.config/hypr-rice"
    echo old > "$backup/hypr/hyprland.lua"
    echo rice > "$HOME/.config/hypr/hyprland.lua"
    printf 'backup=%s\n' "$backup" > "$HOME/.config/hypr-rice/install.conf"

    RICE_RESTORE_POINT=none cmd_uninstall >/dev/null
    [ ! -e "$HOME/.config/hypr/hyprland.lua" ] || fail "старый бэкап применился против выбора"
    [ "$(cat "$backup/hypr/hyprland.lua")" = old ] || fail "старый бэкап повреждён"
}

test_incomplete_baseline_can_be_recreated() {
    load_rice
    mkdir -p "$SNAPSHOT_STORE/baseline"
    echo partial > "$SNAPSHOT_STORE/baseline/home.paths"
    inspect_existing_desktop >/dev/null

    prepare_baseline_snapshot >/dev/null
    snapshot_verify "$BASELINE_SNAPSHOT" || fail "незавершённый базовый снимок не пересоздан"
}
