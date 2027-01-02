###############################################################################
# spksrc.toolchain/tc-rust.mk
#
# Installs rustup, the rustc the toolchain takes (TC_RUSTC), and the std of its target where
# rustup has one. A target it has none for comes with the rust overlay: built by
# native/rustc-<vers>, installed by overlay/, chosen in spksrc.toolchain/overlay/rustc.mk.
#
# rustup-rustc runs, in order:
#  rustc_msg
#  pre_rustc_target     (override with PRE_RUSTC_TARGET)
#  rustc_target         (override with RUSTC_TARGET)
#  post_rustc_target    (override with POST_RUSTC_TARGET)
#
# RUSTUP_HOME is shared by every toolchain: it is locked while rustup writes there (LOCK).
###############################################################################

# -----------------------------------------------------------------------------
# Installed once: the cookie
# -----------------------------------------------------------------------------
RUSTC_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)rustc_done

# -----------------------------------------------------------------------------
# The pre, main and post targets
# -----------------------------------------------------------------------------
ifeq ($(strip $(PRE_RUSTC_TARGET)),)
PRE_RUSTC_TARGET = pre_rustc_target
else
$(PRE_RUSTC_TARGET): rustc_msg
endif
ifeq ($(strip $(RUSTC_TARGET)),)
RUSTC_TARGET = rustc_target
else
$(RUSTC_TARGET): $(PRE_RUSTC_TARGET)
endif
ifeq ($(strip $(POST_RUSTC_TARGET)),)
POST_RUSTC_TARGET = post_rustc_target
else
$(POST_RUSTC_TARGET): $(RUSTC_TARGET)
endif

.PHONY: rustup-rustc rustc_msg
.PHONY: $(PRE_RUSTC_TARGET) $(RUSTC_TARGET) $(POST_RUSTC_TARGET)

# -----------------------------------------------------------------------------
# Install rustup, rustc and the target's std
# -----------------------------------------------------------------------------
rustc_msg:
	@$(MSG) "Installing rustc toolchain for $(NAME)"
	@$(MSG) "- rustup installation PATH: $(RUSTUP_HOME)"
	@$(MSG) "- cargo installation PATH: $(CARGO_HOME)"
	@$(MSG) "- default PATH: $(PATH)"

# The installer only when rustup is missing; otherwise rustup updates itself, which downloads
# only when a newer one exists. rustc_target updates the toolchains.
pre_rustc_target: rustc_msg
	@if [ -x "$(CARGO_HOME)/bin/rustup" ] ; then \
	   $(MSG) "rustup self update" ; \
	   $(call LOCK,$(RUSTUP_HOME)) ; \
	   rustup -q self update || $(MSG) "rustup self update failed -- keeping the installed rustup" ; \
	   $(call UNLOCK,$(RUSTUP_HOME)) ; \
	   exit 0 ; \
	fi ; \
	$(MSG) "curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y -q --no-modify-path --default-toolchain $(TC_RUSTC)" ; \
	$(call LOCK,$(RUSTUP_HOME)) ; \
	curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y -q --no-modify-path --default-toolchain $(TC_RUSTC) ; \
	$(call UNLOCK,$(RUSTUP_HOME))

rustc_target: $(PRE_RUSTC_TARGET)
	@$(MSG) "rustup -q toolchain install $(TC_RUSTC)" ; \
	$(call LOCK,$(RUSTUP_HOME)) ; \
	rustup -q toolchain install $(TC_RUSTC) ; \
	$(MSG) "rustup default $(TC_RUSTC)" ; \
	rustup default $(TC_RUSTC) ; \
	if [ -n "$(_RUST_BASE_TARGET)" ] ; then \
	   $(MSG) "Installing STOCK base std $(_RUST_BASE_TARGET) so OVERLAY_RUSTC=OFF stays usable without re-invoking this cookie-locked build" ; \
	   rustup component add rust-std --target $(_RUST_BASE_TARGET) --toolchain $(TC_RUSTC) || { \
	      $(MSG) "*********************************************************************" ; \
	      $(MSG) "*** No upstream rust-std for [$(_RUST_BASE_TARGET)]" ; \
	      $(MSG) "*** OVERLAY_RUSTC=OFF unusable here -- continuing with the overlay" ; \
	      $(MSG) "*********************************************************************" ; } ; \
	fi ; \
	TARGET_STATUS=$$(rustup target list --toolchain $(TC_RUSTUP_TOOLCHAIN) 2>/dev/null | grep "^$(RUST_TARGET)") || true ; \
	if echo "$$TARGET_STATUS" | grep -q "installed" ; then \
	   $(MSG) "Rust target $(RUST_TARGET) already installed — skipping" ; \
	   rustup show ; \
	elif [ -n "$$TARGET_STATUS" ] ; then \
	   $(MSG) "Installing Rust target $(RUST_TARGET) for $(TC_RUSTUP_TOOLCHAIN)" ; \
	   rustup override set $(TC_RUSTC) ; \
	   rustup component add rust-std --target $(RUST_TARGET) ; \
	   rustup show ; \
	else \
	   $(MSG) "Target $(RUST_TARGET) unavailable via rustup — will be handled by toolchain deps" ; \
	fi ; \
	$(call UNLOCK,$(RUSTUP_HOME))

# Empty: here for POST_RUSTC_TARGET.
post_rustc_target: $(RUSTC_TARGET)

# -----------------------------------------------------------------------------
# rustup-rustc: once per toolchain
# -----------------------------------------------------------------------------
ifeq ($(wildcard $(RUSTC_COOKIE)),)
rustup-rustc: $(RUSTC_COOKIE)

$(RUSTC_COOKIE): $(POST_RUSTC_TARGET)
	$(create_target_dir)
	@touch -f $@
else
rustup-rustc: ;
endif
