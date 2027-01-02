GITEA="${SYNOPKG_PKGDEST}/bin/gitea"
CFG_FILE="${SYNOPKG_PKGVAR}/custom/conf/app.ini"
LEGACY_CFG="${SYNOPKG_PKGVAR}/conf.ini"
PATH="/var/packages/git/target/bin:${PATH}"

if [ "$SYNOPKG_DSM_VERSION_MAJOR" -lt 7 ]; then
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
    for _gitea_dir in "$SYNOPKG_PKGVAR/custom" "${CFG_FILE%/*}"; do
        if [ ! -d "$_gitea_dir" ]; then
            mkdir "$_gitea_dir" || return 1
            if [ "$SYNOPKG_DSM_VERSION_MAJOR" -lt 7 ] && [ -n "${EFF_USER:-}" ]; then
                chown "$EFF_USER" "$_gitea_dir" || return 1
            fi
        fi
    done
    if [ -L "$LEGACY_CFG" ]; then
        # Moving a relative symlink would change its target.
        ln -s ../../conf.ini "$CFG_FILE"
    elif [ -f "$LEGACY_CFG" ]; then
        chmod 600 "$LEGACY_CFG" && mv -n "$LEGACY_CFG" "$CFG_FILE"
    elif [ "$SYNOPKG_PKG_STATUS" = "INSTALL" ]; then
        _gitea_ip=$(ip route get 1 | awk '{print $(NF);exit}')
        _gitea_tmp=$(mktemp "${CFG_FILE}.XXXXXX") || return 1
        if ! sed -e "s|@share_path@|${SHARE_PATH}|g" \
            -e "s|@appdata_path@|${SYNOPKG_PKGVAR}|g" \
            -e "s|@ip_address@|${_gitea_ip:-localhost}|g" \
            -e "s|@service_port@|${SERVICE_PORT}|g" \
            "${SYNOPKG_PKGDEST}/share/app.ini" > "$_gitea_tmp" ||
           ! mv -n "$_gitea_tmp" "$CFG_FILE" || [ -e "$_gitea_tmp" ]; then
            rm -f "$_gitea_tmp"
            return 1
        fi
    fi
}

service_postinst ()
{
    if [ "$SYNOPKG_PKG_STATUS" = "INSTALL" ]; then
        gitea_config
        gitea_migrate_work_path
    fi
}

# The old default work directory is removed during package replacement.
# Stage its contents before the framework moves DSM 6 var out of the way.
validate_preupgrade ()
{
    _gitea_bin="${SYNOPKG_PKGDEST}/bin"
    _gitea_saved="${SYNOPKG_TEMP_UPGRADE_FOLDER}/.gitea-bin"
    # Do not let a previous backup be merged into the new package.
    if [ -e "$SYNOPKG_PKGVAR/.gitea-bin" ] || [ -L "$SYNOPKG_PKGVAR/.gitea-bin" ]; then
        echo "Check the previous Gitea backup in $SYNOPKG_PKGVAR/.gitea-bin before upgrading."
        exit 1
    fi
    if [ -z "$(find "$_gitea_bin" -mindepth 1 -maxdepth 1 ! -name gitea -print -quit)" ]; then
        return 0
    fi
    [ -n "$SYNOPKG_TEMP_UPGRADE_FOLDER" ] || exit 1
    mkdir -p "$SYNOPKG_TEMP_UPGRADE_FOLDER" || exit 1
    mkdir "$_gitea_saved" || exit 1
    rsync -a --exclude=/gitea "$_gitea_bin/" "$_gitea_saved/" || exit 1
}

service_restore ()
{
    _gitea_saved="${SYNOPKG_TEMP_UPGRADE_FOLDER}/.gitea-bin"
    # If both trees contain a config, keep the incoming copy separately
    # before the framework's unconditional cp/rsync.
    if [ -n "$TMP_DIR" ]; then
        for _gitea_file in custom/conf/app.ini conf.ini; do
            _gitea_incoming="${TMP_DIR}/${_gitea_file}"
            if { [ -f "$_gitea_incoming" ] || [ -L "$_gitea_incoming" ]; } &&
               { [ -e "$SYNOPKG_PKGVAR/$_gitea_file" ] || [ -L "$SYNOPKG_PKGVAR/$_gitea_file" ]; }; then
                _gitea_backup=$(mktemp -d "$TMP_DIR/gitea-restore.XXXXXX") || return 1
                mv "$_gitea_incoming" "$_gitea_backup/" || return 1
                echo "Retained conflicting $_gitea_file in $SYNOPKG_PKGVAR/${_gitea_backup##*/}"
            fi
        done
    fi
    # DSM 6 restores only the var subdirectory of the temporary folder.
    if [ "$SYNOPKG_DSM_VERSION_MAJOR" -lt 7 ] && [ -n "$TMP_DIR" ] && [ -d "$_gitea_saved" ]; then
        mv "$_gitea_saved" "$TMP_DIR/" || return 1
    fi
}

