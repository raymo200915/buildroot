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

CUSTOM_QEMU_SRCDIR  = $(TOPDIR)/custom/qemu
CUSTOM_QEMU_GITURL  = https://github.com/raymo200915/qemu.git
CUSTOM_QEMU_BRANCH  = rp016_m1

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
# Custom OpenSBI git repo source tree
################################################################################

CUSTOM_OPENSBI_SRCDIR  = $(TOPDIR)/custom/opensbi
CUSTOM_OPENSBI_GITURL  = https://github.com/raymo200915/opensbi.git
CUSTOM_OPENSBI_BRANCH  = rp022-m6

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

CUSTOM_OPTEE_OS_SRCDIR  = $(TOPDIR)/custom/optee-os
CUSTOM_OPTEE_OS_GITURL  = https://github.com/raymo200915/optee_os.git
CUSTOM_OPTEE_OS_BRANCH  = riscv-summit-na-2027

# Add OP-TEE OS prepare function to the pre-rsync hooks
define CUSTOM_OPTEE_OS_PREPARE
	$(call PREPARE_GIT_TREE,$(CUSTOM_OPTEE_OS_SRCDIR),$(CUSTOM_OPTEE_OS_GITURL),$(CUSTOM_OPTEE_OS_BRANCH),OP-TEE_OS)
endef
OPTEE_OS_PRE_RSYNC_HOOKS += CUSTOM_OPTEE_OS_PREPARE

# Override the original OP-TEE OS source tree
OPTEE_OS_OVERRIDE_SRCDIR  = $(CUSTOM_OPTEE_OS_SRCDIR)

################################################################################
# Custom OP-TEE test git repo source tree
################################################################################

CUSTOM_OPTEE_TEST_SRCDIR  = $(TOPDIR)/custom/optee-test
CUSTOM_OPTEE_TEST_GITURL  = https://github.com/raymo200915/optee_test.git
CUSTOM_OPTEE_TEST_BRANCH  = rp022-m6
CUSTOM_OPTEE_TEST_BASE    = origin/master

# Keep the development branch when it already exists locally. On the first
# use, create it from the upstream master branch.
define CUSTOM_OPTEE_TEST_PREPARE
	@echo "==== OP-TEE Test Dev Tree ===="
	@mkdir -p $(CUSTOM_OPTEE_TEST_SRCDIR)
	@if [ ! -d $(CUSTOM_OPTEE_TEST_SRCDIR)/.git ]; then \
		echo "[BR] OP-TEE test dev tree not found. Cloning..."; \
		git clone --recursive $(CUSTOM_OPTEE_TEST_GITURL) $(CUSTOM_OPTEE_TEST_SRCDIR); \
	else \
		echo "[BR] OP-TEE test dev tree exists. Fetching updates..."; \
		cd $(CUSTOM_OPTEE_TEST_SRCDIR) && git fetch --all --tags; \
	fi; \
	if git -C $(CUSTOM_OPTEE_TEST_SRCDIR) show-ref --verify --quiet \
		refs/heads/$(CUSTOM_OPTEE_TEST_BRANCH); then \
		git -C $(CUSTOM_OPTEE_TEST_SRCDIR) checkout $(CUSTOM_OPTEE_TEST_BRANCH); \
	elif git -C $(CUSTOM_OPTEE_TEST_SRCDIR) show-ref --verify --quiet \
		refs/remotes/origin/$(CUSTOM_OPTEE_TEST_BRANCH); then \
		git -C $(CUSTOM_OPTEE_TEST_SRCDIR) checkout --track -b \
			$(CUSTOM_OPTEE_TEST_BRANCH) \
			origin/$(CUSTOM_OPTEE_TEST_BRANCH); \
	else \
		git -C $(CUSTOM_OPTEE_TEST_SRCDIR) checkout -b $(CUSTOM_OPTEE_TEST_BRANCH) \
			$(CUSTOM_OPTEE_TEST_BASE); \
	fi; \
	git -C $(CUSTOM_OPTEE_TEST_SRCDIR) submodule update --init --recursive
