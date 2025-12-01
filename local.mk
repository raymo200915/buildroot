################################################################################
# Common function for preparing git repos (clone/fetch/checkout/submodule)
# Usage：
#   $(call PREPARE_GIT_TREE,<SRCDIR>,<GITURL>,<BRANCH>,<NAME>)
################################################################################

define PREPARE_GIT_TREE
	@echo "==== $(4) Dev Tree ===="
	@mkdir -p $(1)
	@if [ ! -d $(1)/.git ]; then \
		echo "[BR] $(4) dev tree not found. Cloning..."; \
		git clone --recursive $(2) $(1); \
	else \
		echo "[BR] $(4) dev tree exists. Fetching updates..."; \
		cd $(1) && git fetch --all --tags; \
	fi; \
	echo "[BR] Checking out $(3)..."; \
	cd $(1) && git checkout $(3); \
	echo "[BR] Updating submodules (if any)..."; \
	cd $(1) && git submodule update --init --recursive
endef

################################################################################
# Custom QEMU git repo source tree
################################################################################

CUSTOM_QEMU_SRCDIR  = $(TOPDIR)/custom/qemu-dev
CUSTOM_QEMU_GITURL  = https://gitlab.com/qemu-project/qemu.git
CUSTOM_QEMU_BRANCH  = master

# Add QEMU prepare function to the pre-rsync hooks
define CUSTOM_QEMU_PREPARE
	$(call PREPARE_GIT_TREE,$(CUSTOM_QEMU_SRCDIR),$(CUSTOM_QEMU_GITURL),$(CUSTOM_QEMU_BRANCH),QEMU)
endef
HOST_QEMU_PRE_RSYNC_HOOKS += CUSTOM_QEMU_PREPARE

# Override the original QEMU source tree
QEMU_OVERRIDE_SRCDIR = $(CUSTOM_QEMU_SRCDIR)

# -----------------------------------------------------------------------------
# Wrap ./configure，ti disable GIT_DIR
# At host-qemu configure stage,
# Buildroot does 'GIT_DIR=. PATH=... ./configure ...',
# and leads to Meson's subprojects (e.g. keycodemapdb / berkeley-softfloat-3)
# run 'git checkout' under bare repo mode and causes error:
# 'fatal: this operation must be run in a work tree'.
#
# Solve this with a configure wrapper to unset the GIT_DIR without any impact
# to other packages.
# -----------------------------------------------------------------------------
define HOST_QEMU_FIX_GITDIR_CONFIGURE_WRAPPER
	@echo "[BR] Installing host-qemu configure wrapper to ignore GIT_DIR..."
	@cd $(@D) && \
	if [ -x configure ] && [ ! -x configure.real ]; then \
		mv configure configure.real; \
		printf '%s\n' '#!/bin/sh' 'unset GIT_DIR' 'exec "$$0.real" "$$@"' > configure; \
		chmod +x configure; \
	fi
endef

# Add it to the pre-configure hooks
HOST_QEMU_PRE_CONFIGURE_HOOKS += HOST_QEMU_FIX_GITDIR_CONFIGURE_WRAPPER

################################################################################
# Custom QopenSBI git repo source tree
################################################################################

CUSTOM_OPENSBI_SRCDIR  = $(TOPDIR)/custom/opensbi-dev
CUSTOM_OPENSBI_GITURL  = https://github.com/raymo200915/opensbi.git
CUSTOM_OPENSBI_BRANCH  = dev-optee-mpxy-v6

# Add openSBI prepare function to the pre-rsync hooks
define CUSTOM_OPENSBI_PREPARE
	$(call PREPARE_GIT_TREE,$(CUSTOM_OPENSBI_SRCDIR),$(CUSTOM_OPENSBI_GITURL),$(CUSTOM_OPENSBI_BRANCH),OpenSBI)
endef
OPENSBI_PRE_RSYNC_HOOKS   += CUSTOM_OPENSBI_PREPARE

# Override the original openSBI source tree
OPENSBI_OVERRIDE_SRCDIR    = $(CUSTOM_OPENSBI_SRCDIR)

################################################################################
# Custom OP-TEE OS git repo source tree
################################################################################

CUSTOM_OPTEE_OS_SRCDIR  = $(TOPDIR)/custom/optee-os-dev
CUSTOM_OPTEE_OS_GITURL  = https://github.com/raymo200915/optee_os_riscv.git
CUSTOM_OPTEE_OS_BRANCH  = dev-optee-mpxy-v6

# Add OP-TEE OS prepare function to the pre-rsync hooks
define CUSTOM_OPTEE_OS_PREPARE
	$(call PREPARE_GIT_TREE,$(CUSTOM_OPTEE_OS_SRCDIR),$(CUSTOM_OPTEE_OS_GITURL),$(CUSTOM_OPTEE_OS_BRANCH),OP-TEE_OS)
endef
OPTEE_OS_PRE_RSYNC_HOOKS += CUSTOM_OPTEE_OS_PREPARE

# Override the original OP-TEE OS source tree
OPTEE_OS_OVERRIDE_SRCDIR  = $(CUSTOM_OPTEE_OS_SRCDIR)

################################################################################
# Info of custom components
################################################################################
$(info [BR] QEMU override enabled: $(QEMU_OVERRIDE_SRCDIR))
$(info [BR] QEMU branch: $(CUSTOM_QEMU_BRANCH))
$(info [BR] OpenSBI override enabled: $(OPENSBI_OVERRIDE_SRCDIR))
$(info [BR] OpenSBI branch: $(CUSTOM_OPENSBI_BRANCH))
$(info [BR] OP-TEE OS override enabled: $(OPTEE_OS_OVERRIDE_SRCDIR))
$(info [BR] OP-TEE OS branch: $(CUSTOM_OPTEE_OS_BRANCH))