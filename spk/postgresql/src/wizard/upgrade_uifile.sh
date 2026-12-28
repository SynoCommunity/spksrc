#!/bin/sh

OLD_VERSION="${SYNOPKG_OLD_PKGVER%%-*}"
OLD_MAJOR="${OLD_VERSION%%.*}"
OLD_MINOR="${OLD_VERSION#*.}"
OLD_MINOR="${OLD_MINOR%%.*}"
OLD_REV="${SYNOPKG_OLD_PKGVER##*-}"
[ -n "${OLD_REV}" ] || OLD_REV=0
case "${OLD_REV}" in
    *[!0-9]*) OLD_REV=0 ;;
esac

PAGE_GENERAL=$(/bin/cat <<'EOF'
{
    "step_title": "PostgreSQL Upgrade",
    "items": [{
        "desc": "Your PostgreSQL databases and configuration will be preserved during the upgrade.<br><br>The service will be temporarily unavailable while the upgrade is in progress."
    }]
}
EOF
)

PAGE_1712=$(/bin/cat <<'EOF'
{
    "step_title": "PostgreSQL 17.12 Upgrade",
    "items": [{
        "desc": "PostgreSQL 17.12 includes security fixes and may require index maintenance after upgrading. Review the <a target=\"_blank\" href=\"https://www.postgresql.org/docs/release/17.12/\">PostgreSQL 17.12 release notes</a> for required post-upgrade steps."
    }]
}
EOF
)

PAGE_POSTGIS371=$(/bin/cat <<'EOF'
{
    "step_title": "PostGIS 3.7.1 Upgrade",
    "items": [{
        "desc": "PostGIS 3.7.1 fixes geography index correctness issues. After upgrading, review the <a target=\"_blank\" href=\"https://github.com/postgis/postgis/blob/3.7.1/NEWS\">PostGIS 3.7.1 release notes</a> and reindex affected geography, expression, or partial indexes."
    }]
}
EOF
)

upgrade_page="${PAGE_GENERAL}"

older_than_1712=0
older_than_17128=0

if [ -n "${OLD_VERSION}" ]; then
    if [ "${OLD_MAJOR}" -lt 17 ] || \
       { [ "${OLD_MAJOR}" -eq 17 ] && [ "${OLD_MINOR}" -lt 12 ]; }; then
        older_than_1712=1
        older_than_17128=1
    elif [ "${OLD_MAJOR}" -eq 17 ] && \
         [ "${OLD_MINOR}" -eq 12 ] && [ "${OLD_REV}" -lt 8 ]; then
        older_than_17128=1
    fi
fi

# Show the 17.12-specific notice only when upgrading from an older release.
if [ "${older_than_1712}" = 1 ]; then
    upgrade_page="${upgrade_page},${PAGE_1712}"
fi

# Show the PostGIS 3.7.1 notice when PostGIS is installed and the old package
# is older than 17.12-8.
if [ "${older_than_17128}" = 1 ] && \
   [ -f "${SYNOPKG_PKGDEST}/share/extension/postgis.control" ]; then
    upgrade_page="${upgrade_page},${PAGE_POSTGIS371}"
fi

echo "[${upgrade_page}]" > "${SYNOPKG_TEMP_LOGFILE}"

exit 0
