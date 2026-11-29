#!/bin/bash
# Build linux-legio, the Armatos kernel, as .debs.
#
#   sudo tools/build-legio.sh                 both flavours
#   sudo tools/build-legio.sh pantherlake     one flavour: generic or pantherlake
#   sudo tools/build-legio.sh --keep ...      keep the compiled tree afterwards
#
# The kernel is kernel.org's stable release named in kernel/release, checked
# against the stable maintainers' signing keys in kernel/keys, with the patches
# in kernel/patches applied in order and configured by kernel/legio.config
# (Ubuntu 26.04's own kernel config carried forward: see kernel/README.md). It
# builds in the same clean 26.04 chroot as the provinciae, with 26.04's compilers.
#
# The flavours differ only in the processor they are compiled for:
#   generic       x86-64-v3 (Intel Haswell, AMD Zen and later): the ISO's kernel
#   pantherlake   Intel Panther Lake: the Framework 13 Pro
#
# Results go to out/legio/. For each flavour, with R the kernel's name
# (7.3.6-1-legio-pantherlake):
#   linux-image-R           the kernel; puts itself in /boot and runs the hooks
#   linux-modules-R         modules
#   linux-modules-extra-R   networking, graphics, media and sound modules, split
#                           off so that no package nears GitHub's 100 MB limit
#   linux-headers-R         for building out-of-tree modules (DKMS)
#   linux-legio-<flavour>   metapackage: always the newest build of the flavour
#   linux-headers-legio-<flavour>   the same for headers
#
# A flavour takes 20-40 minutes on a modern laptop and hours on a small
# machine. Unless --keep is given the compiled tree (10-20 GB) is removed once
# its packages are made.

set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
MIRROR="${ARMATOS_MIRROR:-http://archive.ubuntu.com/ubuntu}"
CHROOT="$ROOT/build/pkg/chroot"
SRC="$ROOT/build/src"
OUT="$ROOT/out/legio"
W=/build/legio                      # the work directory, inside the chroot
MAINT="factionparadox <factionparadox@users.noreply.github.com>"
# Module directories that go in linux-modules-extra. Everything else is in
# linux-modules. Both are always installed; the split only keeps packages small.
EXTRA_DIRS="kernel/drivers/net kernel/drivers/gpu kernel/drivers/media kernel/drivers/staging kernel/sound"
LIMIT_MB=95                         # GitHub refuses files over 100 MB

say() { printf '\e[38;5;178m== %s\e[0m\n' "$*"; }
die() { printf '\e[38;5;124mbuild-legio: %s\e[0m\n' "$*" >&2; exit 1; }

# shellcheck source=../kernel/release
. kernel/release
[ -n "${KERNEL:-}" ] && [ -n "${REVISION:-}" ] || die "kernel/release must set KERNEL and REVISION"

keep=0
flavours=()
for a in "$@"; do
	case "$a" in
		--keep) keep=1 ;;
		generic|pantherlake) flavours+=("$a") ;;
		*) die "unknown flavour '$a': choose generic or pantherlake" ;;
	esac
done
[ "${#flavours[@]}" -gt 0 ] || flavours=(generic pantherlake)

march() {
	case "$1" in
		generic) echo x86-64-v3 ;;
		pantherlake) echo pantherlake ;;
	esac
}

[ "$(id -u)" -eq 0 ] || die "run with sudo: sudo tools/build-legio.sh"
for t in debootstrap curl; do command -v "$t" >/dev/null || apt-get install -y "$t"; done
[ -e /usr/share/debootstrap/scripts/resolute ] || ln -s gutsy /usr/share/debootstrap/scripts/resolute

unmount() {
	local m
	for m in dev/pts dev sys proc; do mountpoint -q "$CHROOT/$m" 2>/dev/null && umount -l "$CHROOT/$m"; done
	return 0
}
trap unmount EXIT
mkdir -p "$SRC" "$OUT" "$ROOT/build/cache/debootstrap"

