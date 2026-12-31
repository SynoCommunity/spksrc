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
        mv -n "$LEGACY_CFG" "$CFG_FILE"
    elif [ "$SYNOPKG_PKG_STATUS" = "INSTALL" ]; then
        IP=$(ip route get 1 | awk '{print $(NF);exit}')
        local tmp
        tmp=$(mktemp "${CFG_FILE}.XXXXXX") || return 1
        sed -e "s|@share_path@|${SHARE_PATH}|g" \
            -e "s|@appdata_path@|${SYNOPKG_PKGVAR}|g" \
            -e "s|@ip_address@|${IP:-localhost}|g" \
            -e "s|@service_port@|${SERVICE_PORT}|g" \
            "${SYNOPKG_PKGDEST}/share/app.ini" > "$tmp" && mv -n "$tmp" "$CFG_FILE"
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
    if [ "$(readlink "$bin/data")" = "$SYNOPKG_PKGVAR/data" ]; then
        rsync -a --exclude=/gitea --exclude=/data "$bin/" "$saved/" || exit 1
    else
        rsync -a --exclude=/gitea "$bin/" "$saved/" || exit 1
    fi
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
                echo "Retained conflicting $file in ${backup##*/}"
            fi
        done
    fi
    # DSM 6 restores only the var subdirectory of the temporary folder.
    if [ "$SYNOPKG_DSM_VERSION_MAJOR" -lt 7 ] && [ -n "$TMP_DIR" ] && [ -d "$saved" ]; then
        mv "$saved" "$TMP_DIR/" || return 1
    fi
}

service_postupgrade ()
{
    local saved="${SYNOPKG_PKGVAR}/.gitea-bin" work="${SYNOPKG_PKGVAR}"
    gitea_config || return 1
    if [ -d "$saved" ] && [ ! -L "$saved" ] && [ -f "$CFG_FILE" ]; then
        # A configured WORK_PATH still wins over the new linker default.
        if grep -qi '^[[:space:]]*WORK_PATH[[:space:]]*=[[:space:]]*[^[:space:]]' "$CFG_FILE"; then
            work="${SYNOPKG_PKGDEST}/bin"
        fi
        # Leave conflicting files in the backup, including any old CLI app.ini.
        local item
        for item in "$saved"/* "$saved"/.[!.]* "$saved"/..?*; do
            [ -e "$item" ] || [ -L "$item" ] || continue
            rsync -a --ignore-existing --remove-source-files "$item" "$work/" || return 1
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
