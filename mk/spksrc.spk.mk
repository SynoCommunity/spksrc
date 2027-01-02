###############################################################################
# spksrc.spk.mk
#
# Rules to create the spk package
#   Most of the rules are imported from spksrc.*.mk files
#
# Variables:
#  ARCH                         A dedicated arch, a generic arch or 'noarch' for arch independent packages
#  SPK_NAME                     Package name
#  MAINTAINER                   Package maintainer (mandatory)
#  MAINTAINER_URL               URL of package maintainer (optional when MAINTAINER is a valid github user)
#  SPK_NAME_ARCH                (optional) arch specific spk file name (default: $(ARCH))
#  SPK_PACKAGE_ARCHS            (optional) list of archs in the spk file (default: $(ARCH) or list of archs when generic arch)
#  UNSUPPORTED_ARCHS            (optional) Unsupported archs are removed from gemeric arch list (ignored when SPK_PACKAGE_ARCHS is used)
#  REMOVE_FROM_GENERIC_ARCHS    (optional) A list of archs to be excluded from generic archs (ignored when SPK_PACKAGE_ARCHS is used)
#  SSS_SCRIPT                   (optional) Use service start stop script from given file
#  INSTALLER_SCRIPT             (optional) Use installer script from given file
#  CONF_DIR                     (optional) To provide a package specific conf folder with files (e.g. privilege file)
#  LICENSE_FILE                 (optional) Add licence from given file
#
# Internal variables used in this file:
#  NAME                         The internal name of the package.
#                               Note that all synocoummunity packages use lowercase names.
#                               This enables to have concurrent packages with synology.com, that use
#                               package names starting with upper case letters.
#                               (e.g. Mono => synology.com, mono => synocommunity.com)
#  SPK_FILE_NAME                The full spk name with folder, package name, arch, tc- and package version.
#  SPK_CONTENT                  List of files and folders that are added to package.tgz within the spk file.
#  DSM_SCRIPT_FILES             List of script files that are in the scripts folder within the spk file.
#
###############################################################################

# Configure the included makefiles
NAME = $(SPK_NAME)

ifneq ($(ARCH),)
ARCH_SUFFIX = -$(ARCH)-$(TCVERSION)
ifneq ($(ARCH),noarch)
# arch specific packages
ifneq ($(SPK_PACKAGE_ARCHS),)
SPK_ARCH = $(SPK_PACKAGE_ARCHS)
else
# GENERIC_ARCHS is only defined further down: tested when SPK_ARCH is expanded
SPK_ARCH = $(filter-out $(UNSUPPORTED_ARCHS) $(if $(filter $(ARCH),$(GENERIC_ARCHS)),$(REMOVE_FROM_GENERIC_ARCHS)),$(TC_ARCH))
endif
ifeq ($(SPK_NAME_ARCH),)
SPK_NAME_ARCH = $(ARCH)
endif
SPK_TCVERS = $(TCVERSION)
TC = syno$(ARCH_SUFFIX)
ifeq ($(strip $(REQUIRE_TOOLKIT)),1)
TK = $(TC)
endif
endif
endif


# Common makefiles
include ../../mk/spksrc.common.mk

ifeq ($(ARCH),noarch)
ifneq ($(strip $(TCVERSION)),)
# different noarch packages
SPK_ARCH = noarch
SPK_NAME_ARCH = noarch
ifeq ($(call version_ge, $(TCVERSION), 7.0),1)
ifeq ($(call version_ge, $(TCVERSION), 7.2),1)
SPK_TCVERS = dsm72
TC_OS_MIN_VER = 7.2-63134
else
SPK_TCVERS = dsm7
TC_OS_MIN_VER = 7.0-40000
endif
else ifeq ($(call version_ge, $(TCVERSION), 6.1),1)
SPK_TCVERS = dsm6
TC_OS_MIN_VER = 6.1-15047
else ifeq ($(call version_ge, $(TCVERSION), 3.0),1)
SPK_TCVERS = all
TC_OS_MIN_VER = 3.1-1594
else
SPK_TCVERS = srm
TC_OS_MIN_VER = 1.1-6931
endif
endif
endif

ifeq ($(call version_lt, ${TC_OS_MIN_VER}, 6.1)$(call version_ge, ${TC_OS_MIN_VER}, 3.0),11)
OS_MIN_VER = $(TC_OS_MIN_VER)
else
ifneq ($(strip $(OS_MIN_VER)),)
$(warning WARNING: OS_MIN_VER is forced to $(OS_MIN_VER) (default by toolchain is $(TC_OS_MIN_VER)))
else
OS_MIN_VER = $(TC_OS_MIN_VER)
endif
endif

