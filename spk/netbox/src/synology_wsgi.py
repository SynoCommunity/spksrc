from django.conf import settings
from whitenoise import WhiteNoise

from netbox.wsgi import application as netbox

# Serve collected assets only. NetBox checks access to uploaded media itself.
application = WhiteNoise(netbox, root=settings.STATIC_ROOT, prefix=settings.STATIC_URL)
