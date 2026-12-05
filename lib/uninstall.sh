# rice uninstall: restore a verified point, then remove the rice. Legacy backup folders stay supported.

cmd_uninstall() {
    local legacy snapshot="" package_policy=keep delete_snapshots=0 choice
    legacy=$(pre_rice_backup)
    choice=$(choose_uninstall_restore) || return 0
    case "$choice" in
        ""|cancel) return 0 ;;
        none|legacy) ;;
        clean)
            snapshot=$(baseline_snapshot)
            [ -n "$snapshot" ] || die "для полного удаления нужен снимок до установки"
            package_policy=restore
            delete_snapshots=1
            ;;
        baseline)
            snapshot=$(baseline_snapshot)
            [ -n "$snapshot" ] || die "снимок до установки не найден или повреждён"
            ;;
        *) snapshot=$choice ;;
    esac
    snapshot_verify "$snapshot" 2>/dev/null || [ -z "$snapshot" ] || die "снимок повреждён: $snapshot"

    step "Удаление hypr-rice"
    if [ -n "$snapshot" ]; then
        info "будет восстановлен снимок: $snapshot"
        if [ "$choice" != clean ]; then
            package_policy=$(choose_package_policy)
            [ "$package_policy" != cancel ] || return 0
        fi
    elif [ "$choice" = legacy ] && [ -n "$legacy" ]; then
        info "будет возвращён старый бэкап: $legacy"
    else
        info "файлы райса удалятся, прежние настройки восстанавливаться не будут"
    fi
    case "$package_policy" in keep|restore|remind) ;; *) die "неизвестный режим пакетов: $package_policy" ;; esac
    ask "Удалить hypr-rice?" n || return 0
    need_sudo

    snapshot_create pre-uninstall || die "не удался страховочный снимок; ничего не удалено"
    local safety=$SNAPSHOT_CREATED
    cancel_package_reminder
    info "страховочный снимок текущего состояния: $safety"
    load_apps
    undo_program_steps
    teardown_system
    remove_installed_home_files

    unset_claude_statusline
    cd "$HOME"
    rm -f "$MARKER" "$HOME/.local/bin/rice" "$HOME/.local/share/applications/hypr-rice-manager.desktop" \
          "$HOME/.config/hypr-rice/install.conf" "$MANIFEST"
    if [ -n "$snapshot" ]; then
        snapshot_restore "$snapshot" "$safety" || die "восстановление прервано; снимки сохранены, удаление можно повторить"
        ok "возвращено из $snapshot"
    else
        restore_merged_files
        [ "$choice" = none ] || restore_legacy_backup "$legacy"
    fi

    case "$package_policy" in
        restore)
            snapshot_restore_packages "$snapshot" || die "пакеты не восстановлены; снимки сохранены"
            ok "пакеты возвращены к состоянию выбранного снимка"
            ;;
        remind) schedule_package_reminder "$snapshot" || warn "не удалось назначить напоминание о пакетах" ;;
        *) info "Пакеты остались; удалить их: sudo pacman -R <пакеты>" ;;
    esac
    if [ "$delete_snapshots" = 1 ]; then
        rm -rf -- "$HOME/.config/hypr-rice" "$HOME/.cache/hypr-rice" "$HOME/.local/share/hypr-rice"
        remove_legacy_backups
        ok "файлы, настройки и снимки rice удалены полностью"
    else
        info "Снимки и страховочная копия остались: $SNAPSHOT_STORE"
    fi
}