# make keeps the blanks between a value and a comment after it, SPK_REV = 9 # unreleased
# reading "9 ": out of the package's file name and its INFO version.
SPK_VERS := $(strip $(SPK_VERS))
SPK_REV := $(strip $(SPK_REV))

SPK_FILE_NAME = $(PACKAGES_DIR)/$(SPK_NAME)_$(SPK_NAME_ARCH)-$(SPK_TCVERS)_$(SPK_VERS)-$(SPK_REV).spk

#####

# Do not initialize any environment to avoid variable leakage.
BUILD_SYSTEM = none

#####

include ../../mk/spksrc.rules/depend.mk

include ../../mk/spksrc.rules/pre-check.mk

# Even though this makefile doesn't cross compile,
# we need this to setup the cross environment.
include ../../mk/spksrc.cross/env-default.mk

include ../../mk/spksrc.rules/dependency.mk

copy: depend
include ../../mk/spksrc.wheel.mk

copy: wheel
include ../../mk/spksrc.spk/copy.mk

strip: copy
include ../../mk/spksrc.spk/strip.mk


# Scripts
DSM_SCRIPTS_DIR = $(WORK_DIR)/scripts

# Generated scripts
DSM_SCRIPT_FILES  = preinst postinst
DSM_SCRIPT_FILES += preuninst postuninst
DSM_SCRIPT_FILES += preupgrade postupgrade

# SPK specific scripts
ifneq ($(strip $(SSS_SCRIPT)),)
DSM_SCRIPT_FILES += start-stop-status

$(DSM_SCRIPTS_DIR)/start-stop-status: $(SSS_SCRIPT)
	@$(dsm_script_copy)
endif

ifneq ($(strip $(INSTALLER_SCRIPT)),)
DSM_SCRIPT_FILES += installer

$(DSM_SCRIPTS_DIR)/installer: $(INSTALLER_SCRIPT)
	@$(dsm_script_copy)
endif

SPK_CONTENT = package.tgz INFO scripts

# conf
DSM_CONF_DIR = $(WORK_DIR)/conf

ifneq ($(CONF_DIR),)
SPK_CONF_DIR = $(CONF_DIR)
endif

# Generic service scripts
include ../../mk/spksrc.service.mk

# Task Scheduler tasks created by the DSM 6 and 7 wizards (SCHEDULED_TASK_BOOTUP, _SHUTDOWN)
include ../../mk/spksrc.spk/scheduled-task.mk

icon: strip
ifneq ($(strip $(SPK_ICON)),)
include ../../mk/spksrc.spk/icon.mk
endif

ifeq ($(strip $(MAINTAINER)),)
$(error Add MAINTAINER for '$(SPK_NAME)' in spk Makefile or set default MAINTAINER in local.mk.)
endif

MAINTAINER_NAME = $(strip $(MAINTAINER))

# A GitHub login: one word of a-z, 0-9 and hyphens, no leading, trailing or doubled
# hyphen (the 39-character cap is not checked). Pure make, no fork.
_maintainer_login_chars := a b c d e f g h i j k l m n o p q r s t u v w x y z 0 1 2 3 4 5 6 7 8 9 -
_maintainer_drop_chars = $(if $(2),$(call _maintainer_drop_chars,$(subst $(firstword $(2)),,$(1)),$(wordlist 2,$(words $(2)),$(2))),$(1))
is_github_login = $(if $(and $(strip $(1)),$(if $(word 2,$(1)),,1),$(if $(call _maintainer_drop_chars,$(call lower,$(1)),$(_maintainer_login_chars)),,1),$(if $(findstring --,$(1)),,1),$(if $(filter -% %-,$(1)),,1)),1)

