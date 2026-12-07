SPK_NAME = container-manager-widget
SPK_VERS = 0.1.3
SPK_REV = 1
SPK_ICON = src/container-manager-widget.png

# Plain files for the DSM desktop (no service, no program): one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = Container Manager Widget
DESCRIPTION = A widget for the DSM widget box that shows your containers at a glance: how many run, which ones need attention, and what the busiest ones use. It reads Container Manager and, like it, is for administrators.
DESCRIPTION_CHS = DSM 小组件，一目了然地显示您的容器：运行了多少个、哪些需要关注，以及最繁忙的容器占用多少资源。它读取 Container Manager 的信息，与其一样仅供管理员使用。
DESCRIPTION_FRE = Un widget pour la boîte à widgets de DSM qui affiche vos conteneurs en un coup d’œil : combien sont en cours d’exécution, lesquels demandent de l’attention et ce que consomment les plus actifs. Il lit Container Manager et, comme lui, est réservé aux administrateurs.
DESCRIPTION_GER = Ein Widget für die DSM-Widget-Box, das Ihre Container auf einen Blick zeigt: wie viele laufen, welche Aufmerksamkeit brauchen und was die aktivsten verbrauchen. Es liest den Container Manager und ist wie dieser nur für Administratoren gedacht.
DESCRIPTION_ITA = Un widget per la casella dei widget di DSM che mostra i container a colpo d’occhio: quanti sono in esecuzione, quali richiedono attenzione e quanto usano i più attivi. Legge Container Manager e, come questo, è riservato agli amministratori.
DESCRIPTION_JPN = DSM のウィジェットボックス用ウィジェットです。コンテナーの状況を一目で確認できます。実行中の数、注意が必要なもの、最も負荷の高いコンテナーの使用量を表示します。Container Manager の情報を読み取り、Container Manager と同様に管理者向けです。
DESCRIPTION_PTB = Um widget para a caixa de widgets do DSM que mostra seus contêineres de relance: quantos estão em execução, quais precisam de atenção e o que os mais ativos consomem. Ele lê o Container Manager e, como ele, é para administradores.
DESCRIPTION_RUS = Виджет для панели виджетов DSM, который показывает контейнеры с первого взгляда: сколько запущено, каким нужно внимание и сколько ресурсов потребляют самые загруженные. Он читает данные Container Manager и, как и он, предназначен для администраторов.
DESCRIPTION_SPN = Un widget para el cuadro de widgets de DSM que muestra sus contenedores de un vistazo: cuántos se están ejecutando, cuáles necesitan atención y qué consumen los más activos. Lee Container Manager y, como este, es para administradores.
HOMEPAGE = https://github.com/mattcarvercom/container-manager-widget-spk
LICENSE = MIT
CHANGELOG = "New gray note for images no container uses (a count and the most their removal could free), so they are easy to spot and clean up in Container Manager."

STARTABLE = no

# DSM desktop widget: no window and no application of its own, only the widget the config registers
DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config

PRE_COPY_TARGET = container_widget_pre_copy
POST_STRIP_TARGET = container_widget_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: container_widget_pre_copy
container_widget_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "Container Manager Widget" > $(STAGING_INSTALL_PREFIX)/README

.PHONY: container_widget_extra_install
container_widget_extra_install:
	install -m 755 -d $(STAGING_DIR)/app/texts/enu
	install -m 644 src/app/container-widget.js $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
