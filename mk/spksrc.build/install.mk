###############################################################################
# spksrc.build/install.mk
#
# Install the freshly compiled software, and correct the pkg_config files.
#   This installation will be used to configure and compile other pieces of softwares. This is
#   not the target directory, theses files are copied in the stating directory.
#
# Targets are executed in the following order:
#  install_msg_target
#  install_dirs                     the install prefixes, before anything else
#  pre_install_target               (override with PRE_INSTALL_TARGET)
#  install_target                   (default override with INSTALL_TARGET)
#  post_install_target              (override with POST_INSTALL_TARGET)
#  install_correct_lib_files
#
# spksrc.build/plist.mk, included after this file, hooks its snapshot before
# pre_install_target and its stage between post_install_target and install_correct_lib_files.
#
# Variables:
#  INSTALL_PREFIX                   Target directory where the software will be run.
#  INSTALL_DIR                      Where to install files. INSTALL_PREFIX will be added.
#  STAGING_INSTALL_PREFIX           Where to install files, in extenso.
#  INSTALL_ARGS                     Extra arguments for the install step: the make
#                                   command for autotools / plain GNU make (default
#                                   when unset: install DESTDIR=$(INSTALL_DIR)
#                                   prefix=$(INSTALL_PREFIX)); appended as-is to
#                                   cmake --install and ninja install.
#
###############################################################################

INSTALL_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)install_done

# Sensible default for the classic gnu-make install path only: the standard
# make install command. Excluded for cmake/meson (via BUILD_SYSTEM) and for the
# python pip / meson-python installers, whose *_python_* INSTALL_TARGET reads
# INSTALL_ARGS itself. Gives INSTALL_ARGS a usable value so package-specific
# make routines can reference $(INSTALL_ARGS) directly.
ifeq ($(filter cmake meson,$(BUILD_SYSTEM)),)
ifeq ($(findstring python,$(INSTALL_TARGET)),)
INSTALL_ARGS ?= install DESTDIR=$(INSTALL_DIR) prefix=$(INSTALL_PREFIX)
endif
endif

ifeq ($(strip $(PRE_INSTALL_TARGET)),)
PRE_INSTALL_TARGET = pre_install_target
else
$(PRE_INSTALL_TARGET): install_dirs
endif
ifeq ($(strip $(INSTALL_TARGET)),)
INSTALL_TARGET = install_target
else
$(INSTALL_TARGET): $(PRE_INSTALL_TARGET)
endif
ifeq ($(strip $(POST_INSTALL_TARGET)),)
POST_INSTALL_TARGET = post_install_target
else
$(POST_INSTALL_TARGET): $(INSTALL_TARGET)
endif

install_msg_target:
	@$(MSG) "Installing for $(NAME)"

.PHONY: install_dirs
install_dirs: install_msg_target
	@mkdir -p $(INSTALL_DIR)/$(INSTALL_PREFIX) $(INSTALL_DIR)/$(INSTALL_PREFIX_VAR)

pre_install_target: install_msg_target install_dirs

install_target: $(PRE_INSTALL_TARGET)
	$(BUILD_RUN) $(MAKE) $(INSTALL_ARGS)

post_install_target: $(INSTALL_TARGET)

# No plist file when the stage is skipped: nothing to correct then
install_correct_lib_files: $(POST_INSTALL_TARGET)
	@[ -f "$(INSTALL_PLIST)" ] || exit 0 ; \
	for pc_file in $$(grep -e "^lib/pkgconfig/.*\.pc$$" $(INSTALL_PLIST)) ; \
	do \
	  $(MSG) "Correcting pkg-config file $${pc_file}" ; \
	  sed -e 's#=\($(INSTALL_PREFIX)\)#=$(INSTALL_DIR)\1#g' \
	      -e 's#-rpath,\([^ ,]*\)#-rpath,\1,-rpath-link,$(INSTALL_DIR)\1#g' \
	      -e 's#$$(libdir)#$${libdir}#g' \
              -i $(INSTALL_DIR)/$(INSTALL_PREFIX)/$${pc_file} ; \
	done
	@[ -f "$(INSTALL_PLIST)" ] || exit 0 ; \
	for la_file in $$(grep -e "^lib/.*\.la$$" $(INSTALL_PLIST)) ; \
	do \
	  $(MSG) "Correcting libtool file $${la_file}" ; \
	  perl -p -i -e 's#(?<!\Q$(INSTALL_DIR)\E/)$(INSTALL_PREFIX)#$(INSTALL_DIR)/$(INSTALL_PREFIX)#g' $(INSTALL_DIR)/$(INSTALL_PREFIX)/$${la_file} ; \
	done

ifeq ($(wildcard $(INSTALL_COOKIE)),)
install: $(INSTALL_COOKIE)

$(INSTALL_COOKIE): install_correct_lib_files
	$(create_target_dir)
	@touch -f $@
else
install: ;
endif
