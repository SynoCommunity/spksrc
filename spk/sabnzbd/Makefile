SPK_NAME = sabnzbd
SPK_VERS = 5.2.0
SPK_REV = 86
SPK_ICON = src/sabnzbd.png

PYTHON_PACKAGE = python314

DEPENDS  = cross/ionice
DEPENDS += cross/coreutils
DEPENDS += cross/7zz
DEPENDS += cross/sabnzbd
DEPENDS += cross/unrar

# Ensure C++17 compatibility -- sabctools >= 9.0.0 -> -std=c++17 >= gcc-7
MIN_GCC_VERSION = 7

WHEELS = src/requirements-crossenv.txt src/requirements-pure.txt

MAINTAINER = Safihre
DESCRIPTION = SABnzbd makes Usenet as simple and streamlined as possible by automating everything we can. All you have to do is add an .nzb. SABnzbd takes over from there, where it will be automatically downloaded, verified, repaired, extracted and filed away with zero human interaction.
DESCRIPTION_FRE = SABnzbd rend Usenet aussi simple et automatisé que possible. Vous n\'avez qu\'a ajouter un .nzb, SABnzbd s\'occupera du reste sans aucune intervention de votre part : téléchargement, vérification, réparation, extraction et déplacement.
DESCRIPTION_SPN = SABnzbd hace que Usenet sea lo más simple posible, automatizando todo lo que se puede. Todo lo que tienes que hacer es agregar un archivo .nzb. SABnzbd empieza desde ahí. Tus archivos serán automáticamente descargados, verificados, reparados, descomprimidos y archivados.
DISPLAY_NAME = SABnzbd
STARTABLE = yes
CHANGELOG = "1. Update SABnzbd to 5.2.0. <br/>2. The web server is now Starlette with Uvicorn instead of CherryPy, and orjson and ujson are no longer needed. <br/>3. Remove the SabToSyno.py post-processing script, which no longer worked with SABnzbd 5.2.0; use category folders to move completed jobs instead."

HOMEPAGE  = https://sabnzbd.org
LICENSE   = GPL

WIZARDS_DIR = src/wizard/

SERVICE_USER = auto
SERVICE_WIZARD_SHARENAME = wizard_shared_folder_name
SERVICE_SETUP = src/service-setup.sh
SERVICE_PORT = 8080
SERVICE_PORT_TITLE = $(DISPLAY_NAME)

# Admin link for in DSM UI
ADMIN_PORT = $(SERVICE_PORT)

include ../../mk/spksrc.common.mk

POST_STRIP_TARGET = sabnzbd_extra_install

SPK_COMMANDS = bin/7zz

# [cryptography]
# 48.0.1 needs rustc >= 1.83; older pinned toolchains (e.g. qoriq/rust 1.82)
# stay on 46.0.7.
DEPENDS += cross/openssl3
ifeq ($(call version_ge, $(TC_RUSTC), 1.83),1)
WHEELS += cryptography==48.0.1
else
WHEELS += cryptography==46.0.7
endif

include ../../mk/spksrc.spk-meta.mk

.PHONY: sabnzbd_extra_install
sabnzbd_extra_install:
	install -m 755 -d $(STAGING_DIR)/var/scripts
	install -m 600 src/config.ini $(STAGING_DIR)/var/config.ini
