"""Keep NetBox's private Redis, web server and queue worker together."""
import json
import os
import signal
import subprocess
import sys
import time
from contextlib import contextmanager
from pathlib import Path

from redis import Redis
from redis.exceptions import ConnectionError

ROOT = Path(os.environ["SYNOPKG_PKGVAR"])
APP = Path(__file__).resolve().parent / "netbox"
PYTHON = sys.executable


def stop(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=15)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


@contextmanager
def private_redis():
    # Keep RQ jobs off the shared, TCP-accessible Redis instance.
    data = ROOT / "redis"
    data.mkdir(mode=0o700, exist_ok=True)
    sock = str(data / "redis.sock")
    server = subprocess.Popen([
        "/var/packages/redis/target/bin/redis-server",
        "--port", "0", "--unixsocket", sock, "--unixsocketperm", "700",
        "--dir", str(data), "--appendonly", "yes", "--save", "",
        "--maxmemory", "64mb", "--maxmemory-policy", "noeviction",
    ])
    try:
        client = Redis(unix_socket_path=sock, socket_connect_timeout=1, socket_timeout=1)
        for _ in range(100):
            if server.poll() is not None:
                raise RuntimeError("Private Redis exited during startup")
            try:
                if client.ping():
                    break
            except ConnectionError:
                time.sleep(0.1)
        else:
            raise RuntimeError("Private Redis did not start")
        client.close()
        yield server
    finally:
        stop(server)


def finish_setup():
    # Stop management commands together with the bootstrap process on DSM stop.
    process = subprocess.Popen([PYTHON, APP.parent / "bootstrap.py", "--finish"], start_new_session=True)
    try:
        if process.wait():
            raise RuntimeError("NetBox setup failed. See netbox.log before restarting.")
    finally:
        if process.poll() is None:
            os.killpg(process.pid, signal.SIGTERM)
            stop(process)


def serve():
    def shutdown(signum, frame):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)
    # Setup and all child services inherit this CPU set.
    try:
        os.sched_setaffinity(0, {max(os.sched_getaffinity(0))})
    except (AttributeError, OSError) as exc:
        print(f"Cannot restrict NetBox to one CPU: {exc}", file=sys.stderr)

    config = json.loads((ROOT / "instance.json").read_text())
    bind = "127.0.0.1" if config.get("proxy") else "0.0.0.0"
    children = []
    with private_redis() as server:
        if config.get("pending"):
            finish_setup()
        try:
            children.append(subprocess.Popen([
                PYTHON, "-m", "gunicorn", "--workers", "1", "--threads", "2",
                "--timeout", "120", "--graceful-timeout", "10",
                "--bind", bind + ":" + os.environ["SERVICE_PORT"], "synology_wsgi:application",
            ], cwd=APP))
            children.append(subprocess.Popen([PYTHON, "manage.py", "rqworker"], cwd=APP))
            while all(p.poll() is None for p in [server, *children]):
                time.sleep(1)
            raise RuntimeError("A NetBox service exited unexpectedly")
        finally:
            for process in reversed(children):
                stop(process)


if __name__ == "__main__":
    serve()
