# Driftwall service setup

# Copies of the chosen files live in var, so they survive an upgrade.
# The link lets the DSM web server serve them.
service_postinst ()
{
    mkdir -p "${SYNOPKG_PKGVAR}/wallpapers"
    chmod 755 "${SYNOPKG_PKGVAR}/wallpapers"
    ln -sfn "${SYNOPKG_PKGVAR}/wallpapers" "${SYNOPKG_PKGDEST}/ui/wallpapers"
}
