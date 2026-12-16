#!/bin/bash

INTERNAL_IP=$(ip -4 route get 8.8.8.8 2>/dev/null | awk '/8.8.8.8/ {for (i=1; i<NF; i++) if ($i=="src") print $(i+1)}')
INTERNAL_IP=${INTERNAL_IP:-<NAS_IP>}

page_append ()
{
    if [ -z "$1" ]; then
        echo "$2"
    elif [ -z "$2" ]; then
        echo "$1"
    else
        echo "$1,$2"
    fi
}

PAGE_DOWNLOAD_FOLDER=$(/bin/cat<<EOF
{
    "step_title": "Download Location",
    "invalid_next_disabled_v2": true,
    "items": [{
        "type": "textfield",
        "desc": "Please select a shared folder for completed downloads. If this folder doesn't exist at the time of installation, it will be created.",
        "subitems": [{
            "key": "wizard_shared_folder_name",
            "desc": "Shared folder",
            "defaultValue": "njmule",
            "validator": {
                "allowBlank": false,
                "regex": {
                    "expr": "/^[\\\w.][\\\w. -]{0,30}[\\\w.-][\\\\$]?$|^[\\\w][\\\\$]?$/",
                    "errorText": "Subdirectories are not supported."
                }
            }
        }]
    }]
}
EOF
)

PAGE_CREDENTIALS=$(/bin/cat<<EOF
{
    "step_title": "Web Interface Password",
    "invalid_next_disabled_v2": true,
    "items": [{
        "type": "password",
        "desc": "Choose the password for the njMule web interface on port 4711 (minimum 8 characters).",
        "subitems": [{
            "key": "wizard_webui_password",
            "desc": "Password",
            "validator": {
                "allowBlank": false,
                "minLength": 8
            }
        }]
    }]
}
EOF
)

PAGE_INFO=$(/bin/cat<<EOF
{
    "step_title": "Access & Permissions",
    "items": [{
        "desc": "<b>Web Interface</b><br>njMule will be accessible at <b>http://${INTERNAL_IP}:4711</b>.<br>Forward <b>4662/tcp</b> (eD2K) and <b>4672/udp</b> (eD2K and Kad) on your router for HighID."
    },
    {
        "desc": "<b>Permissions</b><br>Permissions are managed via the <b>'synocommunity'</b> group on DSM 7.<br>Please read <a target=\"_blank\" href=\"https://docs.synocommunity.com/user-guide/permissions/\">Permission Management</a> for details."
    }]
}
EOF
)

main () {
    local install_page=""
    install_page=$(page_append "$install_page" "$PAGE_DOWNLOAD_FOLDER")
    install_page=$(page_append "$install_page" "$PAGE_CREDENTIALS")
    install_page=$(page_append "$install_page" "$PAGE_INFO")
    echo "[$install_page]" > "${SYNOPKG_TEMP_LOGFILE}"
}

main "$@"
