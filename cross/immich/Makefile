PKG_NAME = immich
PKG_VERS = 4.0.1
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/immich-app/immich/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

# Immich's .nvmrc targets Node 26, matching Synology's Node.js_v26 runtime.
# Node 26 no longer bundles Corepack, so install the pnpm version pinned in package.json.
BUILD_DEPENDS = native/nodejs-26 native/extism-js native/binaryen
PNPM_VERS = 12.26.0

DEPENDS = cross/libvips

# Native dependencies (Rust native-core, walkrs, bcrypt) are only supported on 64-bit
REQUIRE_64BIT = 1

HOMEPAGE = https://immich.app
COMMENT  = Self-hosted photo and video backup solution.
LICENSE  = AGPL-3.0

INSTALL_TARGET = immich_install
POST_INSTALL_TARGET = immich_post_install
ENV += PATH=$(CARGO_HOME)/bin:$(WORK_DIR)/../../../native/nodejs-26/work-native/node/bin:$(WORK_DIR)/../../../native/extism-js/work-native/install/usr/local/bin:$(WORK_DIR)/../../../native/binaryen/work-native/install/usr/local/bin:$$PATH
ENV += PKG_CONFIG_ALLOW_CROSS=1

include ../../mk/spksrc.cross-install.mk

# Map spksrc ARCH to Node.js arch for native module downloads
ifeq ($(findstring $(ARCH),$(ARMv8_ARCHS)),$(ARCH))
NODE_ARCH = arm64
else
NODE_ARCH = x64
endif

