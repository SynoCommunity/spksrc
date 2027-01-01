GITEA="${SYNOPKG_PKGDEST}/bin/gitea"
CFG_FILE="${SYNOPKG_PKGVAR}/custom/conf/app.ini"
LEGACY_CFG="${SYNOPKG_PKGVAR}/conf.ini"
PATH="/var/packages/git/target/bin:${PATH}"

if [ $SYNOPKG_DSM_VERSION_MAJOR -lt 7 ]; then
    SYNOPKG_PKGHOME="${SYNOPKG_PKGVAR}"
fi

ENV="PATH=${PATH} HOME=${SYNOPKG_PKGHOME}"

SERVICE_COMMAND="env ${ENV} ${GITEA} web --port ${SERVICE_PORT} --config ${CFG_FILE} --pid ${PID_FILE}"
SVC_BACKGROUND=y

# Keep the template out of var: DSM 6 copies the saved tree back after
# postinst, while DSM 7 normally retains var and imports DSM 6 data later.
gitea_config ()
{
    if [ -e "$CFG_FILE" ] || [ -L "$CFG_FILE" ]; then
        return 0
    fi
    # DSM 6 sets ownership before service_postupgrade runs.
    local dir
    for dir in "$SYNOPKG_PKGVAR/custom" "${CFG_FILE%/*}"; do
        if [ ! -d "$dir" ]; then
            mkdir "$dir" || return 1
            if [ "$SYNOPKG_DSM_VERSION_MAJOR" -lt 7 ] && [ -n "${EFF_USER:-}" ]; then
                chown "$EFF_USER" "$dir" || return 1
            fi
        fi
    done
    if [ -L "$LEGACY_CFG" ]; then
        # Moving a relative symlink would change its target.
        ln -s ../../conf.ini "$CFG_FILE"
    elif [ -f "$LEGACY_CFG" ]; then
        chmod 600 "$LEGACY_CFG" && mv -n "$LEGACY_CFG" "$CFG_FILE"
    elif [ "$SYNOPKG_PKG_STATUS" = "INSTALL" ]; then
        IP=$(ip route get 1 | awk '{print $(NF);exit}')
        local tmp
        tmp=$(mktemp "${CFG_FILE}.XXXXXX") || return 1
        if ! sed -e "s|@share_path@|${SHARE_PATH}|g" \
            -e "s|@appdata_path@|${SYNOPKG_PKGVAR}|g" \
            -e "s|@ip_address@|${IP:-localhost}|g" \
            -e "s|@service_port@|${SERVICE_PORT}|g" \
            "${SYNOPKG_PKGDEST}/share/app.ini" > "$tmp" ||
           ! mv -n "$tmp" "$CFG_FILE" || [ -e "$tmp" ]; then
            rm -f "$tmp"
            return 1
        fi
    fi
}

service_postinst ()
{
    if [ "$SYNOPKG_PKG_STATUS" = "INSTALL" ]; then
        gitea_config
    fi
}

# The old default work directory is removed during package replacement.
# Stage its contents before the framework moves DSM 6 var out of the way.
validate_preupgrade ()
{
    local bin="${SYNOPKG_PKGDEST}/bin" saved="${SYNOPKG_TEMP_UPGRADE_FOLDER}/.gitea-bin"
    # Do not let a previous backup be merged into the new package.
    if [ -e "$SYNOPKG_PKGVAR/.gitea-bin" ] || [ -L "$SYNOPKG_PKGVAR/.gitea-bin" ]; then
        echo "Check the previous Gitea backup in $SYNOPKG_PKGVAR/.gitea-bin before upgrading."
        exit 1
    fi
    if [ -z "$(find "$bin" -mindepth 1 -maxdepth 1 ! -name gitea -print -quit)" ]; then
        return 0
    fi
    [ -n "$SYNOPKG_TEMP_UPGRADE_FOLDER" ] || exit 1
    mkdir -p "$SYNOPKG_TEMP_UPGRADE_FOLDER" || exit 1
    mkdir "$saved" || exit 1
    rsync -a --exclude=/gitea "$bin/" "$saved/" || exit 1
}

