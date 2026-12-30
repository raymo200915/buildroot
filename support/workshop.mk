# SPDX-License-Identifier: GPL-2.0-or-later
WORKSHOP_ARCHIVE := workshop-2027.1-x86_64.tar.zst
WORKSHOP_CACHE := $(if $(BR2_DL_DIR),$(BR2_DL_DIR),$(TOPDIR)/dl)/workshop
WORKSHOP_INSTALL = support/scripts/install-workshop-sdk.sh "$(BASE_DIR)" "$(WORKSHOP_CACHE)" "$(WORKSHOP_ARCHIVE)"

.PHONY: workshop-deps workshop-sdk
workshop-deps:
	$(WORKSHOP_INSTALL) setup

workshop-sdk:
	support/scripts/create-workshop-sdk.sh "$(BASE_DIR)" "$(BASE_DIR)/images/$(WORKSHOP_ARCHIVE)"

# The opt-in belongs to the output directory, independent of .config.
ifneq ($(wildcard $(BASE_DIR)/.workshop-sdk),)
WORKSHOP_ENABLED := y
# Only optee-test needs CMake. Its minimum version is 3.5.
BR2_CMAKE := /usr/bin/cmake
export CCACHE_DISABLE := 1
unexport LD_LIBRARY_PATH PYTHONPATH PYTHONHOME
endif
