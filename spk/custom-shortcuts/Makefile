SPK_NAME = custom-shortcuts
SPK_VERS = 1.3.1
SPK_REV = 1
SPK_ICON = src/custom-shortcuts.png

# Plain JavaScript on Synology's Node.js package: one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2
# built-in node:sqlite needs Node.js 22.13.0 or newer (no inline comment after the value: it ends up inside the quoted string in INFO)
SPK_DEPENDS = "Node.js_v22>=22.13.0"

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = Custom Shortcuts
DESCRIPTION = Add your own shortcuts to the DSM main menu. A management window lets administrators add, edit, hide and remove shortcuts, give each one an icon, and share them as files. Uninstalling removes the menu entries; you choose whether to keep or erase the saved shortcuts.
DESCRIPTION_CHS = 在 DSM 主菜单中添加您自己的快捷方式。管理员可在管理窗口中添加、编辑、隐藏和删除快捷方式，为每个快捷方式设置图标，并以文件形式分享。卸载套件会移除菜单项；您可以选择保留或清除已保存的快捷方式。
DESCRIPTION_FRE = Ajoutez vos propres raccourcis au menu principal de DSM. Une fenêtre de gestion permet aux administrateurs d’ajouter, modifier, masquer et supprimer des raccourcis, de donner une icône à chacun et de les partager sous forme de fichiers. La désinstallation retire les entrées du menu. Vous choisissez de conserver ou d’effacer les raccourcis enregistrés.
DESCRIPTION_GER = Fügen Sie dem DSM-Hauptmenü eigene Verknüpfungen hinzu. In einem Verwaltungsfenster können Administratoren Verknüpfungen hinzufügen, bearbeiten, ausblenden und entfernen, jeder ein Symbol zuweisen und sie als Dateien weitergeben. Beim Deinstallieren verschwinden die Menüeinträge. Sie wählen, ob die gespeicherten Verknüpfungen behalten oder gelöscht werden.
DESCRIPTION_ITA = Aggiungi i tuoi collegamenti al menu principale di DSM. Una finestra di gestione consente agli amministratori di aggiungere, modificare, nascondere e rimuovere collegamenti, di assegnare un’icona a ciascuno e di condividerli come file. La disinstallazione rimuove le voci del menu. Scegli tu se conservare o cancellare i collegamenti salvati.
DESCRIPTION_JPN = DSM のメインメニューに独自のショートカットを追加します。管理ウィンドウで、管理者はショートカットの追加・編集・非表示・削除、アイコンの設定、ファイルとしての共有ができます。アンインストールするとメニュー項目は削除されます。保存したショートカットを残すか消去するかは選択できます。
DESCRIPTION_PTB = Adicione seus próprios atalhos ao menu principal do DSM. Uma janela de gerenciamento permite que os administradores adicionem, editem, ocultem e removam atalhos, definam um ícone para cada um e os compartilhem como arquivos. Desinstalar remove as entradas do menu. Você escolhe se mantém ou apaga os atalhos salvos.
DESCRIPTION_RUS = Добавляйте собственные ярлыки в главное меню DSM. В окне управления администраторы могут добавлять, изменять, скрывать и удалять ярлыки, задавать для каждого значок и делиться ими в виде файлов. При удалении пакета пункты меню исчезают. Сохранённые ярлыки можно оставить или стереть по вашему выбору.
DESCRIPTION_SPN = Añada sus propios accesos directos al menú principal de DSM. Una ventana de gestión permite a los administradores añadir, editar, ocultar y eliminar accesos directos, asignar un icono a cada uno y compartirlos como archivos. Al desinstalar se eliminan las entradas del menú. Usted elige si conserva o borra los accesos directos guardados.
HOMEPAGE = https://github.com/mattcarvercom/custom-shortcuts-spk
LICENSE = MIT
CHANGELOG = "Import from Docker containers is now a wide table with one row per container: icon, title, address and ports. The address is the reverse proxy rule that leads to one of its ports (else a port that answers with a web page); services without a web page are muted and hidden unless asked for; pages are read when the list opens for their icon, title and comment. New: Delete for the selected shortcuts, in the order Show, Hide, Send to desktop, Delete, Export. Saved titles no longer carry a port number."

STARTABLE = yes
SERVICE_USER = auto
# the package user joins group http (DSM's nginx user) so it can hand the socket directory to that group
SYSTEM_GROUP = http
SERVICE_SETUP = src/service-setup.sh

# Windowed DSM application (no service port: nginx proxies /custom-shortcuts to a unix socket)
DSM_UI_DIR = app
DSM_APP_NAME = SYNO.SDS.CustomShortcuts.Application
DSM_UI_CONFIG = src/app/config
CONF_DIR = src/conf

PRE_COPY_TARGET = custom_shortcuts_pre_copy
POST_STRIP_TARGET = custom_shortcuts_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: custom_shortcuts_pre_copy
custom_shortcuts_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "Custom Shortcuts" > $(STAGING_INSTALL_PREFIX)/README

# DSM renders etc/ into its own HTTPS nginx server (web-config / app-portal in conf/resource)
.PHONY: custom_shortcuts_extra_install
custom_shortcuts_extra_install:
	install -m 755 -d $(STAGING_DIR)/etc
	install -m 644 src/etc/custom-shortcuts.json $(STAGING_DIR)/etc/custom-shortcuts.json
	install -m 644 src/etc/custom-shortcuts.mustache $(STAGING_DIR)/etc/custom-shortcuts.mustache
	install -m 755 -d $(STAGING_DIR)/app
	install -m 644 src/app/custom-shortcuts.js src/app/unavailable.html src/app/unavailable.css src/app/unavailable.js src/app/unavailable-text.js $(STAGING_DIR)/app/
	# DSM's own texts, one folder per language (enu is the one DSM falls back to)
	for l in enu chs fre ger ita jpn ptb rus spn; do \
		install -m 755 -d $(STAGING_DIR)/app/texts/$$l; \
		install -m 644 src/app/texts/$$l/strings $(STAGING_DIR)/app/texts/$$l/strings; \
	done
	# login-style images: the preview tile in Control Panel > Login Portal > Applications ({0} is 1x or 2x)
	install -m 755 -d $(STAGING_DIR)/app/images/1x $(STAGING_DIR)/app/images/2x
	install -m 644 src/app/images/1x/* $(STAGING_DIR)/app/images/1x/
	install -m 644 src/app/images/2x/* $(STAGING_DIR)/app/images/2x/
	install -m 755 -d $(STAGING_DIR)/share/custom-shortcuts/web
	install -m 644 src/server.js src/net.js $(STAGING_DIR)/share/custom-shortcuts/
	install -m 644 src/app/config $(STAGING_DIR)/share/custom-shortcuts/base-config.json
	install -m 644 src/web/index.html src/web/app.js src/web/validate.js src/web/i18n.js src/web/style.css $(STAGING_DIR)/share/custom-shortcuts/web/
	install -m 755 -d $(STAGING_DIR)/share/custom-shortcuts/web/lang
	install -m 644 src/web/lang/*.js $(STAGING_DIR)/share/custom-shortcuts/web/lang/