choose_uninstall_restore() {
    local baseline=${1:-$(baseline_snapshot)} snapshot name kind
    if [ -n "${RICE_ASSUME:-}" ]; then
        if [ -n "${RICE_RESTORE_POINT:-}" ]; then
            printf '%s\n' "$RICE_RESTORE_POINT"
        elif [ -n "$baseline" ]; then
            echo baseline
        elif [ -n "$(pre_rice_backup)" ]; then
            echo legacy
        else
            echo none
        fi
        return 0
    fi
    local options=()
    [ -z "$baseline" ] || options+=("Вернуть всё как было до установки=baseline")
    [ -z "$(pre_rice_backup)" ] || options+=("Вернуть прежние настройки из старого бэкапа=legacy")
    while IFS= read -r snapshot; do
        [ "$snapshot" = "$baseline" ] && continue
        snapshot_verify "$snapshot" 2>/dev/null || continue
        name=${snapshot##*/}
        kind=$(sed -n 's/^kind=//p' "$snapshot/meta")
        options+=("Вернуть снимок $name ($kind)=$snapshot")
    done < <(find "$SNAPSHOT_STORE" -mindepth 1 -maxdepth 1 -type d | sort)
    [ -z "$baseline" ] || options+=("Полное удаление: вернуть всё и стереть снимки=clean")
    options+=("Просто удалить файлы rice, настройки приложений не восстанавливать=none" "Отмена=cancel")
    choose_one "Что вернуть перед удалением?" "${options[@]}"
}

choose_package_policy() {
    if [ -n "${RICE_ASSUME:-}" ]; then
        printf '%s\n' "${RICE_PACKAGE_POLICY:-keep}"
        return 0
    fi
    choose_one "Что сделать с пакетами, которые менял rice?" \
        "Оставить=keep" "Вернуть как в выбранном снимке=restore" \
        "Оставить и напомнить через 7 дней=remind" "Отмена=cancel"
}

cancel_package_reminder() {
    systemctl --user disable --now rice-package-reminder.timer >/dev/null 2>&1 || true
    rm -f "$HOME/.config/systemd/user/rice-package-reminder.service" \
        "$HOME/.config/systemd/user/rice-package-reminder.timer"
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    rm -rf -- "$HOME/.local/share/hypr-rice-package-reminder"
}

schedule_package_reminder() {
    local snapshot=$1 days=${RICE_REMIND_DAYS:-7} fire_at
    local reminder="$HOME/.local/share/hypr-rice-package-reminder"
    local units="$HOME/.config/systemd/user"
    [[ "$days" =~ ^[1-9][0-9]*$ ]] || die "RICE_REMIND_DAYS должен быть положительным числом дней"
    snapshot_package_plan "$snapshot" || return 1
    if [ ${#PACKAGE_TO_REMOVE[@]} -eq 0 ] && [ ${#PACKAGE_TO_INSTALL[@]} -eq 0 ] \
        && [ ${#PACKAGE_TO_DEPS[@]} -eq 0 ] && [ ${#PACKAGE_TO_EXPLICIT[@]} -eq 0 ]; then
        return 0
    fi
    fire_at=$(date -d "+$days days" '+%Y-%m-%d %H:%M:%S') || return 1
    mkdir -p "$reminder" "$units"
    chmod 700 "$reminder"
    printf '%s\n' "${PACKAGE_TO_REMOVE[@]}" > "$reminder/remove"
    printf '%s\n' "${PACKAGE_TO_INSTALL[@]}" > "$reminder/install"
    printf '%s\n' "${PACKAGE_TO_DEPS[@]}" > "$reminder/as-deps"
    printf '%s\n' "${PACKAGE_TO_EXPLICIT[@]}" > "$reminder/as-explicit"
    install -m755 "$SRC/system/rice-package-reminder" "$reminder/remind"
    write_package_reminder_units "$units" "$fire_at"
    systemctl --user daemon-reload >/dev/null 2>&1 || return 1
    systemctl --user enable --now rice-package-reminder.timer >/dev/null 2>&1
}

write_package_reminder_units() {
    local units=$1 fire_at=$2
    cat > "$units/rice-package-reminder.service" <<'EOF'
[Unit]
Description=Напоминание о пакетах hypr-rice

[Service]
Type=oneshot
ExecStart=%h/.local/share/hypr-rice-package-reminder/remind
EOF
    cat > "$units/rice-package-reminder.timer" <<EOF
[Unit]
Description=Напоминание о пакетах hypr-rice

[Timer]
OnCalendar=$fire_at
Persistent=true

[Install]
WantedBy=timers.target
EOF
}

remove_legacy_backups() {
    find "$HOME" -maxdepth 1 -name '.rice-backup-*' -exec rm -rf -- {} +
}

remove_installed_home_files() {
    local f
    while IFS= read -r f; do rm -f "$HOME/$f"; done < <(installed_rice_files)
    while read -r _ f; do rm -f "$HOME/$f"; done < "$SRC/packages/release.sha256"
}

restore_legacy_backup() {
    local backup=$1 f target
    [ -n "$backup" ] || return 0
    for f in "$backup"/*; do
        [ -e "$f" ] || continue
        case "$(basename "$f")" in
            home) (cd "$backup/home" && tar -cf - .) | tar -C "$HOME" -xf - ;;
            hypr) mkdir -p "$HOME/.config/hypr" && cp -a "$f/." "$HOME/.config/hypr/" ;;
            *)
                target="$HOME/.config/$(basename "$f")"
                if [ -d "$f" ] && [ ! -L "$f" ]; then
                    mkdir -p "$target" && cp -a "$f/." "$target/"
                elif [ ! -e "$target" ]; then
                    mv "$f" "$target"
                fi
                ;;
        esac
    done
    ok "возвращено из $backup"
}

# The backup taken when the rice was first installed, or nothing if it replaced no other configs.
# Installs from before install.conf kept it get the oldest backup that is not one of the rice
# itself (older versions also backed the rice up on every update; those have the install marker).
pre_rice_backup() {
    local backup
    backup=$(install_setting backup)
    if [ -n "$backup" ]; then
        [ -d "$backup" ] && echo "$backup"
        return 0
    fi
    while IFS= read -r backup; do
        [ -e "$backup/hypr/.rice-installed" ] || { echo "$backup"; return 0; }
    done < <(find "$HOME" -maxdepth 1 -name '.rice-backup-*' | sort)
}

# The setup steps of installed programs and the game optimisations change the system (zram, earlyoom,
# the .exe rule in the kernel, AntiDPI, NTSync); without the rice nothing would manage them.
undo_program_steps() {
    local id tok
    for id in "${APP_IDS[@]}"; do
        app_packages_installed "$id" || continue
        for tok in ${APP_SRC[$id]}; do
            [[ $tok == hook:* ]] || continue
            run_unhook "${tok#hook:}" || warn "не отменился шаг ${tok#hook:}"
        done
    done
    # linux-zen stays: it may be the kernel running now.
    for id in gamemode ntsync tearing; do
        if tuning_on "$id"; then "tuning_${id}_off" || warn "не выключилось: $id"; fi
    done
}
