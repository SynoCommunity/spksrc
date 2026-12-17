SPK_NAME = wetty
SPK_VERS = 4.2.1
SPK_REV = 2
SPK_ICON = src/wetty.png

# WeTTY itself (source, package.json, pnpm-lock.yaml) comes unmodified from the pinned upstream tag via cross/wetty;
# everything under src/ is DSM integration (desktop app, nginx template, service scripts, wizard), not a copy of upstream.
DEPENDS = cross/wetty

REQUIRED_MIN_DSM = 7.2
# Synology's Node.js_v22 package (os_min_ver 7.2-60085) has builds for x64, ARMv8 and 32-bit ARMv7 only
UNSUPPORTED_ARCHS = $(filter-out $(ARMv7_ARCHS),$(32bit_ARCHS))
UNSUPPORTED_ARCHS_REASON := no Node.js_v22 build for these archs

# WeTTY 4.2.x engines: ^22.23.4 (no inline comment after the value: it ends up inside the quoted string in INFO)
SPK_DEPENDS = "Node.js_v22>=22.23.4"

MAINTAINER = mattcarvercom, butlerx
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = WeTTY
DESCRIPTION = Web terminal in a DSM desktop window. Open WeTTY from the DSM main menu to get a shell on this NAS over SSH, signed in as your own DSM user. Requires the SSH service to be enabled.
DESCRIPTION_CHS = 桌面窗口中的网页终端。从 DSM 主菜单打开 WeTTY，即可以您自己的 DSM 用户身份通过 SSH 登录此 NAS 并获得 shell。需要启用 SSH 服务。
DESCRIPTION_FRE = Terminal web dans une fenêtre du bureau DSM. Ouvrez WeTTY depuis le menu principal de DSM pour obtenir un shell sur ce NAS via SSH, connecté avec votre propre utilisateur DSM. Nécessite que le service SSH soit activé.
DESCRIPTION_GER = Web-Terminal in einem DSM-Desktopfenster. Öffnen Sie WeTTY im DSM-Hauptmenü, um per SSH eine Shell auf diesem NAS zu erhalten, angemeldet als Ihr eigener DSM-Benutzer. Erfordert den aktivierten SSH-Dienst.
DESCRIPTION_ITA = Terminale web in una finestra del desktop DSM. Apri WeTTY dal menu principale di DSM per ottenere una shell su questo NAS tramite SSH, con il tuo utente DSM. Richiede che il servizio SSH sia attivo.
DESCRIPTION_JPN = DSM デスクトップのウィンドウで動作する Web ターミナル。DSM のメインメニューから WeTTY を開くと、ご自身の DSM ユーザーとして SSH でこの NAS のシェルを利用できます。SSH サービスを有効にする必要があります。
DESCRIPTION_PTB = Terminal web em uma janela da área de trabalho do DSM. Abra o WeTTY no menu principal do DSM para obter um shell neste NAS via SSH, conectado com o seu próprio usuário do DSM. Requer que o serviço SSH esteja ativado.
DESCRIPTION_RUS = Веб-терминал в окне рабочего стола DSM. Откройте WeTTY в главном меню DSM, чтобы получить оболочку на этом NAS по SSH под своей учётной записью DSM. Требуется включённая служба SSH.
DESCRIPTION_SPN = Terminal web en una ventana del escritorio de DSM. Abra WeTTY desde el menú principal de DSM para obtener un shell en este NAS mediante SSH, con su propio usuario de DSM. Requiere que el servicio SSH esté habilitado.
HOMEPAGE = https://github.com/butlerx/wetty
LICENSE = MIT
CHANGELOG = "Reload DSM's nginx on install and uninstall so /wetty works at once. WeTTY checks the host key of the sshd it signs in to."

STARTABLE = yes
SERVICE_USER = auto
# the package user joins group http (DSM's nginx user) so it can hand the socket directory to that group
SYSTEM_GROUP = http
SERVICE_SETUP = src/service-setup.sh

# Windowed DSM application (no service port: nginx proxies /wetty to a unix socket)
DSM_UI_DIR = app
DSM_APP_NAME = SYNO.SDS.WeTTY.Application
DSM_UI_CONFIG = src/app/config
CONF_DIR = src/conf

WIZARDS_DIR = src/wizard/

# web-config rewrites nginx's config without reloading it; without this /wetty answers 404 until nginx restarts
INSTUNINST_RESTART_SERVICES = nginx.service

USE_ALTERNATE_TMPDIR = 1

POST_STRIP_TARGET += wetty_extra_install

include ../../mk/spksrc.spk.mk

# DSM renders these into its own HTTPS nginx server (web-config / app-portal in conf/resource)
.PHONY: wetty_extra_install
wetty_extra_install:
	install -m 755 -d $(STAGING_DIR)/etc
	install -m 644 src/etc/wetty.json $(STAGING_DIR)/etc/wetty.json
	install -m 644 src/etc/wetty.mustache $(STAGING_DIR)/etc/wetty.mustache
	install -m 755 -d $(STAGING_DIR)/app/texts/enu
	install -m 644 src/app/wetty.js src/app/unavailable.html src/app/unavailable.css src/app/unavailable.js $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
	# login-style images: the preview tile in Control Panel > Login Portal > Applications ({0} is 1x or 2x)
	install -m 755 -d $(STAGING_DIR)/app/images/1x $(STAGING_DIR)/app/images/2x
	install -m 644 src/app/images/1x/* $(STAGING_DIR)/app/images/1x/
	install -m 644 src/app/images/2x/* $(STAGING_DIR)/app/images/2x/
	install -m 755 -d $(STAGING_DIR)/share/wetty-gate
	install -m 644 src/gate/gate.js $(STAGING_DIR)/share/wetty-gate/gate.js
	install -m 755 -d $(STAGING_DIR)/share
	cp -a $(STAGING_INSTALL_PREFIX)/share/wetty $(STAGING_DIR)/share/
