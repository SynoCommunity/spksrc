"""NetBox settings for the SynoCommunity package."""
import json
import os
from pathlib import Path

_root = Path(os.environ["SYNOPKG_PKGVAR"])
_config = json.loads((_root / "instance.json").read_text())

ALLOWED_HOSTS = _config["hosts"]
SESSION_COOKIE_SECURE = CSRF_COOKIE_SECURE = _config.get("proxy", False)
SECRET_KEY = _config["secret_key"]
API_TOKEN_PEPPERS = {int(k): v for k, v in _config["peppers"].items()}
DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.postgresql",
        "NAME": _config["database"],
        "USER": _config["database"],
        "PASSWORD": _config["password"],
        "HOST": "127.0.0.1",
        "PORT": _config["port"],
        "CONN_MAX_AGE": 60,
    }
}
REDIS = {
    name: {"URL": f"unix://{_root}/redis/redis.sock?db={db}", "DATABASE": db}
    for db, name in enumerate(("tasks", "caching"))
}
MEDIA_ROOT = str(_root / "media")
SCRIPTS_ROOT = str(_root / "scripts")
REPORTS_ROOT = str(_root / "reports")
