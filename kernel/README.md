# linux-legio

The Armatos kernel: kernel.org's stable Linux with the BORE scheduler, built
with Ubuntu 26.04's compilers and configured from Ubuntu 26.04's own kernel
config. Armatos runs no Ubuntu kernel (`lex V` keeps them out).

```sh
sudo tools/build-legio.sh                 # both flavours, into out/legio/
sudo tools/build-legio.sh pantherlake     # just one
```

## What's here

| File | What it is |
|---|---|
| `release` | The kernel.org release (`KERNEL`) and the Armatos build of it (`REVISION`) |
| `patches/` | Applied in order. `0001-bore-7.0.0.patch`: BORE 7.0.0, the stable patch from [firelzrd/bore-scheduler](https://github.com/firelzrd/bore-scheduler) (`patches/stable`, commit 575c13b) |
| `legio.config` | The configuration |
| `keys/kernel-org.asc` | Greg Kroah-Hartman's and Linus Torvalds's signing keys (fingerprints `647F 2865 4894 E3BD 4571 99BE 38DB BDC8 6092 693E` and `ABAF 11C6 5A29 70B1 30AB E3C4 79BE 3E43 0041 1886`), which every kernel.org tarball is checked against before it's unpacked |

## Flavours

The two flavours share everything but the processor they're compiled for:

| Package | Compiled for | Runs on |
|---|---|---|
| `linux-legio-pantherlake` | `-march=pantherlake` | Intel Panther Lake and Wildcat Lake: the Framework 13 Pro |
| `linux-legio-generic` | `-march=x86-64-v3` | Intel Haswell (2013), AMD Zen and anything later |

The ISO boots the generic flavour and carries the Panther Lake one; colonia
installs whichever suits the processor (`/usr/lib/armatos/legio-flavour`
decides), and `cursus` moves an install from before linux-legio onto it.

Each build `R` (for example `7.3.6-1-legio-pantherlake`) is four packages,
plus the two metapackages that always point at the newest build:

| Package | Holds |
|---|---|
| `linux-image-R` | The kernel, in `/usr/lib/modules/R`. Its install script copies it to `/boot` and runs the usual hooks (initramfs, GRUB, APT's keep-the-last-two list) |
| `linux-modules-R` | Modules |
| `linux-modules-extra-R` | The networking, graphics, media and sound modules |
| `linux-headers-R` | For building out-of-tree modules (DKMS) |
| `linux-legio-<flavour>` | Depends on the newest `linux-image-R`, the firmware and the microcode |
| `linux-headers-legio-<flavour>` | Depends on the newest `linux-headers-R` |

Modules are split over two packages only to keep every file well under
GitHub's 100 MB limit, so the horreum can carry them; both are always
installed. The build stops if a package would come out at 95 MB or more.

Keeping the kernel inside the root filesystem, not only in `/boot`, is what
lets `damnatio` roll back across a kernel update: a restored root brings its
own kernels back into `/boot`.

## The configuration

`legio.config` began as Ubuntu 26.04's `config-7.0.0-44-generic`, carried
forward to 7.3 with `make olddefconfig`, with these changes:

- **Scheduler:** `SCHED_BORE=y`.
- **Module signing:** each build signs its modules with a throwaway key made
  for that build (`MODULE_SIG_ALL`, `certs/signing_key.pem`). Ubuntu's
  Canonical certificates are gone (`SYSTEM_TRUSTED_KEYS=""`,
  `SYSTEM_REVOCATION_KEYS=""`).
- **Binder:** `ANDROID_BINDER_IPC=y` and `ANDROID_BINDERFS=y`, because 7.3
  made binder built-in only and Waydroid needs it.
- **Build size:** debug info compressed with zstd. Modules ship stripped,
  keeping their BTF.
- **Panic screen:** gilt on porphyry, the Marmor colours, in place of
  Ubuntu's white on aubergine.
- **Gone with Ubuntu's own patches:** `LOCK_DOWN_IN_SECURE_BOOT`,
  `SECURITY_PERF_EVENTS_RESTRICT` and Ubuntu's out-of-tree drivers.
- **Gone with 7.0 → 7.3:** whatever upstream removed (ISDN, ATM, amateur radio,
  old PCMCIA network cards).

Kept from Ubuntu: AppArmor as the default security module, 1000 Hz with lazy
preemption, Rust (for the drivers written in it), BTF for BPF
tools, the Panther Lake camera (IPU7), the Framework's embedded controller
(`CROS_EC`), and Ubuntu's driver coverage.

To change it, edit `legio.config` (or run `make menuconfig` on a copy and
bring it back), raise `REVISION` in `release`, and rebuild. The build stops if
Rust, BTF, BORE or module signing ever drop out of the configuration (a
missing compiler would make Kconfig drop them silently).

## A new kernel

When a newer stable series reaches about x.y.3:

1. Set `KERNEL` in `release` and put `REVISION` back to 1.
2. Swap in BORE's patch for that series (its `patches/stable`).
3. Carry the config forward: in a build tree, copy `legio.config` to
   `.config`, run `make olddefconfig`, check what changed, and copy it back.
4. `sudo tools/build-legio.sh`, then `tools/horreum.sh` to publish.

## Secure Boot

linux-legio is signed by no key that firmware trusts, so Secure Boot must be
off (on the Framework: F2 at power-on, then Security → Secure Boot). Armatos
boots it through plain GRUB.
