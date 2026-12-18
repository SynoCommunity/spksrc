#!/bin/sh
# WebDAV Turbo settings app. DSM's web server runs this CGI for signed-in users;
# the program checks the DSM session and administrators membership itself.
exec /var/packages/webdavturbo/target/bin/webdavturbo admin-cgi -config /var/packages/webdavturbo/var/webdavturbo.yaml
