
# Radarr service setup
RADARR="${SYNOPKG_PKGDEST}/share/Radarr/bin/Radarr"
RADARR_SERVICE="${SYNOPKG_PKGDEST}/bin/radarr-service"

# Radarr uses custom Config and PID directories
HOME_DIR="${SYNOPKG_PKGVAR}"
CONFIG_DIR="${HOME_DIR}/.config"
RADARR_CONFIG_DIR="${CONFIG_DIR}/Radarr"
PID_FILE="${HOME_DIR}/radarr-service.pid"
CMD_ARGS="-nobrowser -data=${RADARR_CONFIG_DIR}"

# Legacy placement used before the config was moved to @appdata.
LEGACY_CONFIG_DIR="${SYNOPKG_PKGDEST}/var/.config"

SERVICE_COMMAND="${RADARR_SERVICE} ${HOME_DIR} ${RADARR} ${RADARR_CONFIG_DIR} ${PID_FILE}"

SVC_BACKGROUND=y
SVC_WAIT_TIMEOUT=90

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
    [ -d "${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup" ] && rm -rf "${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup"
    echo "Backup existing distribution to ${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup"
    mkdir -p "${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup" 2>&1
    rsync -aX "${SYNOPKG_PKGDEST}/share" "${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup/" 2>&1
}

service_restore ()
{
    # Restore the Radarr distribution before the generic DSM6->DSM7 var
    # migration copies the temporary upgrade folder into @appdata.
    if [ -d "${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup/share" ]; then
        echo "Restore previous distribution from ${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup"
        rm -rf "${SYNOPKG_PKGDEST}/share/Radarr/bin" 2>&1
        # Prevent overwrite of the updated package_info.
        rsync -aX --exclude=package_info "${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup/share/" "${SYNOPKG_PKGDEST}/share" 2>&1
    fi
    rm -rf "${SYNOPKG_TEMP_UPGRADE_FOLDER}/backup" 2>&1
}

service_postupgrade ()
{
    # Clean up the copy of the backup folder created by earlier packages.
    if [ -d "${SYNOPKG_PKGVAR}/backup/share/Radarr" ]; then
        echo "Remove stale distribution backup from ${SYNOPKG_PKGVAR}/backup"
        rm -rf "${SYNOPKG_PKGVAR}/backup" 2>&1
    fi
}
