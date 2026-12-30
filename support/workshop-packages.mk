# SPDX-License-Identifier: GPL-2.0-or-later
# Included before the package rules expand their prerequisites.
ifneq ($(notdir $(call qstrip,$(BR2_DEFCONFIG))),qemu_riscv64_virt_optee_llvm_defconfig)
$(error Workshop SDK requires qemu_riscv64_virt_optee_llvm_defconfig)
endif
ifneq ($(PACKAGE_OVERRIDE_FILE),$(TOPDIR)/local.mk)
include $(TOPDIR)/local.mk
endif

# The SDK supplies the host tools, sysroot, Linux and initial target tree.
# Keep the normal configure/build/install rules for all lab components.
override OPENSBI_FINAL_DEPENDENCIES :=
override OPTEE_OS_FINAL_DEPENDENCIES :=
override OPTEE_TEST_FINAL_DEPENDENCIES := optee-os
override UBOOT_KCONFIG_DEPENDENCIES :=
override UBOOT_FINAL_DEPENDENCIES := opensbi optee-os
override UBOOT_FINAL_DOWNLOAD_DEPENDENCIES :=
override UBOOT_FINAL_EXTRACT_DEPENDENCIES :=
override UBOOT_FINAL_PATCH_DEPENDENCIES :=
# These hooks need .config files from full builds. Their results are in the SDK.
override LINUX_TARGET_FINALIZE_HOOKS :=
override BUSYBOX_TARGET_FINALIZE_HOOKS :=
override ROOTFS_COMMON_DEPENDENCIES :=
override ROOTFS_EXT2_DEPENDENCIES := rootfs-common
override ROOTFS_TAR_DEPENDENCIES := rootfs-common

# Use a checked snapshot of dev-optee-mpxy-v5 instead of fetching U-Boot's
# complete Git history. Buildroot still extracts, configures and builds it.
override UBOOT_SITE := https://github.com/raymo200915/u-boot_riscv/archive
override UBOOT_SITE_METHOD := https
override UBOOT_SOURCE := 32bdb252fab83028768a269fb304b9356547ccbd.tar.gz
override UBOOT_HASH_FILES := $(TOPDIR)/support/workshop-uboot.hash

# Restore the SDK from the verified download after 'make clean'.
prepare: workshop-ready
.PHONY: workshop-ready
workshop-ready:
	@$(WORKSHOP_INSTALL) restore

# Fetch only on first use. Never switch a participant's branch or overwrite
# their edits on rebuild. The source trees remain in the usual custom/ paths.
define PREPARE_GIT_TREE
	@set -e; if [ ! -d "$(1)" ]; then \
		git clone --depth 1 --branch "$(3)" --recursive --shallow-submodules "$(2)" "$(1)"; \
	fi; test -f "$(1)/Makefile" || { echo "Incomplete source tree: $(1)" >&2; exit 1; }
endef

define CUSTOM_OPTEE_TEST_PREPARE
	$(call PREPARE_GIT_TREE,$(CUSTOM_OPTEE_TEST_SRCDIR),$(CUSTOM_OPTEE_TEST_GITURL),$(CUSTOM_OPTEE_TEST_BRANCH),OP-TEE Test)
endef

# U-Boot's FIT depends on external blobs that are not tracked by all
# versions of its own makefiles.
define WORKSHOP_REPACK_FIT
	rm -f $(@D)/u-boot.itb $(@D)/itb.fit.itb
endef
UBOOT_PRE_BUILD_HOOKS += WORKSHOP_REPACK_FIT

# A rebuild skips configure, where Buildroot normally records these lists.
define WORKSHOP_RECORD_FILES
	$(if $(wildcard $(@D)/.files-list.before),,@$(call pkg_size_before,$(TARGET_DIR)))
	$(if $(wildcard $(@D)/.files-list-staging.before),,@$(call pkg_size_before,$(STAGING_DIR),-staging))
	$(if $(wildcard $(@D)/.files-list-images.before),,@$(call pkg_size_before,$(BINARIES_DIR),-images))
	$(if $(wildcard $(@D)/.files-list-host.before),,@$(call pkg_size_before,$(HOST_DIR),-host))
endef
OPENSBI_PRE_BUILD_HOOKS += WORKSHOP_RECORD_FILES
OPTEE_OS_PRE_BUILD_HOOKS += WORKSHOP_RECORD_FILES
OPTEE_TEST_PRE_BUILD_HOOKS += WORKSHOP_RECORD_FILES
UBOOT_PRE_BUILD_HOOKS += WORKSHOP_RECORD_FILES
