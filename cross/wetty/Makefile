PKG_NAME = wetty
PKG_VERS = 4.2.1
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/butlerx/wetty/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

BUILD_DEPENDS = native/nodejs-22

HOMEPAGE = https://github.com/butlerx/wetty
COMMENT  = Terminal in your browser over HTTP and HTTPS
LICENSE  = MIT

INSTALL_TARGET = wetty_install

# Build environment: native Node.js (for pnpm and the TypeScript build) from spksrc
ENV += PATH=$(WORK_DIR)/../../../native/nodejs-22/work-native/node/bin:$$PATH
ENV += COREPACK_ENABLE_AUTO_PIN=0
ENV += COREPACK_ENABLE_DOWNLOAD_PROMPT=0

include ../../mk/spksrc.cross-install.mk

# Map spksrc ARCH to the Node.js / node-gyp arch name for the native module
ifeq ($(findstring $(ARCH),$(ARMv8_ARCHS)),$(ARCH))
NODE_ARCH = arm64
else
ifeq ($(findstring $(ARCH),$(ARMv7_ARCHS)),$(ARCH))
NODE_ARCH = arm
else
NODE_ARCH = x64
endif
endif

NODE_NATIVE = $(WORK_DIR)/../../../native/nodejs-22/work-native/node
NODE_GYP = $(NODE_NATIVE)/lib/node_modules/npm/node_modules/node-gyp/bin/node-gyp.js
PTY_DIR = node_modules/node-pty

.PHONY: wetty_install
wetty_install:
	@$(MSG) "Installing dependencies (no install scripts: node-pty is cross-compiled below)"
	$(RUN) corepack enable
	$(RUN) CI=true pnpm install --frozen-lockfile --ignore-scripts
	@$(MSG) "Building WeTTY"
	$(RUN) pnpm build
	@$(MSG) "Pruning dev dependencies"
	$(RUN) CI=true pnpm prune --prod --ignore-scripts
	@$(MSG) "Cross-compiling node-pty for $(NODE_ARCH)"
	$(RUN) sh -c 'cd $(PTY_DIR) && node $(NODE_GYP) rebuild --arch=$(NODE_ARCH) --nodedir=$(NODE_NATIVE)'
	$(RUN) $(call tc,strip) --strip-unneeded $(PTY_DIR)/build/Release/pty.node
	@$(MSG) "Removing build-only files"
	$(RUN) sh -c 'cd $(PTY_DIR) && rm -rf deps src scripts typings prebuilds binding.gyp build/Makefile build/config.gypi build/*.target.mk build/Release/obj.target build/Release/.deps build/node_gyp_bins'
	$(RUN) rm -rf node_modules/node-gyp
	$(RUN) find build \( -name '*.map' -o -name '*.d.ts' -o -name '*.spec.js' \) -delete
	@$(MSG) "Installing WeTTY to staging directory"
	@install -d $(STAGING_INSTALL_PREFIX)/share/wetty
	@cp -a $(WORK_DIR)/$(PKG_DIR)/build $(STAGING_INSTALL_PREFIX)/share/wetty/build
	@cp -a $(WORK_DIR)/$(PKG_DIR)/node_modules $(STAGING_INSTALL_PREFIX)/share/wetty/node_modules
	@cp -a $(WORK_DIR)/$(PKG_DIR)/package.json $(STAGING_INSTALL_PREFIX)/share/wetty/package.json
	@( cd $(STAGING_INSTALL_PREFIX) && find share/wetty -type f -o -type l | sort ) > $(WORK_DIR)/$(PKG_NAME).plist
	@printf 'rsc:share/wetty\n' > $(WORK_DIR)/PLIST
