
# Prowlarr service setup
PROWLARR="${SYNOPKG_PKGDEST}/share/Prowlarr/bin/Prowlarr"
PROWLARR_SERVICE="${SYNOPKG_PKGDEST}/bin/prowlarr-service"

# Prowlarr uses custom Config and PID directories
HOME_DIR="${SYNOPKG_PKGVAR}"
CONFIG_DIR="${HOME_DIR}/.config"
PROWLARR_CONFIG_DIR="${CONFIG_DIR}/Prowlarr"
PID_FILE="${HOME_DIR}/prowlarr-service.pid"

SVC_BACKGROUND=y
SVC_WAIT_TIMEOUT=90

SERVICE_COMMAND="${PROWLARR_SERVICE} ${HOME_DIR} ${PROWLARR} ${PROWLARR_CONFIG_DIR} ${PID_FILE} ${SVC_WAIT_TIMEOUT}"

service_postinst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        # Make Prowlarr do an update check on start to avoid a possible Prowlarr
        # downgrade when the synocommunity package is updated.
        echo "Set update required"
        touch "${PROWLARR_CONFIG_DIR}/update_required" 2>&1
    fi
}

service_preupgrade ()
{
    # Preserve the Prowlarr distribution; package updates must not replace the
    # version managed by Prowlarr's internal updater.
    backup_dir="${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup"
    [ -d "${backup_dir}" ] && rm -rf "${backup_dir}"
    echo "Backup existing distribution to ${backup_dir}"
    mkdir -p "${backup_dir}" 2>&1
    if ! rsync -aX "${SYNOPKG_PKGDEST}/share" "${backup_dir}/" 2>&1; then
        echo "Failed to backup existing Prowlarr distribution; keeping packaged distribution"
        rm -rf "${backup_dir}" 2>&1
    fi
}

service_restore ()
{
    # Restore the Prowlarr distribution before the generic DSM6->DSM7 var
    # migration copies the temporary upgrade folder into @appdata.
    backup_dir="${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup"
    current_bin="${SYNOPKG_PKGDEST}/share/Prowlarr/bin"
    restore_bin="${SYNOPKG_PKGDEST}/share/Prowlarr/bin.restore"
    old_bin="${SYNOPKG_PKGDEST}/share/Prowlarr/bin.old"

    rm -rf "${restore_bin}" "${old_bin}" 2>&1
    if [ ! -d "${backup_dir}/share/Prowlarr/bin" ]; then
        rm -rf "${backup_dir}" 2>&1
        return 0
    fi

    echo "Restore previous distribution from ${backup_dir}"
    mkdir -p "${restore_bin}" 2>&1
    if ! rsync -aX "${backup_dir}/share/Prowlarr/bin/" "${restore_bin}/" 2>&1; then
        echo "Failed to copy previous Prowlarr distribution; keeping packaged distribution"
        rm -rf "${restore_bin}" "${backup_dir}" 2>&1
        return 1
    fi

    if [ -d "${current_bin}" ] && ! mv "${current_bin}" "${old_bin}" 2>&1; then
        echo "Failed to stage packaged Prowlarr distribution; keeping packaged distribution"
        rm -rf "${restore_bin}" "${backup_dir}" 2>&1
        return 1
    fi
    if ! mv "${restore_bin}" "${current_bin}" 2>&1; then
        echo "Failed to restore previous Prowlarr distribution; keeping packaged distribution"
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
    if [ -d "${SYNOPKG_PKGVAR}/backup/share/Prowlarr" ]; then
        echo "Remove stale distribution backup from ${SYNOPKG_PKGVAR}/backup"
        rm -rf "${SYNOPKG_PKGVAR}/backup" 2>&1
    fi
}