endef
OPTEE_TEST_PRE_RSYNC_HOOKS += CUSTOM_OPTEE_TEST_PREPARE

# Override the released optee_test tarball with the development tree.
OPTEE_TEST_OVERRIDE_SRCDIR = $(CUSTOM_OPTEE_TEST_SRCDIR)

################################################################################
# Bare-metal application git repo source tree
################################################################################

CUSTOM_BM_APP_SRCDIR  = $(TOPDIR)/custom/bm-app
CUSTOM_BM_APP_GITURL  = https://github.com/raymo200915/riscv-bm-app.git
CUSTOM_BM_APP_BRANCH  = rp016_m3_virq_v2

define CUSTOM_BM_APP_PREPARE
	$(call PREPARE_GIT_TREE,$(CUSTOM_BM_APP_SRCDIR),$(CUSTOM_BM_APP_GITURL),$(CUSTOM_BM_APP_BRANCH),BM_APP)
endef

define CUSTOM_BM_APP_BUILD
	@echo "[BR] Building bare-metal app from $(CUSTOM_BM_APP_SRCDIR)..."
	$(MAKE) -C $(CUSTOM_BM_APP_SRCDIR) CROSS_COMPILE=$(TARGET_CROSS) BM_LOADER_MODE=y
	@cp $(CUSTOM_BM_APP_SRCDIR)/bm-app.elf $(BINARIES_DIR)/bm-app.elf
	@cp $(CUSTOM_BM_APP_SRCDIR)/bm-app.bin $(BINARIES_DIR)/bm-app.bin
endef

define CUSTOM_BM_APP_SCRIPT
	@echo "[BR] Generating start-qemu-bm.sh..."
	@{ \
	    printf '#!/bin/sh\n\n'; \
	    printf 'BINARIES_DIR="$${0%%/*}/"\n\n'; \
	    printf 'cd "$${BINARIES_DIR}"\n\n'; \
	    printf 'mode_serial=true\n'; \
	    printf 'mode_sys_qemu=false\n\n'; \
	    printf 'if $${mode_serial}; then\n'; \
	    printf "    EXTRA_ARGS='-nographic'\n"; \
	    printf 'else\n'; \
	    printf "    EXTRA_ARGS=''\n"; \
	    printf 'fi\n\n'; \
	    printf 'if ! $${mode_sys_qemu}; then\n'; \
	    printf '    export PATH="%s/bin:$${PATH}"\n' "$(HOST_DIR)"; \
	    printf 'fi\n\n'; \
	    printf 'qemu-system-riscv64 \\\n'; \
	    printf '    -M virt \\\n'; \
	    printf '    -cpu rv64,zkr=on \\\n'; \
	    printf '    -m 4096 \\\n'; \
	    printf '    -smp 2 \\\n'; \
	    printf '    -nographic \\\n'; \
	    printf '    -bios fw_jump.bin \\\n'; \
	    printf '    -kernel bm-app.elf \\\n'; \
	    printf '    -serial mon:stdio \\\n'; \
	    printf '    $${EXTRA_ARGS} "$$@"\n'; \
	} > $(BINARIES_DIR)/start-qemu-bm.sh
	@chmod +x $(BINARIES_DIR)/start-qemu-bm.sh
endef

