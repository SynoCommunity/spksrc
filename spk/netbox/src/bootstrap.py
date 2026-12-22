"""Provision a new instance or upgrade the database belonging to this package."""
import html
import json
import os
import re
import secrets
import subprocess
import sys
import tempfile
from pathlib import Path

import psycopg
from psycopg import sql

from service import APP, PYTHON, ROOT, private_redis

INSTANCE = ROOT / "instance.json"
PG_HOST = "127.0.0.1"


def access(value):
    value = value.strip().lower()
    proxy = value.startswith("https://")
    if proxy:
        value = value.removeprefix("https://").removesuffix("/")
    hosts = [h.strip() for h in value.split(",")]
    label = r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?"
    if (proxy and len(hosts) != 1) or not all(
        len(h) <= 253 and all(re.fullmatch(label, part) for part in h.split(".")) for h in hosts
    ):
        sys.exit("Enter hostnames or IPv4 addresses, or a single HTTPS proxy URL without a port or path.")
    return {"hosts": hosts, "proxy": proxy}


def write_launcher(config):
    host = config["hosts"][0]
    target = f"https://{host}/" if config.get("proxy") else f"http://{host}:{os.environ['SERVICE_PORT']}/"
    url = html.escape(target, quote=True)
    page = Path(os.environ["SYNOPKG_PKGDEST"]) / "app" / "open.html"
    page.write_text(
        '<!doctype html><meta charset="utf-8"><meta name="referrer" content="no-referrer">'
        f'<meta http-equiv="refresh" content="0;url={url}"><title>NetBox</title>'
        f'<a href="{url}" rel="noreferrer">Open NetBox</a>\n'
    )
    page.chmod(0o644)


def provision(wizard):
    name = wizard["wizard_db"]
    port = int(wizard.get("wizard_pg_port", "5433"))
    if not 1024 <= port <= 65535 or port == 5432:
        sys.exit("Invalid or reserved PostgreSQL port.")
    if not re.fullmatch(r"[a-z][a-z0-9_]{0,62}", name) or name.startswith("pg_"):
        sys.exit("Use a lowercase database name starting with a letter, without the pg_ prefix.")
    if len(wizard["wizard_admin_password"]) < 12:
        sys.exit("The NetBox administrator password must have at least 12 characters.")

    config = {
        "database": name,
        "port": port,
        "password": secrets.token_urlsafe(36),
        **access(wizard["wizard_hosts"]),
        "secret_key": secrets.token_urlsafe(64),
        "peppers": {"1": secrets.token_urlsafe(64)},
        "create_admin": True,
    }
    role = sql.Identifier(name)
    with psycopg.connect(host=PG_HOST, port=port, connect_timeout=10, dbname="postgres", autocommit=True,
                         user=wizard["wizard_pg_user"], password=wizard["wizard_pg_password"]) as conn:
        if not conn.execute("SELECT 1 FROM pg_available_extensions WHERE name = 'ltree'").fetchone():
            sys.exit("This PostgreSQL build is missing the ltree extension.")
        if conn.execute("SELECT 1 FROM pg_database WHERE datname = %s UNION ALL "
                        "SELECT 1 FROM pg_roles WHERE rolname = %s", (name, name)).fetchone():
            sys.exit("Database or role already exists. Choose a new name. Nothing was overwritten.")
        conn.execute(sql.SQL("CREATE ROLE {} LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD {}")
                     .format(role, sql.Literal(config["password"])))
        try:
            conn.execute(sql.SQL("CREATE DATABASE {} OWNER {} ENCODING 'UTF8' TEMPLATE template0")
                         .format(role, role))
        except psycopg.Error:
            conn.execute(sql.SQL("DROP ROLE {}").format(role))
            raise
    save(config)
    return config


def save(config):
    with tempfile.NamedTemporaryFile(mode="w", dir=ROOT, delete=False) as tmp:
        json.dump(config, tmp, indent=2)
    os.replace(tmp.name, INSTANCE)


def backup(config):
    # Replace the previous local snapshot only after pg_dump succeeds.
    name = config["database"]
    tmp = ROOT / "before-upgrade.dump.tmp"
    subprocess.run([
        "/var/packages/postgresql/target/bin/pg_dump", "-w", "-Fc",
        "-h", PG_HOST, "-p", str(config["port"]), "-U", name, "-f", tmp, name,
    ], env={**os.environ, "PGPASSWORD": config["password"]}, check=True)
    tmp.replace(ROOT / "before-upgrade.dump")


def main():
    os.umask(0o077)
    wizard = {k: os.environ.pop(k) for k in list(os.environ) if k.startswith("wizard_")}
    assets_only = False
    if INSTANCE.exists():
        config = json.loads(INSTANCE.read_text())
        if wizard.get("wizard_hosts", "").strip():
            config.update(access(wizard["wizard_hosts"]))
        # Replacing the SPK within a NetBox release needs new assets only.
        old = os.environ.get("SYNOPKG_OLD_PKGVER", "").rpartition("-")[0]
        new = os.environ.get("SYNOPKG_PKGVER", "").rpartition("-")[0]
        if not config.get("create_admin"):
            assets_only = bool(old) and old == new and os.environ["SYNOPKG_PKG_STATUS"] == "UPGRADE"
            if not assets_only:
                backup(config)
    elif os.environ["SYNOPKG_PKG_STATUS"] == "INSTALL":
        config = provision(wizard)
    else:
        sys.exit("Missing instance.json. Restore the package data before upgrading.")

    for folder in ("media", "reports", "scripts"):
        (ROOT / folder).mkdir(exist_ok=True)
    with private_redis():
        if assets_only:
            subprocess.run([Path(PYTHON).with_name("zensical"), "build", "-c"],
                           cwd=APP.parent, check=True, stdout=sys.stderr)
            command = ["collectstatic", "--no-input"]
        else:
            command = ["upgrade", "--no-input", "--build-docs"]
        subprocess.run([PYTHON, "manage.py", *command], cwd=APP, check=True, stdout=sys.stderr)
        if config.get("create_admin"):
            subprocess.run([PYTHON, "manage.py", "createsuperuser", "--noinput",
                            "--username", "admin", "--email", ""], cwd=APP, check=True,
                           env={**os.environ, "DJANGO_SUPERUSER_PASSWORD": wizard["wizard_admin_password"]})
            del config["create_admin"]
    write_launcher(config)
    save(config)


if __name__ == "__main__":
    try:
        main()
    except psycopg.Error as error:
        sys.exit(f"PostgreSQL setup failed ({error.sqlstate or 'connection error'}). Check the server and role permissions.")
