SPK_NAME = package-status-widget
SPK_VERS = 0.1.1
SPK_REV = 1
SPK_ICON = src/package-status-widget.png

# Plain files for the DSM desktop (no service, no program): one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = Package Status Widget
DESCRIPTION = A widget for the DSM widget box that tells you when a package is stopped, so a stopped Tailscale or backup package does not go unnoticed. It reads Package Center and, like it, is for administrators.
DESCRIPTION_CHS = DSM 小组件，在套件停止时提醒您，避免已停止的 Tailscale 或备份套件被忽视。它读取套件中心的信息，与套件中心一样仅供管理员使用。
DESCRIPTION_FRE = Un widget pour la boîte à widgets de DSM qui vous prévient quand un paquet est arrêté, afin qu’un Tailscale ou un paquet de sauvegarde à l’arrêt ne passe pas inaperçu. Il lit le Centre de paquets et, comme lui, est réservé aux administrateurs.
DESCRIPTION_GER = Ein Widget für die DSM-Widget-Box, das Sie warnt, wenn ein Paket angehalten ist, damit ein gestopptes Tailscale- oder Backup-Paket nicht unbemerkt bleibt. Es liest das Paketzentrum und ist wie dieses nur für Administratoren gedacht.
DESCRIPTION_ITA = Un widget per la casella dei widget di DSM che avvisa quando un pacchetto è fermo, così un Tailscale o un pacchetto di backup fermo non passa inosservato. Legge il Centro pacchetti e, come questo, è riservato agli amministratori.
DESCRIPTION_JPN = DSM のウィジェットボックス用ウィジェットです。パッケージが停止しているときに知らせるので、停止した Tailscale やバックアップのパッケージを見逃しません。パッケージセンターの情報を読み取り、パッケージセンターと同様に管理者向けです。
DESCRIPTION_PTB = Um widget para a caixa de widgets do DSM que avisa quando um pacote está parado, para que um Tailscale ou um pacote de backup parado não passe despercebido. Ele lê a Central de Pacotes e, como ela, é para administradores.
DESCRIPTION_RUS = Виджет для панели виджетов DSM, который сообщает об остановленном пакете, чтобы остановленный Tailscale или пакет резервного копирования не остался незамеченным. Он читает данные Центра пакетов и, как и он, предназначен для администраторов.
DESCRIPTION_SPN = Un widget para el cuadro de widgets de DSM que le avisa cuando un paquete está detenido, para que un Tailscale o un paquete de copia de seguridad detenido no pase desapercibido. Lee el Centro de paquetes y, como este, es para administradores.
HOMEPAGE = https://github.com/mattcarvercom/package-status-widget-spk
LICENSE = MIT
CHANGELOG = "Package Center now shows the description in Chinese (Simplified), French, German, Italian, Japanese, Portuguese (Brazil), Russian and Spanish."

STARTABLE = no

# DSM desktop widget: no window and no application of its own, only the widget the config registers
DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config

PRE_COPY_TARGET = package_widget_pre_copy
POST_STRIP_TARGET = package_widget_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: package_widget_pre_copy
package_widget_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "Package Status Widget" > $(STAGING_INSTALL_PREFIX)/README

.PHONY: package_widget_extra_install
package_widget_extra_install:
	install -m 755 -d $(STAGING_DIR)/app/texts/enu
	install -m 644 src/app/package-widget.js $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