ifeq ($(strip $(DISABLE_GITHUB_MAINTAINER)),)
# GITHUB_TOKEN, where CI passes it, lifts the 60 requests/hour of an anonymous client. A
# failed lookup is reported, instead of silently publishing the login as the name.
_maintainer_github_user = curl -fsS -H 'Accept: application/vnd.github+json' $(if $(GITHUB_TOKEN),-H 'Authorization: Bearer $(GITHUB_TOKEN)') https://api.github.com/users/$(1) 2>/dev/null
get_github_maintainer_url = $(if $(call is_github_login,$(1)),https://github.com/$(1))
get_github_maintainer_name = $(if $(call is_github_login,$(1)),$(or $(shell $(call _maintainer_github_user,$(1)) | jq -r '.name // .login'),$(warning GitHub lookup of MAINTAINER $(1) failed: the login is used)$(1)),$(1))
else
get_github_maintainer_url = "https://github.com/SynoCommunity"
get_github_maintainer_name = $(MAINTAINER_NAME)
endif

$(WORK_DIR)/INFO: SHELL:=/bin/sh
$(WORK_DIR)/INFO:
	$(create_target_dir)
	@$(MSG) "Creating INFO file for $(SPK_NAME)"
	@if [ -z "$(SPK_ARCH)" ]; then \
	   if [ "$(ARCH)" = "noarch" ]; then \
	      echo "ERROR: 'noarch' package without TCVERSION is not supported" ; \
	      exit 1; \
	   else \
	      echo "ERROR: Arch '$(ARCH)' is not a supported architecture" ; \
	      echo " - There is no remaining arch in '$(TC_ARCH)' for unsupported archs '$(UNSUPPORTED_ARCHS)'"; \
	      exit 1; \
	   fi; \
	fi
	@echo package=\"$(SPK_NAME)\" > $@
	@echo version=\"$(SPK_VERS)-$(SPK_REV)\" >> $@
	@/bin/echo -n "description=\"" >> $@
	@/bin/echo -n "${DESCRIPTION}" | sed -e 's/\\//g' -e 's/"/\\"/g' >> $@
	@echo "\"" >> $@
	@echo $(foreach LANGUAGE, $(LANGUAGES), \
	  $(shell [ ! -z "$(DESCRIPTION_$(call upper,$(LANGUAGE)))" ] && \
	    /bin/echo -n "description_$(LANGUAGE)=\\\"" && \
	    /bin/echo -n "$(DESCRIPTION_$(call upper,$(LANGUAGE)))"  | sed -e 's/"/\\\\\\"/g' && \
	    /bin/echo -n "\\\"\\\n")) | sed -e 's/ description_/description_/g' >> $@
	@echo arch=\"$(SPK_ARCH)\" >> $@
	@echo maintainer=\"$(call get_github_maintainer_name,$(MAINTAINER_NAME))\" >> $@
ifeq ($(strip $(MAINTAINER_URL)),)
	@echo maintainer_url=\"$(call get_github_maintainer_url,$(MAINTAINER_NAME))\" >> $@
else
	@echo maintainer_url=\"$(MAINTAINER_URL)\" >> $@
endif
	@echo distributor=\"$(DISTRIBUTOR)\" >> $@
	@echo distributor_url=\"$(DISTRIBUTOR_URL)\" >> $@
ifeq ($(call version_lt, ${TC_OS_MIN_VER}, 6.1)$(call version_ge, ${TC_OS_MIN_VER}, 3.0),11)
	@echo firmware=\"$(OS_MIN_VER)\" >> $@
else
	@echo os_min_ver=\"$(OS_MIN_VER)\" >> $@
ifneq ($(strip $(OS_MAX_VER)),)
	@echo os_max_ver=\"$(OS_MAX_VER)\" >> $@
endif
endif
ifneq ($(strip $(BETA)),)
	@echo beta=\"yes\" >> $@
	@echo report_url=\"$(REPORT_URL)\" >> $@
endif
ifneq ($(strip $(HELPURL)),)
	@echo helpurl=\"$(HELPURL)\" >> $@
else
ifneq ($(strip $(HOMEPAGE)),)
	@echo helpurl=\"$(HOMEPAGE)\" >> $@
endif
endif
ifneq ($(strip $(SUPPORTURL)),)
	@echo support_url=\"$(SUPPORTURL)\" >> $@
endif
ifneq ($(strip $(INSTALL_DEP_SERVICES)),)
	@echo 'install_dep_services="$(subst ",,$(INSTALL_DEP_SERVICES))"' >> $@
endif
ifneq ($(strip $(START_DEP_SERVICES)),)
	@echo start_dep_services=\"$(START_DEP_SERVICES)\" >> $@
endif
ifneq ($(strip $(INSTUNINST_RESTART_SERVICES)),)
	@echo instuninst_restart_services=\"$(INSTUNINST_RESTART_SERVICES)\" >> $@
endif
ifneq ($(strip $(INSTALL_REPLACE_PACKAGES)),)
	@echo install_replace_packages=\"$(INSTALL_REPLACE_PACKAGES)\" >> $@
endif
ifneq ($(strip $(USE_DEPRECATED_REPLACE_MECHANISM)),)
	@echo use_deprecated_replace_mechanism=\"$(USE_DEPRECATED_REPLACE_MECHANISM)\" >> $@
endif
ifneq ($(strip $(CHECKPORT)),)
	@echo checkport=\"$(CHECKPORT)\" >> $@
endif

# for non startable (i.e. non service, cli tools only)
# as default is 'yes' we only add this value for 'no'
ifeq ($(STARTABLE),no)
ifeq ($(call version_lt, ${TC_OS_MIN_VER}, 6.1)$(call version_ge, ${TC_OS_MIN_VER}, 3.0),11)
	@echo startable=\"$(STARTABLE)\" >> $@
else
	@echo ctl_stop=\"$(STARTABLE)\" >> $@
endif
endif

ifneq ($(strip $(DISPLAY_NAME)),)
	@echo displayname=\"$(DISPLAY_NAME)\" >> $@
endif
ifneq ($(strip $(DSM_UI_DIR)),)
	@[ -d $(STAGING_DIR)/$(DSM_UI_DIR) ] && echo dsmuidir=\"$(DSM_UI_DIR)\" >> $@ || true
endif
ifneq ($(strip $(DSM_APP_NAME)),)
	@echo dsmappname=\"$(DSM_APP_NAME)\" >> $@
else
	@echo dsmappname=\"com.synocommunity.packages.$(SPK_NAME)\" >> $@
endif
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
ifneq ($(strip $(DSM_APP_PAGE)),)
	@echo dsmapppage=\"$(DSM_APP_PAGE)\" >> $@
endif
ifneq ($(strip $(DSM_APP_LAUNCH_NAME)),)
	@echo dsmapplaunchname=\"$(DSM_APP_LAUNCH_NAME)\" >> $@
endif
endif
ifneq ($(strip $(ADMIN_PROTOCOL)),)
	@echo adminprotocol=\"$(ADMIN_PROTOCOL)\" >> $@
endif
ifneq ($(strip $(ADMIN_PORT)),)
	@echo adminport=\"$(ADMIN_PORT)\" >> $@
endif
ifneq ($(strip $(ADMIN_URL)),)
	@echo adminurl=\"$(ADMIN_URL)\" >> $@
endif
ifneq ($(strip $(CHANGELOG)),)
	@echo changelog=\"$(CHANGELOG)\" >> $@
endif
ifneq ($(strip $(SPK_DEPENDS)),)
	@echo 'install_dep_packages="$(subst ",,$(SPK_DEPENDS))"' >> $@
endif
ifneq ($(strip $(CONF_DIR)),)
	@echo support_conf_folder=\"yes\" >> $@
endif
ifneq ($(strip $(SPK_CONFLICT)),)
	@echo install_conflict_packages=\"$(SPK_CONFLICT)\" >> $@
endif
	@echo checksum=\"$$(md5sum $(WORK_DIR)/package.tgz | cut -d" " -f1)\" >> $@

ifneq ($(strip $(DEBUG)),)
INSTALLER_OUTPUT = >> /root/$${PACKAGE}-$${SYNOPKG_PKG_STATUS}.log 2>&1
else
INSTALLER_OUTPUT = > $$SYNOPKG_TEMP_LOGFILE
endif

# Wizard
DSM_WIZARDS_DIR = $(WORK_DIR)/WIZARD_UIFILES

ifneq ($(strip $(WIZARDS_TEMPLATES_DIR)),)
WIZARDS_DIR = $(WORK_DIR)/generated-wizards
endif
ifneq ($(WIZARDS_DIR),)
# export working wizards dir to the shell for use later at compile-time
export SPKSRC_WIZARDS_DIR=$(WIZARDS_DIR)
endif

# License
DSM_LICENSE_FILE = $(WORK_DIR)/LICENSE

DSM_LICENSE =
ifneq ($(LICENSE_FILE),)
DSM_LICENSE = $(DSM_LICENSE_FILE)
endif

define dsm_resource_copy
$(create_target_dir)
$(MSG) "Creating $@"
cp $< $@
chmod 644 $@
endef

$(DSM_LICENSE_FILE): $(LICENSE_FILE)
	@echo $@
	@$(dsm_resource_copy)

### Packaging rules

# SOURCE_DATE_EPOCH is the reproducible-builds.org standard name, which is why tar, gzip
# and ImageMagick all honour it. Last commit touching the package: a revision, not a run.
# Assigned immediately, and only when unset: an exported recursive variable is
# re-expanded for every process make starts, which would run git log each time.
ifeq ($(origin SOURCE_DATE_EPOCH),undefined)
SOURCE_DATE_EPOCH := $(or $(shell git log -1 --format=%ct -- $(CURDIR) 2>/dev/null),\
                          $(shell date -r $(firstword $(wildcard $(CURDIR)/Makefile)) +%s 2>/dev/null))
endif
export SOURCE_DATE_EPOCH

# --sort=name because tar otherwise takes the directory order, --mtime because it
# otherwise takes each file's own date. gzip needs only -n, ImageMagick reads the variable.
TAR_REPRODUCIBLE = --sort=name --mtime=@$(SOURCE_DATE_EPOCH) --owner=root --group=root
$(WORK_DIR)/package.tgz: icon service
	$(create_target_dir)
	@[ -f $@ ] && rm $@ || true
	# --sort=name and gzip -n: without them the archive carries the directory order
	# and the time of the run, so two identical builds differ byte for byte.
	(cd $(STAGING_DIR) && find . -mindepth 1 -maxdepth 1 -not -empty | tar cpf - $(TAR_REPRODUCIBLE) --files-from=/dev/stdin | gzip -n > $@)

DSM_SCRIPTS = $(addprefix $(DSM_SCRIPTS_DIR)/,$(DSM_SCRIPT_FILES))

define dsm_script_redirect
$(create_target_dir)
$(MSG) "Creating $@"
echo '#!/bin/sh' > $@
echo '. $$(dirname $$0)/installer' >> $@
echo '$$(basename $$0) $(INSTALLER_OUTPUT)' >> $@
chmod 755 $@
endef

define dsm_script_copy
$(create_target_dir)
$(MSG) "Creating $@"
cp $< $@
chmod 755 $@
endef

$(DSM_SCRIPTS_DIR)/preinst:
	@$(dsm_script_redirect)
$(DSM_SCRIPTS_DIR)/postinst:
	@$(dsm_script_redirect)
$(DSM_SCRIPTS_DIR)/preuninst:
	@$(dsm_script_redirect)
$(DSM_SCRIPTS_DIR)/postuninst:
	@$(dsm_script_redirect)
$(DSM_SCRIPTS_DIR)/preupgrade:
	@$(dsm_script_redirect)
$(DSM_SCRIPTS_DIR)/postupgrade:
	@$(dsm_script_redirect)

# Package Icons
.PHONY: icons
icons:
ifneq ($(strip $(SPK_ICON)),)
	$(create_target_dir)
	@$(MSG) "Creating PACKAGE_ICON.PNG for $(SPK_NAME)"
ifneq ($(call version_ge, ${TCVERSION}, 7.0),1)
	(convert $(SPK_ICON) -resize 72x72 -strip -sharpen 0x2 - > $(WORK_DIR)/PACKAGE_ICON.PNG)
else
	(convert $(SPK_ICON) -resize 64x64 -strip -sharpen 0x2 - > $(WORK_DIR)/PACKAGE_ICON.PNG)
endif
	@$(MSG) "Creating PACKAGE_ICON_256.PNG for $(SPK_NAME)"
	(convert $(SPK_ICON) -resize 256x256 -strip -sharpen 0x2 - > $(WORK_DIR)/PACKAGE_ICON_256.PNG)
	$(eval SPK_CONTENT += PACKAGE_ICON.PNG PACKAGE_ICON_256.PNG)
endif

.PHONY: info-checksum
info-checksum:
	@$(MSG) "Creating checksum for $(SPK_NAME)"
	@# `sed -i` rewrites INFO every time, which makes it newer than the .spk and forces a
	@# repackage even when the checksum is the same. Compare first.
	@_sum=$$(md5sum $(WORK_DIR)/package.tgz | cut -d" " -f1) ; \
	 grep -q "checksum=\"$${_sum}\"" $(WORK_DIR)/INFO 2>/dev/null || \
	 sed -i -e "s|checksum=\".*|checksum=\"$${_sum}\"|g" $(WORK_DIR)/INFO


# file names to be used with "find" command
WIZARD_FILE_NAMES  =     -name "install_uifile" 
WIZARD_FILE_NAMES += -or -name "install_uifile_???" 
WIZARD_FILE_NAMES += -or -name "install_uifile.sh"
WIZARD_FILE_NAMES += -or -name "install_uifile_???.sh"
WIZARD_FILE_NAMES += -or -name "upgrade_uifile"
WIZARD_FILE_NAMES += -or -name "upgrade_uifile_???"
WIZARD_FILE_NAMES += -or -name "upgrade_uifile.sh"
WIZARD_FILE_NAMES += -or -name "upgrade_uifile_???.sh"
WIZARD_FILE_NAMES += -or -name "uninstall_uifile"
WIZARD_FILE_NAMES += -or -name "uninstall_uifile_???"
WIZARD_FILE_NAMES += -or -name "uninstall_uifile.sh"
WIZARD_FILE_NAMES += -or -name "uninstall_uifile_???.sh"


.PHONY: wizards
wizards:
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
	@$(MSG) "Create default DSM7 uninstall wizard"
	@mkdir -p $(DSM_WIZARDS_DIR)
	@find $(MKDIR)/wizard -maxdepth 1 -type f -and \( -name "uninstall_uifile" -or -name "uninstall_uifile_???" \) -print -exec cp -f {} $(DSM_WIZARDS_DIR) \;
ifeq ($(strip $(WIZARDS_DIR)),)
	$(eval SPK_CONTENT += WIZARD_UIFILES)
endif
endif
ifneq ($(strip $(WIZARDS_TEMPLATES_DIR)),)
	@$(MSG) "Generate DSM Wizards from templates"
	@mkdir -p $(WIZARDS_DIR)
	$(eval IS_DSM_6_OR_GREATER = $(if $(filter 1,$(call version_ge, $(TCVERSION), 6.0)),true,false))
	$(eval IS_DSM_7_OR_GREATER = $(if $(filter 1,$(call version_ge, $(TCVERSION), 7.0)),true,false))
	$(eval IS_DSM_7 = $(IS_DSM_7_OR_GREATER))
	$(eval IS_DSM_6 = $(if $(filter true,$(IS_DSM_6_OR_GREATER)),$(if $(filter true,$(IS_DSM_7)),false,true),false))
	@for template in $(shell find $(WIZARDS_TEMPLATES_DIR) -maxdepth 1 -type f -and \( $(WIZARD_FILE_NAMES) \) -print); do \
		template_filename="$$(basename $${template})"; \
		template_name="$${template_filename%.*}"; \
		if [ "$${template_name}" = "$${template_filename}" ]; then \
			template_suffix=; \
		else \
			template_suffix=".$${template_filename##*.}"; \
		fi; \
		template_file_path="$(WIZARDS_TEMPLATES_DIR)/$${template_filename}"; \
		for suffix in '' $(patsubst %,_%,$(LANGUAGES)) ; do \
			template_file_localization_data_path="$(WIZARDS_TEMPLATES_DIR)/$${template_name}$${suffix}.yml"; \
			output_file="$(WIZARDS_DIR)/$${template_name}$${suffix}$${template_suffix}"; \
			if [ -f "$${template_file_localization_data_path}" ]; then \
				{ \
					echo "IS_DSM_6_OR_GREATER: $(IS_DSM_6_OR_GREATER)"; \
					echo "IS_DSM_6: $(IS_DSM_6)"; \
					echo "IS_DSM_7_OR_GREATER: $(IS_DSM_7_OR_GREATER)"; \
					echo "IS_DSM_7: $(IS_DSM_7)"; \
					cat "$${template_file_localization_data_path}"; \
				} | mustache - "$${template_file_path}" >"$${output_file}"; \
				if [ "$${template_suffix}" = "" ]; then \
					jq_failed=0; \
					errors=$$(jq . "$${output_file}" 2>&1) || jq_failed=1; \
					if [ "$${jq_failed}" != "0" ]; then \
						echo "Invalid wizard file generated $${output_file}:"; \
						echo "$${errors}"; \
						exit 1; \
					fi; \
				fi; \
			fi; \
		done; \
	done
endif
ifneq ($(strip $(WIZARDS_DIR)),)
	@$(MSG) "Create DSM Wizards"
	$(eval SPK_CONTENT += WIZARD_UIFILES)
	@mkdir -p $(DSM_WIZARDS_DIR)
	@find $${SPKSRC_WIZARDS_DIR} -maxdepth 1 -type f -and \( $(WIZARD_FILE_NAMES) \) -print -exec cp -f {} $(DSM_WIZARDS_DIR) \;
	@if [ -f "$(DSM_WIZARDS_DIR)/uninstall_uifile.sh" ] && [ -f "$(DSM_WIZARDS_DIR)/uninstall_uifile" ]; then \
		rm "$(DSM_WIZARDS_DIR)/uninstall_uifile"; \
	fi
	@if [ -d "$(WIZARDS_DIR)$(TCVERSION)" ]; then \
	   $(MSG) "Create DSM Version specific Wizards: $(WIZARDS_DIR)$(TCVERSION)"; \
	   find $${SPKSRC_WIZARDS_DIR}$(TCVERSION) -maxdepth 1 -type f -and \( $(WIZARD_FILE_NAMES) \) -print -exec cp -f {} $(DSM_WIZARDS_DIR) \; ;\
	fi
	@if [ -d "$(DSM_WIZARDS_DIR)" ]; then \
	   find $(DSM_WIZARDS_DIR) -maxdepth 1 -type f -not -name "*.sh" -print -exec chmod 0644 {} \; ;\
	   find $(DSM_WIZARDS_DIR) -maxdepth 1 -type f -name "*.sh" -print -exec chmod 0755 {} \; ;\
	fi
endif
ifdef scheduled_task_wizards
	$(if $(filter WIZARD_UIFILES,$(SPK_CONTENT)),,$(eval SPK_CONTENT += WIZARD_UIFILES))
	$(scheduled_task_wizards)
endif

.PHONY: conf
conf:
ifneq ($(strip $(CONF_DIR)),)
	@$(MSG) "Preparing conf"
	@mkdir -p $(DSM_CONF_DIR)
	@find $(SPK_CONF_DIR) -maxdepth 1 -type f -print -exec cp -f {} $(DSM_CONF_DIR) \;
	@find $(DSM_CONF_DIR) -maxdepth 1 -type f -print -exec chmod 0644 {} \;
ifneq ($(findstring conf,$(SPK_CONTENT)),conf)
SPK_CONTENT += conf
endif
endif

ifneq ($(strip $(DSM_LICENSE)),)
SPK_CONTENT += LICENSE
endif

# Its files are .PHONY on purpose, so make stops seeing them as files and repackaged every
# run. Keep the regeneration; let a digest of what actually goes in decide instead.
.PHONY: spk-md5sum
spk-md5sum: $(WORK_DIR)/package.tgz $(WORK_DIR)/INFO info-checksum icons service $(DSM_SCRIPTS) wizards $(DSM_LICENSE) conf
	@cd $(WORK_DIR) && find $(SPK_CONTENT) -type f 2>/dev/null | sort | xargs -r md5sum | md5sum > .md5sum_done.new
	@if cmp -s $(WORK_DIR)/.md5sum_done.new $(WORK_DIR)/.md5sum_done ; then \
	   rm -f $(WORK_DIR)/.md5sum_done.new ; \
	 else \
	   mv -f $(WORK_DIR)/.md5sum_done.new $(WORK_DIR)/.md5sum_done ; \
	 fi

$(WORK_DIR)/.md5sum_done: spk-md5sum ;

$(SPK_FILE_NAME): $(WORK_DIR)/.md5sum_done
	$(create_target_dir)
	(cd $(WORK_DIR) && tar cpf $@ $(TAR_REPRODUCIBLE) $(SPK_CONTENT))

package: $(SPK_FILE_NAME)

# -----------------------------------------------------------------------------
# Stage1: Toolchain (MANDATORY) + Toolkit (OPTIONAL) bootstrap
# -----------------------------------------------------------------------------
TCVARS_DONE := $(WORK_DIR)/.stage1-tcvars_done
TKVARS_DONE := $(WORK_DIR)/.stage1-tkvars_done

.PHONY: spk-stage1
# spk-meta-source (the meta SOURCE build loop) lives in spksrc.rules/dependency.mk
spk-stage1: $(TCVARS_DONE) $(TKVARS_DONE) spk-meta-source

ifneq ($(strip $(TC)),)
$(TCVARS_DONE):
	@$(MAKE) WORK_DIR=$(TC_WORK_DIR) $(FWRD_ARGS) --no-print-directory -C ../../toolchain/$(TC) toolchain
	@$(MAKE) WORK_DIR=$(WORK_DIR) $(FWRD_ARGS) --no-print-directory -C ../../toolchain/$(TC) tcvars
else
$(TCVARS_DONE): ;
endif

# $(TK) is only being set if REQUIRE_TOOLKIT=1
ifneq ($(strip $(TK)),)
$(TKVARS_DONE):
	@$(MAKE) WORK_DIR=$(TK_WORK_DIR) $(FWRD_ARGS) --no-print-directory -C ../../toolkit/$(TK) toolkit
	@$(MAKE) WORK_DIR=$(WORK_DIR) $(FWRD_ARGS) --no-print-directory -C ../../toolkit/$(TK) tkvars
else
$(TKVARS_DONE): ;
endif

# -----------------------------------------------------------------------------
# Stage2: Define package as a real target that does the work
# -----------------------------------------------------------------------------
.PHONY: spk-stage2
spk-stage2: package

all:
	$(call RUNLOG,spk-stage1)
	$(call RUNLOG,spk-stage2)


### spk-specific clean rules

# Remove work-*/<pkgname>* directories while keeping
# work-*/.<pkgname>*|<pkgname>.plist status files
# This is in order to resolve: 
#    System.IO.IOException: No space left on device
# when building online thru github-action, in particular
# for "packages-to-keep" such as python* and ffmpeg*
clean-source: SHELL:=/bin/bash
clean-source: spkclean
	@make --no-print-directory dependency-flat | sort -u | grep cross/ | while read depend ; do \
	   makefile="../../$${depend}/Makefile" ; \
	   pkgdirstr=$$(grep ^PKG_DIR $${makefile} || true) ; \
	   pkgdir=$$(echo $${pkgdirstr#*=} | cut -f1 -d- | sed -s 's/[\)]/ /g' | sed -s 's/[\$$\(\)]//g' | cut -f1 -d' ' | xargs) ; \
	   if [ ! "$${pkgdirstr}" ]; then \
	      continue ; \
	   elif echo "$${pkgdir}" | grep -Eq '^(PKG_|DIST)'; then \
	      pkgdirstr=$$(grep ^$${pkgdir} $${makefile}) ; \
	      pkgdir=$$(echo $${pkgdirstr#*=} | xargs) ; \
	   fi ; \
	   #echo "depend: [$${depend}] - pkgdir: [$${pkgdir}]" ; \
	   find work-*/$${pkgdir}[-_]* -maxdepth 0 -type d 2>/dev/null | while read sourcedir ; do \
	      echo "rm -fr $$sourcedir" ; \
	      find $${sourcedir}/. -mindepth 1 -maxdepth 2 -exec rm -fr {} \; 2>/dev/null || true ; \
	   done ; \
	done

spkclean:
	rm -fr work-*/.copy_done \
	       work-*/.dependency_done \
	       work-*/depend-*.mk \
	       work-*/depends \
	       work-*/.icon_done \
	       work-*/.md5sum_done* \
	       work-*/.PLIST \
	       work-*/.DEPEND \
	       work-*/.strip_done \
	       work-*/.stage0-bootstrap_done \
	       work-*/.stage1-tcvars_done \
	       work-*/.stage1-tkvars_done \
	       work-*/.wheel_done \
	       work-*/conf \
	       work-*/scripts \
	       work-*/staging \
	       work-*/tc_vars*.mk \
	       work-*/tc_vars.cmake \
	       work-*/tc_vars.meson-* \
	       work-*/package.tgz \
	       work-*/INFO \
	       work-*/PLIST \
	       work-*/PLIST.tmp \
	       work-*/PACKAGE_ICON* \
	       work-*/WIZARD_UIFILES

wheelclean: SHELL:=/bin/bash
wheelclean: spkclean
	rm -fr work*/.wheel_done \
	       work*/.wheel_*_done \
	       work-*/wheelhouse \
	       work-*/logs/wheel-*.log \
	       work-*/install/var/packages/**/target/share/wheelhouse
	@make --no-print-directory dependency-flat | sort -u | grep '\(cross\|python\)/' | while read depend ; do \
	   makefile="../../$${depend}/Makefile" ; \
	   if grep -q 'spksrc\.python-wheel\(-meson\)\?\.mk' $${makefile} ; then \
	      pkgvers=$$(grep ^PKG_VERS $${makefile} | cut -d= -f2 | xargs) ; \
	      pkgname=$$(grep ^PKG_NAME $${makefile} | cut -d= -f2 | xargs) ; \
	      pkgname=$${pkgname//\$$\(PKG_VERS\)/$${pkgvers}} ; \
	      echo -ne "rm -fr work-*/$${pkgname}* \\ \\n       work-*/.$${pkgname}-* \\n" ; \
	      rm -fr work-*/$${pkgname}* \
                     work-*/.$${pkgname}-* ; \
	   fi ; \
	done

wheelclean-%: spkclean
	rm -f work-*/.wheel_done \
	      work-*/wheelhouse/$*-*.whl
	@# $* is <name>-<version>, as in the cookies; the log goes by the name
	wheel="$*" ; rm -f work-*/logs/wheel-$${wheel%-*}.log
	find work-* -type f -regex '.*\.wheel_\(download\|compile\|install\)-$*_done' -exec rm -f {} \;

wheelcleancache:
	rm -fr work-*/pip

wheelcleanall: wheelcleancache wheelclean
	rm -fr ../../distrib/pip

crossenvclean: wheelclean
	rm -fr work-*/crossenv*
	rm -fr work-*/.crossenv-*_done
	rm -f work-*/logs/crossenv-*.log

crossenvcleanall: wheelcleanall crossenvclean

pythonclean: wheelcleanall
	rm -fr work-*/.[Pp]ython*-install_done \
	rm -fr work-*/crossenv

pythoncleanall: pythonclean
	rm -fr work-*/[Pp]ython* work-*/.python*

### For managing make all-<supported|latest>
include ../../mk/spksrc.rules/supported.mk

### For managing make publish-all-<supported|latest>
include ../../mk/spksrc.spk/publish.mk

###
