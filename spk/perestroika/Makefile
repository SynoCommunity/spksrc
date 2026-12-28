SPK_NAME = perestroika
SPK_VERS = 1.0.1
SPK_REV = 1
SPK_ICON = src/perestroika.png

DEPENDS = cross/perestroika

# Python scripts and a web UI only
override ARCH = noarch

MAINTAINER = morcatt-labs
DESCRIPTION = Perestroika writes a docker-compose.yml for any container on your NAS, including the ones created in Container Manager. It only reads, so your containers stay as they are.
DISPLAY_NAME = Perestroika
CHANGELOG = "Initial package release."

HOMEPAGE = https://github.com/morcatt-labs/perestroika
SUPPORTURL = https://github.com/morcatt-labs/perestroika/issues
LICENSE = GPLv3

# reads the containers through Container Manager, which replaced the Docker package in DSM 7.2
REQUIRED_MIN_DSM = 7.2
# SRM has no Docker
REQUIRED_MIN_SRM = 3.0

# the upstream spk is named Perestroika and registers the same DSM app
SPK_CONFLICT = Perestroika

SERVICE_USER = auto
# no daemon: start only checks for the Python 3 of DSM and sets the running flag
SSS_SCRIPT = src/start-stop-status.sh

DSM_UI_DIR = ui
DSM_APP_NAME = labs.morcatt.perestroika.Instance

POST_STRIP_TARGET = perestroika_post_strip

include ../../mk/spksrc.spk.mk

PERESTROIKA_ICON_SIZES = 16 24 32 48 64 72 256

.PHONY: perestroika_post_strip
perestroika_post_strip:
	@$(MSG) "Set version $(SPK_VERS)-$(SPK_REV), create the DSM app config and the UI icons"
	install -m 644 src/app/config $(STAGING_DIR)/ui/config
	find $(STAGING_DIR)/ui -type f \( -name "*.html" -o -name "*.js" -o -name config \) -exec sed -i -e "s|__VERSION__|$(SPK_VERS)-$(SPK_REV)|g" -e "s|__BETA__|false|g" {} +
	printf "%s" "$(SPK_VERS)-$(SPK_REV)" > $(STAGING_DIR)/lib/version
	install -m 755 -d $(STAGING_DIR)/ui/images
	for size in $(PERESTROIKA_ICON_SIZES); do \
	  convert $(SPK_ICON) -resize $${size}x$${size} -strip $(STAGING_DIR)/ui/images/perestroika_$${size}.png ; \
	done