define CUSTOM_KERNEL_SCRIPT
	@echo "[BR] Generating start-qemu-kernel.sh..."
	@{ \
	    printf '#!/bin/sh\n\n'; \
	    printf 'BINARIES_DIR="$${0%%/*}/"\n\n'; \
	    printf 'cd "$${BINARIES_DIR}"\n\n'; \
	    printf 'mode_serial=true\n'; \
	    printf 'mode_sys_qemu=false\n\n'; \
	    printf 'if $${mode_serial}; then\n'; \
	    printf "    EXTRA_ARGS='-nographic'\n"; \
	    printf 'else\n'; \
	    printf "    EXTRA_ARGS=''\n"; \
	    printf 'fi\n\n'; \
	    printf 'if ! $${mode_sys_qemu}; then\n'; \
	    printf '    export PATH="%s/bin:$${PATH}"\n' "$(HOST_DIR)"; \
	    printf 'fi\n\n'; \
	    printf 'qemu-system-riscv64 \\\n'; \
	    printf '    -M virt,aia=aplic \\\n'; \
	    printf '    -cpu rv64,zkr=on \\\n'; \
	    printf '    -m 4096 \\\n'; \
	    printf '    -smp 2 \\\n'; \
	    printf '    -nographic \\\n'; \
	    printf '    -bios fw_jump.bin \\\n'; \
	    printf '    -kernel Image \\\n'; \
	    printf '    -device virtio-blk-device,drive=hd0 \\\n'; \
	    printf '    -drive if=none,format=raw,file=sdcard.img,id=hd0 \\\n'; \
	    printf '    -device virtio-serial-device \\\n'; \
	    printf '    -chardev socket,id=vc0,host=127.0.0.1,port=64321,server=on,wait=on \\\n'; \
	    printf '    -device virtconsole,chardev=vc0 \\\n'; \
	    printf '    -chardev socket,id=vc1,host=127.0.0.1,port=64322,server=on,wait=off \\\n'; \
	    printf '    -device virtconsole,chardev=vc1 \\\n'; \
	    printf '    -device virtio-net-pci,netdev=net0 \\\n'; \
	    printf '    -netdev user,id=net0,hostfwd=tcp::2200-:22 \\\n'; \
	    printf '    -append \"console=hvc0 root=/dev/vda1 rw rootwait\" \\\n'; \
	    printf '    $${EXTRA_ARGS} "$$@"\n'; \
	} > $(BINARIES_DIR)/start-qemu-kernel.sh
	@chmod +x $(BINARIES_DIR)/start-qemu-kernel.sh
endef

define CUSTOM_QEMU_SCRIPT
	@echo "[BR] Generating start-qemu-$(1).sh..."
	@{ \
	    printf '#!/bin/sh\n\n'; \
	    printf 'BINARIES_DIR="$${0%%/*}/"\n\n'; \
	    printf 'cd "$${BINARIES_DIR}"\n\n'; \
	    printf 'mode_serial=true\n'; \
	    printf 'mode_sys_qemu=false\n\n'; \
	    printf 'if $${mode_serial}; then\n'; \
	    printf "    EXTRA_ARGS='-nographic'\n"; \
	    printf 'else\n'; \
	    printf "    EXTRA_ARGS=''\n"; \
	    printf 'fi\n\n'; \
	    printf 'if ! $${mode_sys_qemu}; then\n'; \
	    printf '    export PATH="%s/bin:$${PATH}"\n' "$(HOST_DIR)"; \
	    printf 'fi\n\n'; \
	    printf 'qemu-system-riscv64 \\\n'; \
	    printf '    -machine virt \\\n'; \
	    printf '    -cpu rv64,$(2) \\\n'; \
	    printf '    -m 4096 \\\n'; \
	    printf '    -smp 2 \\\n'; \
	    printf '    -dtb qemu_rv64_virt_domain.dtb \\\n'; \
	    printf '    -semihosting-config enable=on,target=native \\\n'; \
	    printf '    -serial tcp:127.0.0.1:64320,server \\\n'; \
	    printf '    -bios u-boot-spl \\\n'; \
	    printf '    -device loader,file=u-boot.itb,addr=0x80200000 \\\n'; \
	    printf '    -device virtio-blk-device,drive=hd0 \\\n'; \
	    printf '    -drive format=raw,file=sdcard.img,id=hd0,if=none \\\n'; \
	    printf '    -device virtio-net-pci,netdev=net0 \\\n'; \
	    printf '    -netdev user,id=net0,hostfwd=tcp::2200-:22 \\\n'; \
	    printf '    -nographic \\\n'; \
	    printf '    $${EXTRA_ARGS} "$$@"\n'; \
	} > $(BINARIES_DIR)/start-qemu-$(1).sh
	@chmod +x $(BINARIES_DIR)/start-qemu-$(1).sh