.PHONY: immich_install
immich_install:
	$(RUN) npm install --global --no-fund --no-audit pnpm@$(PNPM_VERS)

	# ------------------------------------------------------------
	# 1. Disable prepare scripts, save ML subproject
	# ------------------------------------------------------------
	$(RUN) bash -c 'if [ -d machine-learning ]; then cp -a machine-learning machine-learning-src; rm -rf machine-learning; fi'

	# ------------------------------------------------------------
	# 2. Install all deps (needed for building)
	# ------------------------------------------------------------
	$(RUN) pnpm install --frozen-lockfile --ignore-scripts

	# ------------------------------------------------------------
	# 3. Build (order: sdk -> plugin-sdk -> plugin-core -> native-core -> cli -> server -> web)
	# ------------------------------------------------------------
	$(RUN) pnpm --filter @immich/sdk run build
	$(RUN) pnpm --filter @immich/plugin-sdk run build
	$(RUN) pnpm --filter @immich/plugin-core run build
	$(RUN) pnpm --filter @immich/native-core run build
	$(RUN) pnpm --filter @immich/cli run build
	$(RUN) pnpm --filter immich run build
	$(RUN) pnpm --filter immich-web run build

	# ------------------------------------------------------------
	# 4. Deploy production-only copy using pnpm deploy
	# ------------------------------------------------------------
	$(RUN) rm -rf immich-deploy
	$(RUN) pnpm --filter immich deploy immich-deploy --prod --frozen-lockfile --ignore-scripts
	# Remove pnpm bookkeeping and workspace metadata not used at runtime
	$(RUN) rm -f immich-deploy/node_modules/.modules.yaml immich-deploy/node_modules/.pnpm-workspace-state-v1.json \
		immich-deploy/pnpm-lock.yaml immich-deploy/pnpm-workspace.yaml

	# ------------------------------------------------------------
	# 5. Add web build to deploy dir
	# ------------------------------------------------------------
	$(RUN) cp -a web/build immich-deploy/web
	$(RUN) cp package.json immich-deploy/

	# ------------------------------------------------------------
	# 6. Remove non-runtime files from deploy
	# ------------------------------------------------------------
	# Remove tests, examples, source maps, TypeScript sources, C sources, docs
	$(RUN) find immich-deploy/node_modules -type d \( -name __tests__ -o -name test -o -name tests -o -name example -o -name examples \) -exec rm -rf {} + 2>/dev/null || true
	$(RUN) find immich-deploy/node_modules -type f \( \
		-name '*.ts' -o -name '*.map' -o -name '*.tsbuildinfo' -o \
		-name '*.c' -o -name '*.cpp' -o -name '*.cc' -o \
		-name '*.h' -o -name '*.hpp' -o \
		-name '*.gyp' -o -name '*.gypi' -o \
		-name 'README*' -o -name 'CHANGELOG*' -o -name 'HISTORY*' -o \
		-name 'AUTHORS*' -o -name 'CONTRIBUTORS*' -o \
		-name 'LICENSE*' -o -name 'COPYING*' \) -delete 2>/dev/null || true

	# ------------------------------------------------------------
	# 7. Patch hardcoded PostgreSQL binary paths
	# ------------------------------------------------------------
	# Immich assumes Linux paths like /usr/lib/postgresql/*/bin/pg_dump
	# DSM has these at /usr/local/bin/ via SPK_COMMANDS symlinks
	$(RUN) sed -i 's|/usr/lib/postgresql/[^/]*/bin/|/usr/local/bin/|g' \
		immich-deploy/dist/services/database-backup.service.js 2>/dev/null || true

	# ------------------------------------------------------------
	# 8. Install to staging
	# ------------------------------------------------------------
	install -m 755 -d $(STAGING_INSTALL_PREFIX)/share/immich
	cp -a $(WORK_DIR)/$(PKG_DIR)/immich-deploy/* $(STAGING_INSTALL_PREFIX)/share/immich/
	# Server expects web files at $IMMICH_BUILD_DATA/www/
	@if [ -d $(STAGING_INSTALL_PREFIX)/share/immich/web ]; then \
		mv $(STAGING_INSTALL_PREFIX)/share/immich/web $(STAGING_INSTALL_PREFIX)/share/immich/www; \
	fi
	# Create build-lock.json so server doesn't warn at startup
	printf '{"build":"%s"}\n' "$$(date -u +%Y%m%dT%H%M%S)" > $(STAGING_INSTALL_PREFIX)/share/immich/build-lock.json
	# Install ML Python source (bundled with the main app, used by optional ML worker)
	install -m 755 -d $(STAGING_INSTALL_PREFIX)/share/immich/immich-ml
	cp -a $(WORK_DIR)/$(PKG_DIR)/machine-learning-src/immich_ml $(STAGING_INSTALL_PREFIX)/share/immich/immich-ml/
	# Install plugin-core (built-in workflow plugin)
	install -m 755 -d $(STAGING_INSTALL_PREFIX)/share/immich/plugins/immich-plugin-core/dist
	cp -a $(WORK_DIR)/$(PKG_DIR)/packages/plugin-core/dist/* $(STAGING_INSTALL_PREFIX)/share/immich/plugins/immich-plugin-core/dist/
	cp -a $(WORK_DIR)/$(PKG_DIR)/packages/plugin-core/manifest.json $(STAGING_INSTALL_PREFIX)/share/immich/plugins/immich-plugin-core/

	# ------------------------------------------------------------
	# 9. Generate PLIST
	# ------------------------------------------------------------
	( cd $(STAGING_INSTALL_PREFIX) && \
		find share/immich -type f -o -type l | sort ) \
		> $(WORK_DIR)/$(PKG_NAME).plist

.PHONY: immich_post_install
immich_post_install:
	@$(MSG) "Removing unused native binaries, source maps and TypeScript declarations"
	find $(STAGING_INSTALL_PREFIX)/share/immich/node_modules/.pnpm -name "*.node" \
		! -name "native-core*.node" \
		! -name "walkrs.linux-$(NODE_ARCH)-gnu.node" \
		! -path "*/bcrypt/prebuilds/linux-$(NODE_ARCH)/bcrypt.glibc.node" -delete 2>/dev/null || true
	find $(STAGING_INSTALL_PREFIX)/share/immich/dist $(STAGING_INSTALL_PREFIX)/share/immich/plugins -type f \( \
		-name '*.map' -o -name '*.d.ts' -o -name '*.tsbuildinfo' \) -delete 2>/dev/null || true
