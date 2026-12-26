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
from django.contrib.auth.hashers import PBKDF2PasswordHasher
from psycopg import sql

from service import APP, PYTHON, ROOT

INSTANCE = ROOT / "instance.json"
PG_HOST = "127.0.0.1"
PG_PORT = 5433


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
    if not re.fullmatch(r"[a-z][a-z0-9_]{0,62}", name) or name.startswith("pg_"):
        sys.exit("Use a lowercase database name starting with a letter, without the pg_ prefix.")
    if len(wizard["wizard_admin_password"]) < 12:
        sys.exit("The NetBox administrator password must have at least 12 characters.")

    hasher = PBKDF2PasswordHasher()
    config = {
        "database": name,
        "port": PG_PORT,
        "password": secrets.token_urlsafe(36),
        **access(wizard["wizard_hosts"]),
        "secret_key": secrets.token_urlsafe(64),
        "peppers": {"1": secrets.token_urlsafe(64)},
        "admin_hash": hasher.encode(wizard["wizard_admin_password"], hasher.salt()),
        "pending": "upgrade",
    }
    role = sql.Identifier(name)
    with psycopg.connect(host=PG_HOST, port=PG_PORT, connect_timeout=10, dbname="postgres", autocommit=True,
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


def prepare():
    wizard = {k: os.environ.pop(k) for k in list(os.environ) if k.startswith("wizard_")}
    if INSTANCE.exists():
        config = json.loads(INSTANCE.read_text())
        if config["port"] != PG_PORT:
            sys.exit("Migrate this instance to SynoCommunity PostgreSQL on port 5433 before upgrading.")
        if wizard.get("wizard_hosts", "").strip():
            config.update(access(wizard["wizard_hosts"]))
        old = os.environ.get("SYNOPKG_OLD_PKGVER", "").rpartition("-")[0]
        new = os.environ.get("SYNOPKG_PKGVER", "").rpartition("-")[0]
        if config.get("pending") != "upgrade":
            if old and old == new and os.environ["SYNOPKG_PKG_STATUS"] == "UPGRADE":
                config["pending"] = "assets"
            else:
                backup(config)
                config["pending"] = "upgrade"
    elif os.environ["SYNOPKG_PKG_STATUS"] == "INSTALL":
        config = provision(wizard)
    else:
        sys.exit("Missing instance.json. Restore the package data before upgrading.")

    for folder in ("media", "reports", "scripts"):
        (ROOT / folder).mkdir(exist_ok=True)
    write_launcher(config)
    save(config)


def finish():
    # DSM's wizard need not wait for migrations. Retry interrupted work on start,
    # without overwriting the pre-upgrade dump or resetting an existing user.
    config = json.loads(INSTANCE.read_text())
    (APP / "project-static" / "docs").mkdir(exist_ok=True)
    if config["pending"] == "assets":
        subprocess.run([Path(PYTHON).with_name("zensical"), "build", "-c"], cwd=APP.parent, check=True)
        command = ["collectstatic", "--no-input"]
    else:
        command = ["upgrade", "--no-input", "--build-docs"]
    subprocess.run([PYTHON, "manage.py", *command], cwd=APP, check=True)
    if "admin_hash" in config:
        import django
        from django.contrib.auth import get_user_model

        sys.path.insert(0, str(APP))
        os.environ["DJANGO_SETTINGS_MODULE"] = "netbox.settings"
        django.setup()
        user, _ = get_user_model().objects.get_or_create(
            username="admin", defaults={"password": config["admin_hash"], "is_superuser": True}
        )
        if not user.is_superuser or user.password != config["admin_hash"]:
            sys.exit("Unexpected existing admin account. Check the database before continuing.")
        del config["admin_hash"]
    del config["pending"]
    save(config)


if __name__ == "__main__":
    os.umask(0o077)
    try:
        if sys.argv[1:] == ["--finish"]:
            finish()
        else:
            prepare()
    except psycopg.Error as error:
        sys.exit(f"PostgreSQL setup failed ({error.sqlstate or 'connection error'}). Check the server and role permissions.")