endef

define CUSTOM_VECTOR_SCRIPT
	$(call CUSTOM_QEMU_SCRIPT,vector,zkr=on$(comma)v=true$(comma)zvkng=true$(comma)zvbb=true)
endef

define CUSTOM_LPAD_SCRIPT
	$(call CUSTOM_QEMU_SCRIPT,lpad,zicfilp=true$(comma)smepmp=true$(comma)zkr=on)
endef

define CUSTOM_LPAD_VECTOR_SCRIPT
	$(call CUSTOM_QEMU_SCRIPT,lpad-vector,zicfilp=true$(comma)smepmp=true$(comma)zkr=on$(comma)v=true$(comma)zvkng=true$(comma)zvbb=true)
endef

define CUSTOM_BM_APP_KERNEL_SCRIPT
	@echo "[BR] Generating start-qemu-bm-kernel.sh..."
	@{ \
	    printf '#!/bin/sh\n\n'; \
	    printf 'BINARIES_DIR="$${0%%/*}/"\n'; \
	    printf 'CONFIG_DIR="$$(cd "$${BINARIES_DIR}../../" && pwd)"\n\n'; \
	    printf 'cd "$${BINARIES_DIR}"\n\n'; \
	    printf 'mode_serial=true\n'; \
	    printf 'mode_sys_qemu=false\n\n'; \
	    printf 'if $${mode_serial}; then\n'; \
	    printf "    EXTRA_ARGS='-nographic'\n"; \
	    printf 'else\n'; \
	    printf "    EXTRA_ARGS=''\n"; \
	    printf 'fi\n\n'; \
	    printf 'if ! $${mode_sys_qemu}; then\n'; \
	    printf '    export PATH="%s/bin:$${PATH}"\n' "$(HOST_DIR)"; \
	    printf 'fi\n\n'; \
	    printf 'qemu-system-riscv64 \\\n'; \
	    printf '    -M virt,aia=aplic \\\n'; \
	    printf '    -cpu rv64,zkr=on \\\n'; \
	    printf '    -m 4096 \\\n'; \
	    printf '    -smp 4 \\\n'; \
	    printf '    -machine dumpdtb=qemu_linux_test_4harts.dtb \\\n'; \
	    printf '    -device loader,file=bm-app.bin,addr=0x88000000 \\\n'; \
	    printf '    -device loader,file=bm-app.bin,addr=0x89000000 \\\n'; \
	    printf '    -nographic \\\n'; \
	    printf '    -bios fw_jump.bin \\\n'; \
	    printf '    -kernel Image \\\n'; \
	    printf '    -device virtio-blk-device,drive=hd0 \\\n'; \
	    printf '    -drive if=none,format=raw,file=sdcard.img,id=hd0 \\\n'; \
	    printf '    -device virtio-serial-device \\\n'; \
	    printf '    -chardev socket,id=vc0,host=127.0.0.1,port=64321,server=on,wait=off \\\n'; \
	    printf '    -device virtconsole,chardev=vc0 \\\n'; \
	    printf '    -chardev socket,id=vc1,host=127.0.0.1,port=64322,server=on,wait=off \\\n'; \
	    printf '    -device virtconsole,chardev=vc1 \\\n'; \
	    printf '    -device virtio-net-pci,netdev=net0 \\\n'; \
	    printf '    -netdev user,id=net0,hostfwd=tcp::2200-:22 \\\n'; \
	    printf '    -append \"console=hvc0 root=/dev/vda1 rw rootwait maxcpus=2\" \\\n'; \
	    printf '    $${EXTRA_ARGS} "$$@"\n'; \
	    printf 'dtc -@ -I dts -O dtb -o hwirq_bind_domain_linux_bmapp.dto \\\n'; \
	    printf '    "$${CONFIG_DIR}/custom/opensbi/platform/generic/virt/hwirq_bind_domain_linux_bmapp.dts" \n'; \
	    printf 'fdtoverlay -i qemu_linux_test_4harts.dtb -o qemu_linux_test_merge_4harts.dtb hwirq_bind_domain_linux_bmapp.dto \n'; \
	    printf 'qemu-system-riscv64 \\\n'; \
	    printf '    -M virt,aia=aplic \\\n'; \
	    printf '    -cpu rv64,zkr=on \\\n'; \
	    printf '    -m 4096 \\\n'; \
	    printf '    -smp 4 \\\n'; \
	    printf '    -dtb qemu_linux_test_merge_4harts.dtb \\\n'; \
	    printf '    -device loader,file=bm-app.bin,addr=0x88000000 \\\n'; \
	    printf '    -device loader,file=bm-app.bin,addr=0x89000000 \\\n'; \
	    printf '    -nographic \\\n'; \
	    printf '    -bios fw_jump.bin \\\n'; \
	    printf '    -kernel Image \\\n'; \
	    printf '    -device virtio-blk-device,drive=hd0 \\\n'; \
	    printf '    -drive if=none,format=raw,file=sdcard.img,id=hd0 \\\n'; \
	    printf '    -device virtio-serial-device \\\n'; \
	    printf '    -chardev socket,id=vc0,host=127.0.0.1,port=64321,server=on,wait=on \\\n'; \
	    printf '    -device virtconsole,chardev=vc0 \\\n'; \
	    printf '    -chardev socket,id=vc1,host=127.0.0.1,port=64322,server=on,wait=off \\\n'; \
	    printf '    -device virtconsole,chardev=vc1 \\\n'; \
	    printf '    -device virtio-net-pci,netdev=net0 \\\n'; \
	    printf '    -netdev user,id=net0,hostfwd=tcp::2200-:22 \\\n'; \
	    printf '    -append \"console=hvc0 root=/dev/vda1 rw rootwait maxcpus=2\" \\\n'; \
	    printf '    $${EXTRA_ARGS} "$$@"\n'; \
	} > $(BINARIES_DIR)/start-qemu-bm-kernel.sh
	@chmod +x $(BINARIES_DIR)/start-qemu-bm-kernel.sh
