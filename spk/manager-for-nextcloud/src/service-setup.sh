# The agent: answers the DSM application on a socket in the package's data
# folder, without root and without a port of its own.
SERVICE_COMMAND="${SYNOPKG_PKGDEST}/bin/ncmanager serve"
SVC_BACKGROUND=y
SVC_WRITE_PID=y

service_postinst ()
{
    mkdir -p "${SYNOPKG_PKGVAR}/run"
    chmod 700 "${SYNOPKG_PKGVAR}" "${SYNOPKG_PKGVAR}/run"
}
