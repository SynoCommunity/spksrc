###############################################################################
# spksrc.build/plist.mk
#
# The file list of an install ($(PKG_NAME).plist), and the PLIST it feeds (cat_PLIST).
# Included after spksrc.build/install.mk -- by spksrc.build.mk, or by an entry point that
# includes install.mk itself -- it takes its snapshot before the install and runs right after.
#
# Targets are executed in the following order:
#  $(PLIST_SNAPSHOT)                the files already there, before the install
#  pre_plist_target                 (override with PRE_PLIST_TARGET)
#  plist_target                     (override with PLIST_TARGET)
#  post_plist_target                (override with POST_PLIST_TARGET)
#
# PLIST_TARGET = nop skips both walks: for an install no PLIST reads, such as an overlay
# consumer's compiler (spksrc.overlay.mk).
#
# Variables:
#  PLIST_TRANSFORM    Command to transform PLIST (default: cat)
#
# Files:
#  $(WORK_DIR)/$(PKG_NAME).plist    The files the install added, which cat_PLIST and
#                                   install_correct_lib_files read.
###############################################################################

ifndef SPKSRC_BUILD_PLIST_MK
SPKSRC_BUILD_PLIST_MK := 1

PLIST_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)plist_done

INSTALL_PLIST = $(WORK_DIR)/$(PKG_NAME).plist
PRE_INSTALL_PLIST = $(INSTALL_PLIST).tmp

ifeq ($(strip $(PLIST_TRANSFORM)),)
PLIST_TRANSFORM = cat
endif

# Define find search path for creating plist
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
ifeq ($(lastword $(subst /, ,$(INSTALL_PREFIX))),target)
PLIST_SEARCH_PATH = $(INSTALL_DIR)/$(INSTALL_PREFIX)/../
endif
endif
ifeq ($(strip $(PLIST_SEARCH_PATH)),)
PLIST_SEARCH_PATH = $(INSTALL_DIR)/$(INSTALL_PREFIX)/
endif

ifeq ($(strip $(PRE_PLIST_TARGET)),)
PRE_PLIST_TARGET = pre_plist_target
else
$(PRE_PLIST_TARGET): $(POST_INSTALL_TARGET)
endif
ifeq ($(strip $(PLIST_TARGET)),)
PLIST_TARGET = plist_target
else
$(PLIST_TARGET): $(PRE_PLIST_TARGET)
endif
ifeq ($(strip $(POST_PLIST_TARGET)),)
POST_PLIST_TARGET = post_plist_target
else
$(POST_PLIST_TARGET): $(PLIST_TARGET)
endif

# The snapshot the install is compared with; none when the plist is skipped.
PLIST_SNAPSHOT = $(if $(filter nop,$(PLIST_TARGET)),,$(PRE_INSTALL_PLIST))

# Hooked into the install's targets: the snapshot before it, and install_correct_lib_files,
# which reads the plist, after the stage (pre_plist_target follows post_install_target).
ifneq ($(strip $(PLIST_SNAPSHOT)),)
$(PLIST_SNAPSHOT): install_dirs
$(PRE_INSTALL_TARGET): $(PLIST_SNAPSHOT)
endif
install_correct_lib_files: $(POST_PLIST_TARGET)

.PHONY: $(PRE_PLIST_TARGET) $(PLIST_TARGET) $(POST_PLIST_TARGET)

$(PRE_INSTALL_PLIST):
	$(create_target_dir)
	find $(PLIST_SEARCH_PATH) \! -type d -printf '%P\n' | sed 's?^target/??g' | sort > $@

pre_plist_target: $(POST_INSTALL_TARGET)

plist_target: $(PRE_PLIST_TARGET)
	find $(PLIST_SEARCH_PATH)/ \! -type d -printf '%P\n' | sed 's?^target/??g' | sort | \
	  diff $(PRE_INSTALL_PLIST) -  | grep '>' | sed 's?> ??g' > $(INSTALL_PLIST)

post_plist_target: $(PLIST_TARGET)

###
### When processing PLIST entries where we are re-using existing
### shared object from another spk (ex: python* or ffmpeg),
### always check that a $(PKG_NAME).plist exists as it won't
### be created when the shared build environment is being
### populated with symlinks to $(PKG_NAME)*_done
###
### CAT_PLIST_SEEN (set by the spk-side walk, spksrc.spk/copy.mk) names a directory
### of markers for the dependencies already visited: a shared dependency is walked
### once, not once per path leading to it. Unset, every path is walked as before.
###
### Build-host tools (native/) are not packaged: they contribute nothing.
###
.PHONY: cat_PLIST
ifeq ($(_SPKSRC_TREE),native)
cat_PLIST:
	@true
else
cat_PLIST:
	@for depend in $(DEPENDS) ; \
	do                          \
	  $(call dep_seen,$(CAT_PLIST_SEEN),$$depend) && continue ; \
	  $(MAKE) WORK_DIR=$(WORK_DIR) $(FWRD_ARGS) --no-print-directory -C ../../$$depend cat_PLIST || exit 1 ; \
	done
	@if [ -f PLIST ] && [ -f $(WORK_DIR)/$(PKG_NAME).plist ] ; \
	then \
	  $(PLIST_TRANSFORM) PLIST ; \
	# If there is a PLIST.auto file or if parent directory is kernel \
	elif [ -f PLIST.auto -o "$(_SPKSRC_TREE)" = "kernel" ] ; \
	then \
	  cat $(WORK_DIR)/$(PKG_NAME).plist | sort | while read -r file ; \
	  do \
	    type=$$(file --brief "$(INSTALL_DIR)/$(INSTALL_PREFIX)/$$file" | cut -d , -f1) ; \
	    case $$type in \
	       ELF*LSB[[:space:]]*executable ) echo "bin:$$file" ;; \
	                            *script* ) echo "rsc:$$file" ;; \
	                                ELF* ) echo "lib:$$file" ;; \
	            symbolic[[:space:]]link* ) echo "lnk:$$file" ;; \
	                                   * ) echo "rsc:$$file" ;; \
	    esac \
	  done \
	else \
	  $(MSG) "No PLIST for $(NAME)" >&2; \
	fi
	@touch -f $(PLIST_COOKIE)
endif

endif # SPKSRC_BUILD_PLIST_MK
