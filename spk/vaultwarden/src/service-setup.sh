
ENV_FILE_DEFAULT="${SYNOPKG_PKGVAR}/env.default"
CONFIG_FILE_TEMPLATE=${SYNOPKG_PKGVAR}/template.config.json

ENV_FILE="${SYNOPKG_PKGVAR}/.env"
CONFIG_FILE=${SYNOPKG_PKGVAR}/config.json

export ENV_FILE=${ENV_FILE}
SERVICE_COMMAND="${SYNOPKG_PKGDEST}/bin/vaultwarden"
SVC_WRITE_PID=yes
SVC_BACKGROUND=yes

hash_admin_token ()
{
    if ! command -v script >/dev/null 2>&1; then
        return 0
    fi

    printf '%s\n%s\n' "${wizard_admin_token}" "${wizard_admin_token}" |
        script -q -c "${SERVICE_COMMAND} hash --preset owasp" /dev/null 2>/dev/null |
        tr -d '\r' |
        sed -n "s/^ADMIN_TOKEN='\(.*\)'$/\1/p" |
        tail -n 1
}

service_postinst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        # Create default env file
        if ! cp -f "${ENV_FILE_DEFAULT}" "${ENV_FILE}"; then
            echo "Failed to create env file: ${ENV_FILE}"
        fi

        # Create config file with values from wizard
        if cp -f "${CONFIG_FILE_TEMPLATE}" "${CONFIG_FILE}"; then
            admin_token="${wizard_admin_token}"
            if [ -z "${wizard_admin_token}" ]; then
                disable_admin_token=true
            else
                disable_admin_token=false
                hashed_admin_token="$(hash_admin_token)"
                if [ -n "${hashed_admin_token}" ]; then
                    admin_token="${hashed_admin_token}"
                else
                    echo "Warning: Failed to hash admin token; storing it as plaintext."
                fi
            fi
            sed -e "s|@@domain@@|${wizard_domain}|g"  \
                -e "s|@@admin_token@@|${admin_token}|g"  \
                -e "s|\"@@disable_admin_token@@\"|${disable_admin_token}|g"  \
                -i "${CONFIG_FILE}"
        else
            echo "Failed to create config file: ${CONFIG_FILE}"
        fi
    fi
}