if [ ! -x "$CHROOT/usr/bin/dpkg-buildpackage" ]; then
	say "Setting up the build camp (a clean Ubuntu 26.04 chroot)"
	rm -rf "$CHROOT"
	debootstrap --arch=amd64 --variant=buildd --cache-dir="$ROOT/build/cache/debootstrap" \
		--components=main,restricted,universe,multiverse resolute "$CHROOT" "$MIRROR"
	cat > "$CHROOT/etc/apt/sources.list.d/ubuntu.sources" <<SOURCES
Types: deb
URIs: $MIRROR
Suites: resolute resolute-updates resolute-security
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
SOURCES
	rm -f "$CHROOT/etc/apt/sources.list"
fi
rm -f "$CHROOT/etc/resolv.conf"
cp -L /etc/resolv.conf "$CHROOT/etc/resolv.conf"
for m in proc sys dev dev/pts; do mount --bind "/$m" "$CHROOT/$m"; done
in_chroot() { chroot "$CHROOT" /usr/bin/env DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8 "$@"; }
say "Equipping the camp to build a kernel"
in_chroot apt-get update -qq
in_chroot apt-get install -y -qq --no-install-recommends build-essential fakeroot \
	bc bison flex cpio kmod zstd xz-utils python3 rsync gawk gnupg patch \
	libelf-dev libdw-dev libssl-dev dwarves rustc rust-src bindgen libclang-dev clang >/dev/null
mkdir -p "$CHROOT$W"