service_restore ()
{
    local file incoming backup saved="${SYNOPKG_TEMP_UPGRADE_FOLDER}/.gitea-bin"
    # If both trees contain a config, keep the incoming copy separately
    # before the framework's unconditional cp/rsync.
    if [ -n "$TMP_DIR" ]; then
        for file in custom/conf/app.ini conf.ini; do
            incoming="${TMP_DIR}/${file}"
            if { [ -f "$incoming" ] || [ -L "$incoming" ]; } &&
               { [ -e "$SYNOPKG_PKGVAR/$file" ] || [ -L "$SYNOPKG_PKGVAR/$file" ]; }; then
                backup=$(mktemp -d "$TMP_DIR/gitea-restore.XXXXXX") || return 1
                mv "$incoming" "$backup/" || return 1
                echo "Retained conflicting $file in $SYNOPKG_PKGVAR/${backup##*/}"
            fi
        done
    fi
    # DSM 6 restores only the var subdirectory of the temporary folder.
    if [ "$SYNOPKG_DSM_VERSION_MAJOR" -lt 7 ] && [ -n "$TMP_DIR" ] && [ -d "$saved" ]; then
        mv "$saved" "$TMP_DIR/" || return 1
    fi
}

# Only the old executable-directory default in the unnamed INI section
# belongs to the package. Never replace a user-managed symlink.
gitea_migrate_work_path ()
{
    local line tmp
    [ -f "$CFG_FILE" ] && [ ! -L "$CFG_FILE" ] || return 0
    line=$(awk -v old="$SYNOPKG_PKGDEST/bin" '
        /^[[:space:]]*\[/ { exit }
        /^[[:space:]]*WORK_PATH[[:space:]]*=/ {
            sub(/^[^=]*=[[:space:]]*/, "")
            sub(/[[:space:]]+$/, "")
            line = ($0 == old ? NR : 0)
        }
        END { if (line) print line }
    ' "$CFG_FILE") || return 1
    [ -n "$line" ] || return 0
    tmp=$(mktemp "${CFG_FILE}.XXXXXX") || return 1
    # Retain the service account and group even when DSM runs us as root.
    if ! cp -p "$CFG_FILE" "$tmp" || ! chmod 600 "$tmp" ||
       ! sed "${line}s|=.*|= /var/packages/gitea/var|" "$CFG_FILE" > "$tmp" ||
       ! mv -f "$tmp" "$CFG_FILE"; then
        rm -f "$tmp"
        return 1
    fi
}

service_postupgrade ()
{
    local saved="${SYNOPKG_PKGVAR}/.gitea-bin"
    gitea_config || return 1
    gitea_migrate_work_path || return 1
    if [ -d "$saved" ] && [ ! -L "$saved" ] && [ -f "$CFG_FILE" ]; then
        # Leave conflicting files in the backup, including any old CLI app.ini.
        local item old target
        for item in "$saved"/* "$saved"/.[!.]* "$saved"/..?*; do
            [ -e "$item" ] || [ -L "$item" ] || continue
            old="$SYNOPKG_PKGDEST/bin/${item##*/}"
            target="$SYNOPKG_PKGVAR/${item##*/}"
            # Keep absolute paths into the former work tree usable. On a
            # later upgrade restore the compatibility link only in bin.
            if [ -L "$item" ] && [ "$(readlink "$item")" = "$target" ]; then
                mv -n "$item" "$old" || return 1
                continue
            fi
            rsync -a --ignore-existing --remove-source-files "$item" "$SYNOPKG_PKGVAR/" || return 1
            if [ -e "$target" ] && [ ! -e "$old" ] && [ ! -L "$old" ] &&
               grep -Fq "$old" "$CFG_FILE"; then
                ln -s "$target" "$old" || return 1
            fi
        done
        find "$saved" -depth -type d -empty -delete
        if [ -d "$saved" ]; then
            local backup
            backup=$(mktemp -d "$SYNOPKG_PKGVAR/gitea-restore.XXXXXX") || return 1
            mv "$saved" "$backup/bin" || return 1
            echo "Retained conflicting files in $backup/bin"
        fi
    fi
    # Keep absolute references to the former default valid without editing app.ini.
    local data="$SYNOPKG_PKGDEST/bin/data"
    if [ -f "$CFG_FILE" ] && grep -Fq "$data" "$CFG_FILE" &&
       [ -d "$SYNOPKG_PKGVAR/data" ] && [ ! -e "$data" ] && [ ! -L "$data" ]; then
        ln -s "$SYNOPKG_PKGVAR/data" "$data" || return 1
    fi
}

service_prestart ()
{
    if [ ! -f "$CFG_FILE" ] || [ ! -s "$CFG_FILE" ]; then
        echo "Missing or empty Gitea configuration: $CFG_FILE"
        exit 1
    fi
}
