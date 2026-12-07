SPK_NAME = file-light
SPK_VERS = 0.1.1
SPK_REV = 1
SPK_ICON = src/file-light.png

# Plain files for the DSM desktop (no service, no program): one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = File Light
DESCRIPTION = A disk usage map for DSM, in the spirit of Filelight. Rings show which folders take the space; click a folder to zoom in. It reads sizes through File Station, as the account you are signed in with, so it needs no service and no extra permissions.
DESCRIPTION_CHS = DSM 的磁盘使用情况图，风格类似 Filelight。圆环显示哪些文件夹占用空间，点击文件夹即可放大。它以您当前登录的帐户通过 File Station 读取大小，因此无需额外服务或权限。
DESCRIPTION_FRE = Une carte d’utilisation du disque pour DSM, dans l’esprit de Filelight. Les anneaux montrent quels dossiers occupent l’espace, et un clic sur un dossier zoome dessus. Elle lit les tailles via File Station avec le compte connecté, donc sans service ni permission supplémentaire.
DESCRIPTION_GER = Eine Speicherbelegungskarte für DSM im Stil von Filelight. Ringe zeigen, welche Ordner den Platz belegen, und ein Klick auf einen Ordner zoomt hinein. Sie liest die Größen über File Station mit dem angemeldeten Konto, benötigt also weder einen Dienst noch zusätzliche Berechtigungen.
DESCRIPTION_ITA = Una mappa dell’uso del disco per DSM, nello stile di Filelight. Gli anelli mostrano quali cartelle occupano spazio e un clic su una cartella ingrandisce la vista. Legge le dimensioni tramite File Station con l’account in uso, quindi non richiede servizi né permessi aggiuntivi.
DESCRIPTION_JPN = DSM 用のディスク使用量マップです（Filelight 風）。リングでどのフォルダーが容量を使っているかを示し、フォルダーをクリックすると拡大します。サイズはログイン中のアカウントで File Station から読み取るため、追加のサービスや権限は不要です。
DESCRIPTION_PTB = Um mapa de uso do disco para o DSM, no estilo do Filelight. Os anéis mostram quais pastas ocupam espaço, e um clique em uma pasta amplia a vista. Ele lê os tamanhos pelo File Station com a conta conectada, sem precisar de serviço nem de permissões extras.
DESCRIPTION_RUS = Карта использования диска для DSM в духе Filelight. Кольца показывают, какие папки занимают место, а щелчок по папке увеличивает её. Размеры читаются через File Station от имени вошедшей учётной записи, поэтому не нужны ни служба, ни дополнительные разрешения.
DESCRIPTION_SPN = Un mapa de uso del disco para DSM, al estilo de Filelight. Los anillos muestran qué carpetas ocupan espacio y, al hacer clic en una carpeta, se amplía. Lee los tamaños a través de File Station con la cuenta con la que ha iniciado sesión, por lo que no necesita ningún servicio ni permisos adicionales.
HOMEPAGE = https://github.com/mattcarvercom/file-light-spk
LICENSE = MIT
CHANGELOG = "Package Center now shows the description in Chinese (Simplified), French, German, Italian, Japanese, Portuguese (Brazil), Russian and Spanish."

STARTABLE = no

# DSM desktop window: static page in an iframe, no service
DSM_UI_DIR = app
DSM_APP_NAME = SYNO.SDS.FileLight.Application
DSM_UI_CONFIG = src/app/config

PRE_COPY_TARGET = file_light_pre_copy
POST_STRIP_TARGET = file_light_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: file_light_pre_copy
file_light_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "File Light" > $(STAGING_INSTALL_PREFIX)/README

.PHONY: file_light_extra_install
file_light_extra_install:
	install -m 755 -d $(STAGING_DIR)/app/texts/enu $(STAGING_DIR)/app/web
	install -m 644 src/app/file-light.js $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
	install -m 644 src/web/index.html src/web/app.js src/web/style.css $(STAGING_DIR)/app/web/