# Only the old executable-directory default in the unnamed INI section
# belongs to the package. Never replace a user-managed symlink.
gitea_migrate_work_path ()
{
    [ -f "$CFG_FILE" ] && [ ! -L "$CFG_FILE" ] || return 0
    _gitea_line=$(awk -v old="$SYNOPKG_PKGDEST/bin" '
        /^[[:space:]]*\[/ { exit }
        /^[[:space:]]*WORK_PATH[[:space:]]*=/ {
            sub(/^[^=]*=[[:space:]]*/, "")
            sub(/[[:space:]]+$/, "")
            line = ($0 == old ? NR : 0)
        }
        END { if (line) print line }
    ' "$CFG_FILE") || return 1
    [ -n "$_gitea_line" ] || return 0
    _gitea_tmp=$(mktemp "${CFG_FILE}.XXXXXX") || return 1
    # Retain the service account and group even when DSM runs us as root.
    if ! cp -p "$CFG_FILE" "$_gitea_tmp" || ! chmod 600 "$_gitea_tmp" ||
       ! sed "${_gitea_line}s|=.*|= /var/packages/gitea/var|" "$CFG_FILE" > "$_gitea_tmp" ||
       ! mv -f "$_gitea_tmp" "$CFG_FILE"; then
        rm -f "$_gitea_tmp"
        return 1
    fi
}

service_postupgrade ()
{
    _gitea_saved="${SYNOPKG_PKGVAR}/.gitea-bin"
    gitea_config || return 1
    gitea_migrate_work_path || return 1
    if [ -d "$_gitea_saved" ] && [ ! -L "$_gitea_saved" ] && [ -f "$CFG_FILE" ]; then
        # Leave conflicting files in the backup, including any old CLI app.ini.
        for _gitea_item in "$_gitea_saved"/* "$_gitea_saved"/.[!.]* "$_gitea_saved"/..?*; do
            [ -e "$_gitea_item" ] || [ -L "$_gitea_item" ] || continue
            _gitea_old="$SYNOPKG_PKGDEST/bin/${_gitea_item##*/}"
            _gitea_target="$SYNOPKG_PKGVAR/${_gitea_item##*/}"
            # Keep absolute paths into the former work tree usable. On a
            # later upgrade restore the compatibility link only in bin.
            if [ -L "$_gitea_item" ] && [ "$(readlink "$_gitea_item")" = "$_gitea_target" ]; then
                mv -n "$_gitea_item" "$_gitea_old" || return 1
                continue
            fi
            rsync -a --ignore-existing --remove-source-files "$_gitea_item" "$SYNOPKG_PKGVAR/" || return 1
            if [ -e "$_gitea_target" ] && [ ! -e "$_gitea_old" ] && [ ! -L "$_gitea_old" ] &&
               grep -Fq "$_gitea_old" "$CFG_FILE"; then
                ln -s "$_gitea_target" "$_gitea_old" || return 1
            fi
        done
        find "$_gitea_saved" -depth -type d -empty -delete
        if [ -d "$_gitea_saved" ]; then
            _gitea_backup=$(mktemp -d "$SYNOPKG_PKGVAR/gitea-restore.XXXXXX") || return 1
            mv "$_gitea_saved" "$_gitea_backup/bin" || return 1
            echo "Retained conflicting files in $_gitea_backup/bin"
        fi
    fi
    # Keep absolute references to the former default valid without editing app.ini.
    _gitea_data="$SYNOPKG_PKGDEST/bin/data"
    if [ -f "$CFG_FILE" ] && grep -Fq "$_gitea_data" "$CFG_FILE" &&
       [ -d "$SYNOPKG_PKGVAR/data" ] && [ ! -e "$_gitea_data" ] && [ ! -L "$_gitea_data" ]; then
        ln -s "$SYNOPKG_PKGVAR/data" "$_gitea_data" || return 1
    fi
}

service_prestart ()
{
    if [ ! -f "$CFG_FILE" ] || [ ! -s "$CFG_FILE" ]; then
        echo "Missing or empty Gitea configuration: $CFG_FILE"
        exit 1
    fi
}