endef

# Add Bare-metal application functions to the post image hooks
TARGET_FINALIZE_HOOKS += CUSTOM_BM_APP_PREPARE
TARGET_FINALIZE_HOOKS += CUSTOM_BM_APP_BUILD
TARGET_FINALIZE_HOOKS += CUSTOM_BM_APP_SCRIPT
TARGET_FINALIZE_HOOKS += CUSTOM_KERNEL_SCRIPT
TARGET_FINALIZE_HOOKS += CUSTOM_BM_APP_KERNEL_SCRIPT
TARGET_FINALIZE_HOOKS += CUSTOM_VECTOR_SCRIPT
TARGET_FINALIZE_HOOKS += CUSTOM_LPAD_SCRIPT
TARGET_FINALIZE_HOOKS += CUSTOM_LPAD_VECTOR_SCRIPT

################################################################################
# Info of custom components
################################################################################
$(info [BR] QEMU override enabled: $(QEMU_OVERRIDE_SRCDIR))
$(info [BR] QEMU branch: $(CUSTOM_QEMU_BRANCH))
$(info [BR] OpenSBI override enabled: $(OPENSBI_OVERRIDE_SRCDIR))
$(info [BR] OpenSBI branch: $(CUSTOM_OPENSBI_BRANCH))
$(info [BR] OP-TEE OS override enabled: $(OPTEE_OS_OVERRIDE_SRCDIR))
$(info [BR] OP-TEE OS branch: $(CUSTOM_OPTEE_OS_BRANCH))
$(info [BR] OP-TEE test override enabled: $(OPTEE_TEST_OVERRIDE_SRCDIR))
$(info [BR] OP-TEE test branch: $(CUSTOM_OPTEE_TEST_BRANCH))
$(info [BR] Bare-metal app override enabled: $(CUSTOM_BM_APP_SRCDIR))
$(info [BR] Bare-metal app branch: $(CUSTOM_BM_APP_BRANCH))
