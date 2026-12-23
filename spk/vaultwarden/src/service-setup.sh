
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
    openssl_bin="${SYNOPKG_PKGDEST}/bin/openssl"
    if [ ! -x "${openssl_bin}" ]; then
        return 0
    fi

    salt_hex="$("${openssl_bin}" rand -hex 16 2>/dev/null)"
    salt_b64="$(printf '%s' "${salt_hex}" | "${openssl_bin}" base64 -A 2>/dev/null | tr -d '=')"
    hash_b64="$("${openssl_bin}" kdf -keylen 32 \
        -kdfopt "pass:${wizard_admin_token}" \
        -kdfopt "salt:${salt_hex}" \
        -kdfopt iter:2 \
        -kdfopt memcost:19456 \
        -kdfopt lanes:1 \
        -kdfopt threads:1 \
        -binary ARGON2ID 2>/dev/null |
        "${openssl_bin}" base64 -A 2>/dev/null | tr -d '=')"
    if [ -z "${salt_b64}" ] || [ -z "${hash_b64}" ]; then
        return 0
    fi

    printf '%s\n' "\$argon2id\$v=19\$m=19456,t=2,p=1\$${salt_b64}\$${hash_b64}"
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