# --- The source: kernel.org's tarball, signature checked, patches applied. ---
tarball="linux-$KERNEL.tar.xz"
sig="linux-$KERNEL.tar.sign"
tree="$W/linux-$KERNEL"
patches=(kernel/patches/*.patch)
[ -e "${patches[0]}" ] || patches=()
stamp=$({ echo "$KERNEL"; cat "${patches[@]}" /dev/null; } | sha256sum | cut -c1-16)
if [ "$(cat "$CHROOT$tree/.legio-patches" 2>/dev/null)" != "$stamp" ]; then
	if [ ! -s "$SRC/$tarball" ] || [ ! -s "$SRC/$sig" ]; then
		say "Fetching Linux $KERNEL from kernel.org"
		url="https://cdn.kernel.org/pub/linux/kernel/v${KERNEL%%.*}.x"
		curl -fL --retry 3 -o "$SRC/$tarball.part" "$url/$tarball"
		curl -fL --retry 3 -o "$SRC/$sig" "$url/$sig"
		mv "$SRC/$tarball.part" "$SRC/$tarball"
	fi
	say "Checking Linux $KERNEL against the kernel.org signing keys"
	cp kernel/keys/kernel-org.asc "$SRC/$sig" "$CHROOT$W/"
	ln -f "$SRC/$tarball" "$CHROOT$W/$tarball" 2>/dev/null || cp "$SRC/$tarball" "$CHROOT$W/$tarball"
	# The signature covers the uncompressed tarball.
	in_chroot sh -c "cd $W && gpg --batch --yes -q --dearmor -o kernel-org.gpg kernel-org.asc && xz -dc $tarball | gpgv --keyring ./kernel-org.gpg $sig -" \
		|| die "linux-$KERNEL.tar.xz failed its signature check; not building it"
	say "Unpacking Linux $KERNEL and applying kernel/patches"
	rm -rf "${CHROOT:?}$tree" "${CHROOT:?}$W"/obj-*
	in_chroot tar -xf "$W/$tarball" -C "$W"
	rm -f "${CHROOT:?}$W/$tarball"
	mkdir -p "$CHROOT$W/patches"
	for p in "${patches[@]}"; do
		say "  $(basename "$p")"
		cp "$p" "$CHROOT$W/patches/"
		in_chroot patch -d "$tree" -p1 -s --no-backup-if-mismatch -i "$W/patches/$(basename "$p")" \
			|| die "$(basename "$p") doesn't apply to Linux $KERNEL"
	done
	echo "$stamp" > "$CHROOT$tree/.legio-patches"
fi

# --- One flavour: configure, compile, package. ---
build_flavour() {
	local f=$1 rel obj st version cpu
	rel="$KERNEL-$REVISION-legio-$f"
	obj="$W/obj-$f"
	st="$W/pkg-$f"
	version="$KERNEL-$REVISION"
	cpu=$(march "$f")
	mk() { in_chroot make -C "$tree" O="$obj" LOCALVERSION="-$REVISION-legio-$f" KCFLAGS="-march=$cpu" "$@"; }

	say "linux-legio $rel: configuring"
	mkdir -p "$CHROOT$obj"
	if ! cmp -s kernel/legio.config "$CHROOT$obj/.config.legio"; then
		cp kernel/legio.config "$CHROOT$obj/.config"
		cp kernel/legio.config "$CHROOT$obj/.config.legio"
	fi
	mk -s olddefconfig
	# If the camp lacked a tool (Rust, pahole), Kconfig would quietly drop
	# what needs it. Better to stop.
	for s in SCHED_BORE RUST DEBUG_INFO_BTF MODULE_SIG_ALL; do
		grep -q "^CONFIG_$s=y" "$CHROOT$obj/.config" || die "CONFIG_$s fell out of the config; is the camp's toolchain complete?"
	done
	[ "$(mk -s kernelrelease)" = "$rel" ] || die "the kernel calls itself $(mk -s kernelrelease), not $rel"

	say "linux-legio $rel: compiling for $cpu (the long part)"
	mk -j"$(nproc)" all

	say "linux-legio $rel: packaging"
	rm -rf "${CHROOT:?}$st"
	mkdir -p "$CHROOT$st"
	# Modules, stripped of debug info (their BTF stays) and compressed harder
	# than the kernel's default, which is what keeps the packages small.
	mk -s INSTALL_MOD_PATH="$st/mods" INSTALL_MOD_STRIP=1 ZSTD="zstd -19 -q" modules_install
	local md
	md="$CHROOT$st/mods/lib/modules/$rel"
	[ -d "$md" ] || md="$CHROOT$st/mods/usr/lib/modules/$rel"
	[ -d "$md/kernel" ] || die "modules_install left no modules for $rel"
	rm -f "$md/build" "$md/source"
	# depmod's indexes are made on the installed system; ship only its inputs.
	find "$md" -maxdepth 1 -type f -name 'modules.*' ! -name modules.order \
		! -name modules.builtin ! -name modules.builtin.modinfo ! -name modules.builtin.ranges -delete

	local mods="usr/lib/modules/$rel" p
	for p in image modules extra headers meta meta-headers; do mkdir -p "$CHROOT$st/$p/DEBIAN"; done
	# linux-image: the kernel itself. It lives in /usr/lib/modules/$rel, inside
	# the root filesystem (so damnatio's snapshots hold it), and its postinst
	# copies it to /boot, where GRUB reads it.
	mkdir -p "$CHROOT$st/image/$mods"
	cp "$CHROOT$obj/arch/x86/boot/bzImage" "$CHROOT$st/image/$mods/vmlinuz"
	cp "$CHROOT$obj/.config" "$CHROOT$st/image/$mods/config"
	cp "$CHROOT$obj/System.map" "$CHROOT$st/image/$mods/System.map"
	cp "$md"/modules.* "$CHROOT$st/image/$mods/"
	# linux-modules-extra takes EXTRA_DIRS; linux-modules takes the rest.
	mkdir -p "$CHROOT$st/modules/$mods" "$CHROOT$st/extra/$mods"
	cp -a "$md/kernel" "$CHROOT$st/modules/$mods/"
	local d
	for d in $EXTRA_DIRS; do
		[ -d "$CHROOT$st/modules/$mods/$d" ] || continue
		mkdir -p "$(dirname "$CHROOT$st/extra/$mods/$d")"
		mv "$CHROOT$st/modules/$mods/$d" "$CHROOT$st/extra/$mods/$d"
	done
	# linux-headers: what out-of-tree modules build against.
	mk -s run-command KBUILD_RUN_COMMAND="$tree/scripts/package/install-extmod-build $st/headers/usr/src/linux-headers-$rel"
	mkdir -p "$CHROOT$st/headers/$mods"
	ln -s "/usr/src/linux-headers-$rel" "$CHROOT$st/headers/$mods/build"

	local desc="linux-legio $KERNEL, the Armatos kernel, for Intel Panther Lake"
	[ "$f" = generic ] && desc="linux-legio $KERNEL, the Armatos kernel, for any x86-64-v3 processor"
	control() {   # control <dir> <package> <version> <description> [field lines...]
		local dir=$1 pkg=$2 ver=$3 summary=$4 size
		shift 4
		size=$(du -sk --exclude=DEBIAN "$CHROOT$st/$dir" | cut -f1)
		{
			printf 'Package: %s\nVersion: %s\nArchitecture: amd64\nMaintainer: %s\n' "$pkg" "$ver" "$MAINT"
			printf 'Section: kernel\nPriority: optional\nInstalled-Size: %s\n' "$size"
			printf '%s\n' "$@"
			printf 'Description: %s\n' "$summary"
			printf ' %s\n' "linux-legio is kernel.org's stable Linux with the BORE scheduler," \
				"built by Armatos. See https://github.com/factionparadox/ArmatosLinux/tree/main/kernel"
		} > "$CHROOT$st/$dir/DEBIAN/control"
	}
	control image "linux-image-$rel" "$version" "$desc" \
		"Depends: kmod, linux-base (>= 4.5ubuntu1~16.04.1), linux-modules-$rel (= $version), linux-modules-extra-$rel (= $version)" \
		"Recommends: grub-efi-amd64 | grub-pc, initramfs-tools | linux-initramfs-tool" \
		"Suggests: linux-headers-$rel" \
		"Provides: linux-image, fuse-module, kvm-api-4, virtualbox-guest-modules, wireguard-modules (= 1.0.0)"
	control modules "linux-modules-$rel" "$version" "modules for $desc" "Depends: wireless-regdb"
	control extra "linux-modules-extra-$rel" "$version" "networking, graphics, media and sound modules for $desc" \
		"Depends: linux-modules-$rel (= $version)"
	control headers "linux-headers-$rel" "$version" "headers for building modules against $desc" \
		"Depends: libc6, libelf1t64, libssl3t64"
	control meta "linux-legio-$f" "$KERNEL.$REVISION" "$desc (always the newest build)" \
		"Depends: linux-image-$rel, linux-firmware, intel-microcode, amd64-microcode" \
		"Recommends: thermald"
	control meta-headers "linux-headers-legio-$f" "$KERNEL.$REVISION" "headers for $desc (always the newest build)" \
		"Depends: linux-headers-$rel"

	# The image's scripts: put the kernel in /boot, then run the same hooks as
	# every Debian kernel (/etc/kernel/*.d: initramfs, GRUB, apt's
	# keep-the-last-two list). /boot's copies aren't dpkg's files, so removal
	# takes them away by hand.
	cat > "$CHROOT$st/image/DEBIAN/postinst" <<EOF
#!/bin/sh
set -e
rel=$rel
[ "\$1" = configure ] || exit 0
src=/usr/lib/modules/\$rel
for f in vmlinuz:0600 config:0644 System.map:0600; do
	name=\${f%%:*}; mode=\${f#*:}
	install -m "\$mode" "\$src/\$name" "/boot/.\$name-\$rel.new"
	mv -f "/boot/.\$name-\$rel.new" "/boot/\$name-\$rel"
done
depmod -a "\$rel"
if command -v linux-update-symlinks >/dev/null; then
	linux-update-symlinks install "\$rel" "/boot/vmlinuz-\$rel"
fi
if [ -d /etc/kernel/postinst.d ]; then
	DEB_MAINT_PARAMS="\$*" run-parts --report --exit-on-error --arg="\$rel" --arg="/boot/vmlinuz-\$rel" /etc/kernel/postinst.d
fi
EOF
	cat > "$CHROOT$st/image/DEBIAN/prerm" <<EOF
#!/bin/sh
set -e
rel=$rel
case "\$1" in remove|purge) ;; *) exit 0 ;; esac
if [ -d /etc/kernel/prerm.d ]; then
	DEB_MAINT_PARAMS="\$*" run-parts --report --exit-on-error --arg="\$rel" --arg="/boot/vmlinuz-\$rel" /etc/kernel/prerm.d
fi
EOF
	cat > "$CHROOT$st/image/DEBIAN/postrm" <<EOF
#!/bin/sh
set -e
rel=$rel
case "\$1" in remove|purge) ;; *) exit 0 ;; esac
rm -f "/boot/vmlinuz-\$rel" "/boot/config-\$rel" "/boot/System.map-\$rel"
if command -v linux-update-symlinks >/dev/null; then
	linux-update-symlinks remove "\$rel" "/boot/vmlinuz-\$rel"
fi
if [ -d /etc/kernel/postrm.d ]; then
	DEB_MAINT_PARAMS="\$*" run-parts --report --exit-on-error --arg="\$rel" --arg="/boot/vmlinuz-\$rel" /etc/kernel/postrm.d
fi
rm -f /usr/lib/modules/\$rel/modules.dep /usr/lib/modules/\$rel/modules.*.bin \\
	/usr/lib/modules/\$rel/modules.alias /usr/lib/modules/\$rel/modules.softdep \\
	/usr/lib/modules/\$rel/modules.symbols /usr/lib/modules/\$rel/modules.devname \\
	/usr/lib/modules/\$rel/modules.weakdep
rmdir /usr/lib/modules/\$rel 2>/dev/null || true
EOF
	# A modules package changed on its own (a reinstall) refreshes depmod.
	for p in modules extra; do
		cat > "$CHROOT$st/$p/DEBIAN/postinst" <<EOF
#!/bin/sh
set -e
[ "\$1" = configure ] || exit 0
if [ -e /usr/lib/modules/$rel/vmlinuz ]; then depmod -a $rel; fi
EOF
	done
	chmod 755 "$CHROOT$st"/*/DEBIAN/p*

	rm -f "$OUT"/linux-*-"$rel"_*.deb "$OUT"/linux-*-legio-"$f"_*.deb "$OUT"/linux-legio-"$f"_*.deb
	for p in image modules extra headers meta meta-headers; do
		in_chroot dpkg-deb --root-owner-group -Zxz --build "$st/$p" "$W/" >/dev/null
	done
	local deb mb
	for deb in "$CHROOT$W"/*.deb; do
		mb=$(( $(stat -c %s "$deb") / 1048576 ))
		[ "$mb" -lt "$LIMIT_MB" ] || die "$(basename "$deb") is $mb MB: GitHub won't take it. Move a directory into EXTRA_DIRS."
		mv "$deb" "$OUT/"
	done
	if [ "$keep" = 0 ]; then rm -rf "${CHROOT:?}$obj" "${CHROOT:?}$st"; fi
	say "linux-legio $rel: done"
}

for f in "${flavours[@]}"; do build_flavour "$f"; done
if [ "$keep" = 0 ]; then rm -rf "${CHROOT:?}$tree"; fi
if [ -n "${SUDO_UID:-}" ]; then chown -R "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$OUT"; fi
say "Factum est: out/legio"
ls -l --block-size=M "$OUT"
