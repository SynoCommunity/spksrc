SPK_NAME = dsmagnet
SPK_VERS = 1.1.0
SPK_REV = 1
SPK_ICON = src/dsmagnet.png

DEPENDS = cross/dsmagnet

SPK_DEPENDS = "DownloadStation"

# Static files only (HTML, CSS, JavaScript)
override ARCH = noarch

# Tested on DSM 7.2 only
REQUIRED_MIN_DSM = 7.2
# SRM is not supported: the app is served by the DSM desktop
REQUIRED_MIN_SRM = 3.0

MAINTAINER = vjt
DISPLAY_NAME = dsmagnet
DESCRIPTION = Phone web app for Download Station. Paste a magnet link or a URL, choose the folder, then follow, pause, resume and remove the downloads. Can be added to the Home Screen.
DESCRIPTION_ITA = Web app per Download Station da usare sul telefono. Incolla un link magnet o un URL, scegli la cartella, poi segui, metti in pausa, riprendi e togli i download. Si può aggiungere alla schermata Home.
CHANGELOG = "Initial SynoCommunity release."

HOMEPAGE = https://github.com/vjt/dsmagnet
LICENSE  = MIT

STARTABLE = no

# The app brings its own ui/config: DSM serves it from /webman/3rdparty/dsmagnet/
DSM_UI_DIR = ui
DSM_APP_NAME = com.github.vjt.dsmagnet

include ../../mk/spksrc.spk.mk
