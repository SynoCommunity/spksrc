SPK_NAME = dark-filter
SPK_VERS = 0.1.4
SPK_REV = 1
SPK_ICON = src/dark-filter.png

# Plain files for the DSM desktop (no service, no program): one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = Dark Filter
DESCRIPTION = A dark theme for the DSM desktop. It darkens windows and text while keeping pictures, icons and the wallpaper as they are. Each person can turn it off for their own account and add their own rules.
DESCRIPTION_CHS = DSM 桌面的深色主题。它会将窗口和文字变暗，同时保留图片、图标和壁纸的原有外观。每位用户都可以为自己的帐户关闭它，并添加自己的规则。
DESCRIPTION_FRE = Un thème sombre pour le bureau DSM. Il assombrit les fenêtres et le texte tout en conservant les images, les icônes et le fond d’écran tels quels. Chaque personne peut le désactiver pour son propre compte et ajouter ses propres règles.
DESCRIPTION_GER = Ein dunkles Design für den DSM-Desktop. Es dunkelt Fenster und Text ab, lässt Bilder, Symbole und den Hintergrund aber unverändert. Jede Person kann es für das eigene Konto ausschalten und eigene Regeln hinzufügen.
DESCRIPTION_ITA = Un tema scuro per il desktop DSM. Scurisce finestre e testo lasciando invariati immagini, icone e sfondo. Ogni persona può disattivarlo per il proprio account e aggiungere le proprie regole.
DESCRIPTION_JPN = DSM デスクトップ用のダークテーマです。ウィンドウと文字を暗くし、画像・アイコン・壁紙はそのまま表示します。各ユーザーが自分のアカウントでオフにしたり、独自のルールを追加したりできます。
DESCRIPTION_PTB = Um tema escuro para a área de trabalho do DSM. Escurece janelas e texto, mantendo imagens, ícones e o papel de parede como estão. Cada pessoa pode desativá-lo na própria conta e adicionar suas próprias regras.
DESCRIPTION_RUS = Тёмная тема для рабочего стола DSM. Окна и текст становятся тёмными, а изображения, значки и обои остаются без изменений. Каждый пользователь может отключить её для своей учётной записи и добавить собственные правила.
DESCRIPTION_SPN = Un tema oscuro para el escritorio de DSM. Oscurece las ventanas y el texto y deja las imágenes, los iconos y el fondo como están. Cada persona puede desactivarlo en su propia cuenta y añadir sus propias reglas.
HOMEPAGE = https://github.com/mattcarvercom/dark-filter-spk
LICENSE = MIT
CHANGELOG = "Tooltips, toasts, the dim layers behind dialogs and the About window keep DSM dark look instead of turning light."

STARTABLE = no

# Desktop application: a small window with the on/off switch, plus a hidden app DSM starts in every session
DSM_UI_DIR = app
DSM_APP_NAME = SYNO.SDS.DarkFilter.Application
DSM_UI_CONFIG = src/app/config

PRE_COPY_TARGET = dsm_dark_filter_pre_copy
POST_STRIP_TARGET = dsm_dark_filter_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: dsm_dark_filter_pre_copy
dsm_dark_filter_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "Dark Filter" > $(STAGING_INSTALL_PREFIX)/README

.PHONY: dsm_dark_filter_extra_install
dsm_dark_filter_extra_install:
	install -m 755 -d $(STAGING_DIR)/app/texts/enu
	install -m 644 src/app/dark-filter.js src/app/dark.css src/app/dark-frame.css $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
