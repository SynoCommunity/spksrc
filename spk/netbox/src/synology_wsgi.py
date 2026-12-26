from django.conf import settings
from whitenoise import WhiteNoise

from netbox.wsgi import application as netbox

# Serve collected assets only. NetBox checks access to uploaded media itself.
static_app = WhiteNoise(netbox, root=settings.STATIC_ROOT, prefix=settings.STATIC_URL)


def application(environ, start_response):
    # Only the loopback proxy may supply client and scheme information.
    if not settings.SESSION_COOKIE_SECURE:
        for key in ("HTTP_X_FORWARDED_FOR", "HTTP_X_REAL_IP", "HTTP_X_FORWARDED_PROTO",
                    "HTTP_X_FORWARDED_HOST", "HTTP_FORWARDED"):
            environ.pop(key, None)
    return static_app(environ, start_response)
