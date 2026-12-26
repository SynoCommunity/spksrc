
# Radarr service setup
RADARR="${SYNOPKG_PKGDEST}/share/Radarr/bin/Radarr"
RADARR_SERVICE="${SYNOPKG_PKGDEST}/bin/radarr-service"

# Radarr uses custom Config and PID directories
HOME_DIR="${SYNOPKG_PKGVAR}"
CONFIG_DIR="${HOME_DIR}/.config"
RADARR_CONFIG_DIR="${CONFIG_DIR}/Radarr"
PID_FILE="${HOME_DIR}/radarr-service.pid"

# Legacy placement used before the config was moved to @appdata.
LEGACY_CONFIG_DIR="${SYNOPKG_PKGDEST}/var/.config"

SVC_BACKGROUND=y
SVC_WAIT_TIMEOUT=90

SERVICE_COMMAND="${RADARR_SERVICE} ${HOME_DIR} ${RADARR} ${RADARR_CONFIG_DIR} ${PID_FILE} ${SVC_WAIT_TIMEOUT}"

service_postinst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        # Make Radarr do an update check on start to avoid a possible Radarr
        # downgrade when the synocommunity package is updated.
        echo "Set update required"
        touch "${RADARR_CONFIG_DIR}/update_required" 2>&1
    fi
}

service_preupgrade ()
{
    # Ensure the config is in the @appdata folder.
    if [ -d "${LEGACY_CONFIG_DIR}" ]; then
        if [ "$(realpath "${LEGACY_CONFIG_DIR}")" != "$(realpath "${CONFIG_DIR}")" ]; then
            echo "Move ${LEGACY_CONFIG_DIR} to ${CONFIG_DIR}"
            mv "${LEGACY_CONFIG_DIR}" "${CONFIG_DIR}" 2>&1
        fi
    fi

    # Preserve the Radarr distribution; package updates must not replace the
    # version managed by Radarr's internal updater.
    backup_dir="${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup"
    [ -d "${backup_dir}" ] && rm -rf "${backup_dir}"
    echo "Backup existing distribution to ${backup_dir}"
    mkdir -p "${backup_dir}" 2>&1
    if ! rsync -aX "${SYNOPKG_PKGDEST}/share" "${backup_dir}/" 2>&1; then
        echo "Failed to backup existing Radarr distribution; keeping packaged distribution"
        rm -rf "${backup_dir}" 2>&1
    fi
}

service_restore ()
{
    # Restore the Radarr distribution before the generic DSM6->DSM7 var
    # migration copies the temporary upgrade folder into @appdata.
    backup_dir="${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup"
    current_bin="${SYNOPKG_PKGDEST}/share/Radarr/bin"
    restore_bin="${SYNOPKG_PKGDEST}/share/Radarr/bin.restore"
    old_bin="${SYNOPKG_PKGDEST}/share/Radarr/bin.old"

    rm -rf "${restore_bin}" "${old_bin}" 2>&1
    if [ ! -d "${backup_dir}/share/Radarr/bin" ]; then
        rm -rf "${backup_dir}" 2>&1
        return 0
    fi

    echo "Restore previous distribution from ${backup_dir}"
    mkdir -p "${restore_bin}" 2>&1
    if ! rsync -aX "${backup_dir}/share/Radarr/bin/" "${restore_bin}/" 2>&1; then
        echo "Failed to copy previous Radarr distribution; keeping packaged distribution"
        rm -rf "${restore_bin}" "${backup_dir}" 2>&1
        return 1
    fi

    if [ -d "${current_bin}" ] && ! mv "${current_bin}" "${old_bin}" 2>&1; then
        echo "Failed to stage packaged Radarr distribution; keeping packaged distribution"
        rm -rf "${restore_bin}" "${backup_dir}" 2>&1
        return 1
    fi
    if ! mv "${restore_bin}" "${current_bin}" 2>&1; then
        echo "Failed to restore previous Radarr distribution; keeping packaged distribution"
        rm -rf "${current_bin}" 2>&1
        [ -d "${old_bin}" ] && mv "${old_bin}" "${current_bin}" 2>&1
        rm -rf "${restore_bin}" "${backup_dir}" 2>&1
        return 1
    fi
    rm -rf "${old_bin}" "${backup_dir}" 2>&1
}

service_postupgrade ()
{
    # Clean up the copy of the backup folder created by earlier packages.
    if [ -d "${SYNOPKG_PKGVAR}/backup/share/Radarr" ]; then
        echo "Remove stale distribution backup from ${SYNOPKG_PKGVAR}/backup"
        rm -rf "${SYNOPKG_PKGVAR}/backup" 2>&1
    fi
}
