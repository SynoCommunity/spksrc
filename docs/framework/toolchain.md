# Toolchain Management

This document describes how spksrc manages Synology cross-compilation toolchains.

## Overview

Synology provides official cross-compilation toolchains for each DSM version and architecture. spksrc downloads, extracts, and configures these toolchains automatically.

## Toolchain Directory Structure

```
toolchain/
├── syno-x64-7.2/
│   ├── Makefile
│   ├── digests
│   └── work/
│       └── x86_64-pc-linux-gnu/    # Extracted toolchain (nothing else)
├── syno-aarch64-7.2/
├── syno-armv7-7.2/
└── ...
```

## Toolchain Naming

Toolchains follow the pattern `syno-<arch>-<tcversion>`:

- **arch** - Target architecture (x64, aarch64, armv7, etc.)
- **tcversion** - DSM version (7.2, 7.1, 6.2.4, etc.)

Examples:
- `syno-x64-7.2` - Intel 64-bit for DSM 7.2
- `syno-aarch64-7.1` - ARM 64-bit for DSM 7.1
- `syno-armv7-6.2.4` - ARM 32-bit for DSM 6.2.4

## Toolchain Makefile

Each toolchain directory contains a Makefile with:

```makefile
TC_NAME  = x86_64-pc-linux-gnu
TC_VERS  = 7.2
TC_ARCH  = x64
TC_DIST_SITE_PATH = $(SYNOLOGY_DOWNLOAD_URL)/toolchain/DSM$(TC_VERS)
TC_DIST_NAME = $(TC_DIST_SITE_PATH)/Intel%20x86%20Linux%204.4.302%20%28x86_64-GPL%29.txz

include ../../mk/spksrc.toolchain.mk
```

`spksrc.toolchain.mk` is the entry point; its implementation under `mk/spksrc.toolchain/` is detailed in the [Makefile System include hierarchy](makefile-system.md#include-hierarchy). The matching DSM development toolkit is covered on the [Toolkit](toolkit.md) page.

### Extra flags a toolchain can declare

A toolchain Makefile may add flags that then apply to **every** package built
with it. Assembled by `mk/spksrc.toolchain/tc-flags.mk`:

| Variable | Purpose |
|----------|---------|
| `TC_EXTRA_BUILD_FLAGS` | The target's ABI / arch flags (`-march`, `-mcpu`, `-mfpu`, `-mfloat-abi`, `-mthumb`, ...) |
| `TC_EXTRA_CFLAGS` / `TC_EXTRA_CPPFLAGS` / `TC_EXTRA_CXXFLAGS` / `TC_EXTRA_FFLAGS` | Per-language extra flags |
| `TC_EXTRA_LDFLAGS` | Extra link-time flags / libraries (`-lrt`, `-latomic`) |
| `TC_EXTRA_RUSTFLAGS` | Extra rustc flags (`-Ctarget-cpu=...`) |

**`TC_EXTRA_BUILD_FLAGS` selects the ABI**, so it must reach *every* language and
the link — not just C. Building C++ or Fortran objects with a different ABI than
the C objects they link against yields silently broken binaries, and the gcc link
driver reads these flags to pick the right multilib and startfiles. The framework
therefore folds `TC_EXTRA_BUILD_FLAGS` once into each `TC_EXTRA_<LANG>FLAGS` (and
into `TC_EXTRA_LDFLAGS`). Each per-language variable is then the single residual
list that language reads — the ABI first, then anything the toolchain adds for
that language, always last in the chain, so it stays a clean place to extend. A
package's own `ADDITIONAL_<LANG>FLAGS` are separate and package-scoped.

`TC_EXTRA_RUSTFLAGS` is deliberately *not* fed from `TC_EXTRA_BUILD_FLAGS`: rustc
takes its ABI through `-Ctarget-cpu` (already in `TC_EXTRA_RUSTFLAGS`), and the C
dependencies of a rust crate receive the ABI through
`CFLAGS_<target> = TC_EXTRA_CFLAGS`.

**`TC_EXTRA_LDFLAGS` — `-lrt` vs `-latomic`, auto-detected.** Two link-time needs
were previously hand-carried as per-package architecture lists:

- `-lrt` — glibc &lt; 2.17 keeps `clock_gettime` in a separate `librt`.
- `-latomic` — targets without native 64-bit atomics (ARMv5, PowerPC e500v2) make
  gcc emit calls into `libatomic` that the link must resolve.

`-latomic` is kept only when the toolchain's gcc actually ships the library: the
framework asks `gcc -print-file-name=libatomic.so` (`TC_HAS_LIBATOMIC`) rather than
tabulating architectures. That is the exact criterion — a gcc old enough to lack
`libatomic` (before 4.7) also predates the `__atomic_*` builtins, emits `__sync_*`
instead, and so never needs the library — and handing `-latomic` to such a gcc is a
fatal *"cannot find -latomic"*. A toolchain lists `-latomic` in its
`TC_EXTRA_LDFLAGS`; the framework drops it where it would not resolve.

These libraries are declared toolchain-wide, so they reach every link even though
most binaries call neither `clock_gettime` nor an atomic builtin. They are
nonetheless passed **plainly**, not wrapped in `-Wl,--as-needed`.

`--as-needed` keeps a library only if, *at the point the linker sees it*, it
resolves an already-undefined symbol. `LDFLAGS` is placed **before** the objects
and libraries being linked, so at that point nothing is undefined yet: a
front-placed `-lrt` inside an `--as-needed` bracket is always discarded, and a
later `-lsrt` that needs `clock_gettime` then fails with *undefined reference*.
The wrap was therefore not a refinement of the declaration but a silent deletion
of it — exactly equivalent to declaring nothing at all.

Linking them plainly costs one `DT_NEEDED` entry on binaries that do not call
into them. That is the correct trade: `librt` and `libatomic` are part of the
toolchain's own runtime and are present on every target that has them.

A package can still bring its own `-Wl,--as-needed`, ahead of `LDFLAGS` (coreutils
does): the plain `-lrt` is then dropped just the same. So the libraries are also
given, plainly, where each build system places them **after** the objects
(`TC_EXTRA_LIBS`): **`LIBS`** for autotools, **`CMAKE_<LANG>_STANDARD_LIBRARIES`**
for CMake (C and C++). There the package's own `--as-needed` keeps them for the
binaries that call them. meson already puts its `c_link_args` after the objects.

They stay in `LDFLAGS` too: a package may never read `LIBS` for its final link
(net-snmp links `libnetsnmp` with its own library lists). And no bracket is
added: `LIBS` is often copied into `.pc` files, where a comma breaks a `sed`
(djvulibre).

## tc_vars Files

Several `tc_vars*.mk` files configure cross-compilation. They are generated into the **work
directory of the build tree that asked for them** — never into the toolchain, which is shared by
every tree and could only ever hold one tree's answer:

```
cross/libpng/work-x64-7.1/tc_vars.mk    # libpng AND the zlib it pulls in read this one
```

`WORK_DIR` carries that: `depend.mk` hands the root's value down through `$(ENV)`, and
`directories.mk` keeps what it is given (`ifndef`), so a dependency builds inside the root's work
directory. The `env -i` around an spk meta source is where one tree ends and the next begins.

Two builds may therefore run side by side against the same toolchain — two SPKs, or a cross
package built directly to test it — each with its own answer and no file to contend for.

Each file has its own role, and a build reads only those it needs (`TC_VARS_ENV`, set in
`mk/spksrc.cross/env-default.mk`): `tc_vars.mk` and `tc_vars.overlay.mk` always, `tc_vars.autotools.mk` and
`tc_vars.flags.mk` for an autotools build, `tc_vars.rust.mk` for every package, since any of
them may build crates. CMake and Meson builds do not read the generic files directly: they get
a file of their own, generated per dependency (below).

The examples are those of `cross/zlib` for `qoriq-6.2.4`, with the gcc overlay on, the default, shortened: `<spksrc>` is the
checkout, `<tc>` stands for `<spksrc>/toolchain/syno-qoriq-6.2.4/work/powerpc-e500v2-linux-gnuspe`, `<gcc>` and `<binutils>` for the bin dirs of its gcc and binutils overlays, `<shim>` for the binutils overlay's shim.

| File | Holds | Read by |
|------|-------|---------|
| `tc_vars.mk` | the toolchain's identity and versions: no compiler, no flags | every build |
| `tc_vars.overlay.mk` | the overlays the arch ships: whether this build uses each, its version, consumer dir and bin dir; the suffix of the gcc drivers this build calls | every build |
| `tc_vars.synology.mk` | the versions Synology ships | nothing: for reference |
| `tc_vars.autotools.mk` | `TC_CONFIGURE_ARGS` and the environment of a cross build: `CC`, `CXX`, `AR`, `LD`, … and the `*FLAGS`, as `TC_ENV += …` | autotools builds |
| `tc_vars.flags.mk` | the toolchain's `TC_EXTRA_*FLAGS`, and `CFLAGS`, `CPPFLAGS`, `CXXFLAGS`, `LDFLAGS` as make variables | autotools builds, and the CMake and Meson file generators |
| `tc_vars.rust.mk` | the cargo and rustup environment, per Rust target triple | every package |
| `tc_vars.cmake` | the toolchain half of a CMake toolchain file | the per-dependency CMake toolchain file |
| `tc_vars.meson-cross`, `tc_vars.meson-native` | the toolchain half of a Meson cross file, and the build machine's native file | the per-dependency Meson cross file |

### tc_vars.mk

What the toolchain is, as plain values: where it lives, its target and prefix, and the versions
the capability floors compare against (`MIN_GCC_VERSION`,
`MIN_KERNEL_VERSION`, …). The overlays are in `tc_vars.overlay.mk`, below.
`TC_GCC`, `TC_BINUTILS` and `TC_RUSTC` are what the build takes: an active overlay's version -- gcc
8.5.0 and binutils 2.30 here, where Synology ships 4.9.3 and 2.25 -- or, for rustc without one, the
rustup toolchain, `stable`.

```makefile
TC_TYPE := DSM
TC_WORK_DIR := <spksrc>/toolchain/syno-qoriq-6.2.4/work
TC_SYSROOT := powerpc-e500v2-linux-gnuspe/sysroot
TC_TARGET := powerpc-e500v2-linux-gnuspe
TC_PREFIX := powerpc-e500v2-linux-gnuspe-
TC_PATH := <tc>/bin/
TC_INCLUDE := powerpc-e500v2-linux-gnuspe/sysroot/usr/include
TC_LIBRARY := powerpc-e500v2-linux-gnuspe/sysroot/lib
TC_VERS := 6.2.4
TC_BUILD := 25556
TC_OS_MIN_VER := 6.2-25556
TC_ARCH := qoriq
TC_GCC := 8.5.0
TC_GLIBC := 2.20
TC_BINUTILS := 2.30
TC_RUSTC := 1.98.1
TC_KERNEL := 2.6.32
```

### tc_vars.synology.mk

What Synology ships, as the toolchain's own Makefile declares it. `tc_vars.mk` has what the build
takes, so `TC_BINUTILS` is 2.30 and `TC_GCC` 8.5.0 there while the overlays are used; this file keeps the original:

```makefile
TC_BINUTILS_VENDOR := 2.25
TC_GCC_VENDOR := 4.9.3
TC_GLIBC_VENDOR := 2.20
TC_KERNEL_VENDOR := 2.6.32
```

### tc_vars.overlay.mk

The overlays the arch ships, one block each, written with `tc_vars.mk` so that file keeps the
toolchain alone: `TC_<c>_OVERLAY_ON` says whether this build uses it, then its version, consumer
dir and bin dir, filled used or not (see [Toolchain Overlays](#toolchain-overlays)); and
`TC_GCC_SUFFIX`, the suffix of the gcc drivers this build calls, empty unless the gcc overlay is on.

```makefile
TC_BINUTILS_OVERLAY_ON := TRUE
TC_BINUTILS_OVERLAY := 2.30
TC_BINUTILS_OVERLAY_DIR := <spksrc>/overlay/syno-qoriq-6.2.4_binutils-2.30
TC_BINUTILS_OVERLAY_PATH := <spksrc>/overlay/syno-qoriq-6.2.4_binutils-2.30/work/install/usr/local/bin/
TC_BINUTILS_OVERLAY_SHIM := <spksrc>/overlay/syno-qoriq-6.2.4_binutils-2.30/work/shim
TC_BINUTILS_OVERLAY_RUSTC_ON := TRUE
TC_GCC_OVERLAY_ON := TRUE
TC_GCC_OVERLAY := 8.5.0
TC_GCC_OVERLAY_DIR := <spksrc>/overlay/syno-qoriq-6.2.4_gcc-8.5
TC_GCC_OVERLAY_PATH := <spksrc>/overlay/syno-qoriq-6.2.4_gcc-8.5/work/install/usr/local/bin/
TC_GCC_SUFFIX := -8.5
TC_RUSTC_OVERLAY_ON := TRUE
TC_RUSTC_OVERLAY := 1.98.1
TC_RUSTC_OVERLAY_DIR := <spksrc>/overlay/syno-qoriq-6.2.4_rust-1.98_gcc-8.5
```

### tc_vars.autotools.mk

The configure arguments, and the whole environment an autotools build runs under: every tool
with its absolute path, the flags, and the `*_FOR_BUILD` set for what runs on the build machine.

```makefile
TC_CONFIGURE_ARGS := --host=powerpc-e500v2-linux-gnuspe --build=i686-pc-linux
TC_ENV += SYSROOT="<tc>/powerpc-e500v2-linux-gnuspe/sysroot"
TC_ENV += CC="<gcc>/powerpc-e500v2-linux-gnuspe-gcc-8.5"
TC_ENV += CXX="<gcc>/powerpc-e500v2-linux-gnuspe-g++-8.5"
TC_ENV += LD="<binutils>/powerpc-e500v2-linux-gnuspe-ld"
TC_ENV += LDSHARED="<gcc>/powerpc-e500v2-linux-gnuspe-gcc-8.5 -shared -B<shim>"
...                                  # CPP, AS, AR, NM, RANLIB, STRIP, OBJDUMP, OBJCOPY, READELF
TC_ENV += CFLAGS="-idirafter <tc>/…/sysroot/usr/include -I<spksrc>/cross/zlib/work-qoriq-6.2.4/install/usr/local/zlib/include … -B<shim>"
...                                  # CPPFLAGS, CXXFLAGS, LDFLAGS
TC_ENV += CC_FOR_BUILD="/usr/bin/gcc"
...                                  # CXX/CPP_FOR_BUILD and their flags
```

### tc_vars.flags.mk

The toolchain's own flags, as it declares them, then the flags of the autotools file as make
variables, for the makefiles that compose with them:

```makefile
TC_EXTRA_BUILD_FLAGS := -mcpu=8548 -mhard-float -mfloat-gprs=double
TC_EXTRA_CFLAGS := -mcpu=8548 -mhard-float -mfloat-gprs=double
...                                  # TC_EXTRA_CPPFLAGS, CXXFLAGS, FFLAGS
TC_EXTRA_LDFLAGS := -mcpu=8548 -mhard-float -mfloat-gprs=double -latomic
TC_EXTRA_RUSTFLAGS :=
CFLAGS := -I<tc>/…/sysroot/usr/include -I<spksrc>/cross/zlib/work-qoriq-6.2.4/install/usr/local/zlib/include -mcpu=8548 …
CPPFLAGS := …
CXXFLAGS := …
LDFLAGS := -L<tc>/…/sysroot/lib -L<spksrc>/cross/zlib/work-qoriq-6.2.4/install/usr/local/zlib/lib -Wl,--rpath-link,… -Wl,--rpath,/usr/local/zlib/lib …
```

Each language's flags end with its own `TC_EXTRA_<LANG>FLAGS` — `CFLAGS` ends with
`TC_EXTRA_CFLAGS`, `CXXFLAGS` with `TC_EXTRA_CXXFLAGS`, and so on — and `LDFLAGS`
ends with `TC_EXTRA_LDFLAGS`. Each of those already carries the toolchain-declared
ABI (`TC_EXTRA_BUILD_FLAGS`, folded in as described under
[Extra flags a toolchain can declare](#extra-flags-a-toolchain-can-declare)), so
the ABI reaches every compiler *and* the link driver. The `TC_EXTRA_*FLAGS` themselves are
read again by the CMake toolchain file and the Meson cross file, which list them per language;
both are generated with this file loaded.

### tc_vars.rust.mk

What cargo, rustup and the crates that compile C (`cc-rs`) need: the rustup toolchain and target,
the linker, archiver and flags under the per-triple names cargo and `cc-rs` read, and the
`HOST_*` tools for build scripts. `RUST_TARGET`, `TC_RUSTC` and `TC_RUSTUP_TOOLCHAIN` come from
here too, so a package that calls cargo itself needs no rust mk of its own. On an arch with a
rust overlay, the toolchain is the overlay's and the target the Synology triple:

```makefile
TC_ENV += CARGO_HOME="<spksrc>/distrib/cargo"
TC_ENV += RUSTUP_HOME="<spksrc>/distrib/rustup"
TC_ENV += RUSTUP_TOOLCHAIN="1.98.1-powerpc-synology-linux-gnuspe-qoriq-6.2.4-gcc8.5"
TC_ENV += RUST_TARGET_PATH="<spksrc>/distrib/rustup/toolchains/1.98.1-…-gcc8.5/target-spec"
TC_ENV += CARGO_BUILD_TARGET="powerpc-synology-linux-gnuspe"
TC_ENV += CARGO_TARGET_POWERPC_SYNOLOGY_LINUX_GNUSPE_LINKER="<gcc>/powerpc-e500v2-linux-gnuspe-gcc-8.5"
TC_ENV += CARGO_TARGET_POWERPC_SYNOLOGY_LINUX_GNUSPE_AR="<binutils>/powerpc-e500v2-linux-gnuspe-ar"
TC_ENV += CARGO_TARGET_POWERPC_SYNOLOGY_LINUX_GNUSPE_RUSTFLAGS="-Clink-arg=-L… -Clink-arg=-B<spksrc>/overlay/syno-qoriq-6.2.4_binutils-2.30/work/shim …"
TC_ENV += CC_powerpc_synology_linux_gnuspe="<gcc>/powerpc-e500v2-linux-gnuspe-gcc-8.5"
...                                  # CXX_, AR_, RANLIB_, CFLAGS_, CXXFLAGS_<triple>
TC_ENV += HOST_CC="/usr/bin/gcc"
...                                  # HOST_CXX, HOST_AR, HOST_RANLIB and their flags
RUST_TARGET := powerpc-synology-linux-gnuspe
TC_RUSTC := 1.98.1
TC_RUSTUP_TOOLCHAIN := 1.98.1-powerpc-synology-linux-gnuspe-qoriq-6.2.4-gcc8.5
```

### tc_vars.cmake, and the CMake toolchain file of a dependency

`tc_vars.cmake` holds what is the same for every CMake package of the tree: the target system
and processor, the cross tools and their `*_FOR_BUILD` counterparts, the find-root modes, and the
Rust settings for CMake projects that build crates (Corrosion).

```cmake
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR ppc)
set(CMAKE_C_COMPILER          <gcc>/powerpc-e500v2-linux-gnuspe-gcc-8.5)
set(CMAKE_CXX_COMPILER        <gcc>/powerpc-e500v2-linux-gnuspe-g++-8.5)
set(CMAKE_AR                  <binutils>/powerpc-e500v2-linux-gnuspe-ar)
...                           # LINKER, AS, NM, RANLIB, STRIP, OBJDUMP, … and *_FOR_BUILD
set(CMAKE_FIND_ROOT_PATH <spksrc>/cross/zlib/work-qoriq-6.2.4/install/usr/local/zlib)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(RUST_TARGET  powerpc-synology-linux-gnuspe)
...
```

It is not handed to CMake as is. At configure time, each CMake dependency generates its own
toolchain file in its build directory, `$(BUILD_DIR)/<arch>-toolchain.cmake`
(`mk/spksrc.cross/cmake-toolchainfile.mk`): `tc_vars.cmake`, followed by what that package's
Makefile sets -- the `CMAKE_C_FLAGS`/`CMAKE_CXX_FLAGS` made of the tree's flags plus its
`ADDITIONAL_*FLAGS`, the linker flags, `BUILD_SHARED_LIBS`, the install rpath, the
`PKG_CONFIG_LIBDIR` of its dependencies, `OPENSSL_ROOT_DIR`, the meta packages' find roots, the
toolchain's sysroot, and the `RUSTFLAGS`. That file is the one passed as `-DCMAKE_TOOLCHAIN_FILE`.

No `CMAKE_SYSROOT`: the compiler already knows its own. The meta roots and then the sysroot are
appended to `CMAKE_FIND_ROOT_PATH`, so `find_library`/`find_path` take what is built in the
staging first and still find what glibc itself provides (`m`, `c`, `sys/epoll.h`).

Some sysroots hold more than glibc -- `libbfd` on most, `expat`, `uuid` and `bz2` on
ppc853x-5.2 -- so a package still declares every library it uses: an undeclared probe
can find the toolchain's copy instead of failing.

### tc_vars.meson-cross and tc_vars.meson-native, and the Meson cross file of a dependency

`tc_vars.meson-cross` holds the `[host_machine]` and `[binaries]` of the target, the same for
every Meson package of the tree; `tc_vars.meson-native` the `[binaries]` of the build machine.

```ini
# tc_vars.meson-cross
[host_machine]
system = 'linux'
cpu_family = 'ppc'
cpu = 'ppc'
endian = 'big'

[binaries]
c = '<gcc>/powerpc-e500v2-linux-gnuspe-gcc-8.5'
cpp = '<gcc>/powerpc-e500v2-linux-gnuspe-g++-8.5'
ar = '<binutils>/powerpc-e500v2-linux-gnuspe-ar'
...                                  # ld, as, nm, ranlib, strip, objdump, …, cargo, rust
```

As for CMake, each Meson dependency generates its own cross file at configure time,
`$(WORK_DIR)/$(PKG_DIR)/<arch>-crossfile.meson` (`mk/spksrc.cross/meson-crossfile.mk`):
`tc_vars.meson-cross`, plus `pkg-config` and, for a Python extension, the crossenv's `python`,
`cython` and `meson`, then its `[properties]` and `[built-in options]` -- `prefix`, and the
`c_args`, `cpp_args` and link args made of the tree's flags plus the package's `ADDITIONAL_*FLAGS`.
That file is the one passed as `--cross-file`.

## Supported Architectures

The complete list of architecture families, platform codenames, architecture groups (`ARM_ARCHS`, `x64_ARCHS`, `64bit_ARCHS`, ...) and the Synology models they map to is maintained in the reference:

- [Reference: Architectures](../reference/architectures.md)
- [Reference: Model ↔ Architecture](../reference/model-architecture.md)

## Adding New Toolchain Support

Synology publishes its toolchains on [archive.synology.com/download/ToolChain/toolchain](https://archive.synology.com/download/ToolChain/toolchain), one directory per DSM release (`<version>-<build>`, e.g. `7.2-72806`), with a subdirectory per platform. When Synology releases a new DSM version:

1. **Add the version** to `TC_VERSION_MAP` in `mk/spksrc.toolchain/tc-versions.mk`: its build number, `DSM` or `SRM`, and where its toolchains are downloaded from. The download URL is then built from it (`mk/spksrc.toolchain/tc-url.mk`): `https://global.synologydownload.com/download/ToolChain/toolchain/<version>-<build>/<TC_DIST_SITE_PATH>/<TC_DIST>.txz`.

2. **Create the toolchain directory**, one per platform, `toolchain/syno-<arch>-<version>/`, with a Makefile naming the archive and what it holds -- the archive name and its platform directory as Synology publishes them:
   ```makefile
   TC_ARCH = geminilake
   TC_VERS = 7.2
   TC_KERNEL = 4.4.302
   TC_GLIBC = 2.36
   TC_GCC = 12.2.0
   TC_BINUTILS = 2.38

   TC_DIST = geminilake-gcc1220_glibc236_x86_64-GPL
   TC_DIST_SITE_PATH = Intel%20x86%20Linux%204.4.302%20%28GeminiLake%29

   TC_TARGET = x86_64-pc-linux-gnu
   TC_SYSROOT = $(TC_TARGET)/sys-root

   include ../../mk/spksrc.toolchain.mk
   ```
   `TC_SYSROOT` is the sysroot its gcc reports (`<target>-gcc -print-sysroot`), relative to the
   extracted `$(TC_TARGET)`: a package's `tcvars` checks the two agree and stops when they do not.

3. **Create its `digests`**, three checksums of the archive -- SHA1, SHA256 and MD5 -- with `make -C toolchain/syno-<arch>-<version> digests`.

4. **Test a build**:
   ```bash
   make -C spk/transmission arch-geminilake-7.2
   ```

## Toolchain Build Process

The toolchain build follows this process:

1. **Download** - Fetches toolchain archive from Synology
2. **Checksum** - Verifies archive integrity
3. **Extract** - Unpacks to `work/` directory
4. **Normalize** - Applies patches for compatibility
5. **Rust** - Installs Rust toolchain components if needed

The toolchain does not generate `tc_vars*`; the build tree does, into its own work directory.

## Caching

Toolchains and their [overlays](#toolchain-overlays) are cached in the `distrib/` directory, per DSM version:

```
distrib/
├── toolchain/
│   ├── 6.2.4/
│   │   ├── Intel x86 Linux 4.4.302 (x86_64-GPL).txz
│   │   └── ...
│   └── 7.1/
│       └── ...
└── overlay/
    ├── 6.2.4/
    │   ├── binutils-2.30-powerpc-e500v2-linux-gnuspe-qoriq-6.2.4-v4.txz
    │   ├── gcc-8.5.0-powerpc-e500v2-linux-gnuspe-qoriq-6.2.4-v5.txz
    │   ├── rust-1.98.1-powerpc-synology-linux-gnuspe-qoriq-6.2.4-gcc8.5-v2.txz
    │   └── ...
    └── 7.1/
        └── ...
```

Once downloaded, archives are reused across builds; delete one from `distrib/` to force its re-download. The archive name carries the revision of the build (`-v5`), so a new revision is downloaded beside the old one rather than over it, and the old one can be deleted by hand.

What is extracted is not under `distrib/`: a toolchain into `toolchain/syno-<arch>-<dsm>/work/`, each of its overlays into its own `overlay/syno-<arch>-<dsm>_<component>/work/`. `make clean` on the toolchain removes both, and the next build extracts them again from `distrib/` without downloading. The CI caches those `work/` directories as well, keyed on the `digests` of the toolchain and of its overlays: a new overlay revision, which changes its `digests`, invalidates the cache of its arch.

## Toolchain Overlays

An overlay is a toolchain component installed **beside** a base toolchain instead of replacing it: a newer compiler, assembler/linker or Rust for a toolchain whose own is too old or missing. The base toolchain stays as Synology shipped it -- glibc, kernel headers, sysroot -- so the binaries built keep running on stock DSM; an overlay only adds tools, and the build decides which ones it uses.

| Component | Versions | Toolchains | Used by builds |
|-----------|----------|------------|----------------|
| rust | 1.82 (vendor gcc), 1.82 and 1.98 (gcc 8.5) | `ppc853x-5.2`, `88f6281-5.2`, `88f6281-6.2.4`, `qoriq-6.2.4` | the build made with the gcc a package uses: the gcc 8.5 one by default, see [Custom From-Source Rust Toolchains](#custom-from-source-rust-toolchains) |
| binutils | 2.30 | 68 toolchains of DSM 5.2 to 7.1 | with the gcc overlay, whose output the vendor `as` cannot assemble; and for the Rust link where it is newer than the vendor ld (`RUSTC_LINK_VIA_BINUTILS_OVERLAY`) |
| gcc | 8.5 | the same 68 | by default (`OVERLAY_GCC`), see [Building with the gcc overlay](#building-with-the-gcc-overlay) |

### Where the overlay code lives

Overlay code sits at four levels, by role, each read by a different Makefile, in the order an overlay goes through them:

| Level | Files | Read by | See |
|-------|-------|---------|-----|
| **Produce** | `native/gcc-8.5`, `native/binutils-2.30`, `native/rustc-<version>`, through `mk/spksrc.native-toolchain.mk` | a maintainer, by hand: build an archive to publish | [Building and publishing an overlay](#building-and-publishing-an-overlay) |
| **Install** | `mk/spksrc.overlay.mk`, `mk/spksrc.overlay/<component>.mk` | the Makefile of an `overlay/` directory: download, extract into its own `work/`, then the component's own step (binutils shim, gcc links, `rustup toolchain link`) | [The overlay/ directories](#the-overlay-directories) |
| **Decide** | `mk/spksrc.common/overlay.mk`, `mk/spksrc.common/overlay/<component>.mk` | every package and toolchain, through `spksrc.common.mk`: which overlays the arch has (`_OVERLAY_*_DIR`), which are requested (`OVERLAY_*`) and active (`_OVERLAY_*_ON`), versions, warnings | [Overlay switches](#overlay-switches) |
| **Use** | `mk/spksrc.toolchain/overlay/<component>.mk`, with `tc-flags.mk` and `tc_vars.mk` | the base toolchain, and the `tc_vars` files it writes into a package's work dir: shim path and `-B`, the gcc overlay's drivers, headers and runtimes, Synology triple, rustup toolchain, Rust link flags; cleaning the overlays | [tc_vars Files](#tc_vars-files), [Building with the gcc overlay](#building-with-the-gcc-overlay) |

The base toolchain ties the last three together: it installs every overlay of its arch, and includes the *use* files, which point its builds at the ones the *decide* level made active. The Makefiles themselves are listed in [Makefile System](makefile-system.md).

What the components have in common is written once, so a state carries the same name in each:

- **Install:** `mk/spksrc.overlay.mk` sets the archive name, release, extract path and `<component>-post_install` step; a component file sets only what differs (rust has its own release and archive name).
- **Decide:** each component file starts with `$(eval $(call OVERLAY_COMPONENT_TEMPLATE,<C>,<dir>))`, which creates `_OVERLAY_<C>_ANY`, `_OVERLAY_<C>_DIR`, `OVERLAY_<C>_VERSION_MISSING` and its banner `OVERLAY_WARN_<C>_VERSION_MISSING`. Only what differs, such as when the component is active, is written in the file. The header of `mk/spksrc.common/overlay.mk` lists the names the template creates, for a search that finds no assignment.
- **Use:** a component's `overlay-<c>-warn` target prints `$(call overlay_warn,<C>,<STATE> ...)`, the banner `OVERLAY_WARN_<C>_<STATE>` of the first state of the list whose `OVERLAY_<C>_<STATE>` is 1.

### Building and publishing an overlay

```bash
make -C native/gcc-8.5 arch-qoriq-6.2.4                    # one (arch, DSM): build, then archive
make -C native/gcc-8.5 TOOLCHAIN_JOBS=4 all-6.2.4          # every arch with an overlay, four at a time
make -C native/binutils-2.30 TOOLCHAIN_PGO=0 arch-x86-5.2  # one plain pass instead of two
make -C native/rustc-1.82 all-5.2
```

A producer is a version, a revision and a component name: `native/gcc-8.5`, `native/binutils-2.30` and `native/rustc-<version>` include `mk/spksrc.native-toolchain.mk`, which carries `arch-<arch>-<dsm>`, `all-<dsm>`, the host optimisation flags and the profile-guided passes, and dispatches to `mk/spksrc.native-toolchain/$(PKG_NAME).mk` (`gcc`, `binutils`, `rustc`).

A generic arch is built as the real arch whose archive it fetches: `arch-x64-6.2.4` builds `x86-6.2.4`, `arch-x64-7.1` builds `apollolake-7.1`. `all-<dsm>` builds every arch that has an overlay of the component, each real arch once. An arch whose archive already exists is skipped -- nothing to do -- so a batch stopped by a failure resumes where it stopped; remove the `.txz` to rebuild one. An archive is written under a temporary name and renamed once complete, so an interrupted build never leaves a truncated file under the final name.

| Knob | Default | Effect |
|------|---------|--------|
| `TOOLCHAIN_PGO` | `1` | Two passes: build instrumented, run the instrumented tools over training input, rebuild reading the counts. gcc and binutils train on generated sources -- C, C++ and, for gcc, Fortran (`mk/spksrc.native-toolchain/pgo-sources.sh`); rust on the crates the official Rust dist trains on, rustc-perf's compile benchmarks, shipped with their dependencies in the rust source tarball, built check, debug and release for the arch's target. For rust both halves are profiled: rustc by x.py, LLVM by gcc. gcc's own prerequisites (gmp, mpfr, mpc, isl, native packages linked in statically) are built plainly: profiling them would add passes for a gain that is marginal in these builds. Training gcc on real code as well -- 289 files of zstd, libwebp, bzip2, openh264 and highway -- was measured and gained nothing over the generated sources. The instrumented pass is never archived, so an archive that exists is always a finished build. |
| `TOOLCHAIN_JOBS` | `1` | Archs built in parallel by `all-<dsm>`, each still at full parallelism. |
| `TOOLCHAIN_KEEP_WORK` | `0` for gcc, else `1` | Keep each arch's work dir once its archive exists. A gcc tree is ~2 GB; a failed arch is always kept. |

The producer builds the component for the build host with `HOST_OPTFLAGS`: `-O2`, LTO, and `-march=x86-64-v3` when the host compiler accepts it -- an archive built that way runs only on an x86-64-v3 (AVX2) build host. gcc first makes `native/binutils-2.30` for the same `(arch, DSM)` with its own `arch-<arch>-<dsm>` target -- both PGO passes and the archive, the very file the binutils overlay publishes -- unless that archive already exists, then reads its target ABI (`--with-cpu`, float ABI, fpu) off the vendor gcc of that toolchain. rust does the same. That binutils is the one its overlay publishes, at its consumer's revision, whatever revision the gcc or rust build is given.

Built that way, the overlays compile faster than the vendor toolchain they extend: on x64-7.1, whose vendor gcc is 8.5 as well, gcc and binutils use about 12% less CPU time over ffmpeg, x265, sqlite, OpenSSL and `as` alone (10.6 to 14.3% per build). Where the vendor gcc is older, the newer compiler's extra work absorbs it: comcerto2k-7.1's gcc 8.5 overlay runs level with its vendor gcc 4.9.3.

A component is one file, `mk/spksrc.native-toolchain/<PKG_NAME>.mk`, on top of the usual native build variables (`CONFIGURE_ARGS`, `COMPILE_TARGET`, ...):

| A component sets | For |
|------------------|-----|
| `TOOLCHAIN_CONSUMER` | The suffix of its consumer directories (`gcc-8.5`, `binutils-2.30`, `rust-1.98_gcc-*`): `all-<dsm>` builds for every arch that has one. |
| `TOOLCHAIN_CONSUMER_EXACT` | The suffix of this build's own consumer, where `TOOLCHAIN_CONSUMER` is a pattern (rust: `rust-1.98_gcc-8.5`, by gcc variant); its `PKG_REV` sets the revision. Defaults to `TOOLCHAIN_CONSUMER`. |
| `ARCHIVE_NAME`, `ARCHIVE_EXT`, `ARCHIVE_DIR`, `ARCHIVE_KEEP` | The archive (`mk/spksrc.build/archive.mk`), named after `TOOLCHAIN_DIST_ARCH` for gcc and binutils. |
| `TOOLCHAIN_DIST_SHARED = 1` | A generic arch is built as the real arch whose archive it shares. |
| `TOOLCHAIN_PGO ?= 1`, `TOOLCHAIN_PGO_TRAIN` | The two passes, and the target that runs the instrumented tools over `TOOLCHAIN_PGO_SOURCES`. |

gcc is configured with a build triple of its own, `--build=--host=<machine>-build_pc-linux-gnu`, as crosstool-NG does. Sharing the target's -- an x86_64 target on an x86_64 build host -- gcc configures as a native compiler and links its target libraries with the host's binutils instead of `--with-build-time-tools`: a `RUNPATH` on libgfortran that hid a package's libquadmath from the loader on DSM, `-z separate-code` layouts, tools installed twice under a doubled prefix. The gcc v5 archives of the x86_64 targets were built that way.

In return the front-end provides the toolchain's identity (`TC_TARGET`, `TC_GCC`, `TC_GLIBC`, `TC_SYSROOT_DIR`, `$(call _tc_get,VAR)`), the `tc-install` target, `HOST_OPTFLAGS`, `TC_VENDOR_ENV` for a `$(shell)` that runs a vendor tool, and `TOOLCHAIN_BINUTILS_DIR` / `_BIN` / `_VERSION`: the `native/binutils-<version>` gcc and rust are built against, co-built for the same `(arch, DSM)`.

The archives are published in releases: gcc and binutils in `toolchains/dsm<dsm>`, beside the toolchains they extend, and rust in `rust/qoriq`. The archive name carries a revision, so a rebuild lands under a new name and caches never serve the stale file. A producer builds one past its consumer's `PKG_REV` (`$(call toolchain_published_rev,...)`, [Macros](../reference/macros.md#reading-a-makefile)) -- the arch's own overlay, or the generic arch built as it (`x64-7.1` for `apollolake-7.1`) -- or `v1` for a toolchain that has none yet; `PKG_REV=vN` on the command line sets another. The revision holds until the consumer moves to it, so a batch resumes on the same name.

1. Build: `make -C native/<component> arch-<arch>-<dsm>`.
2. Upload the `.txz` to its release.
3. Set `PKG_REV = vN` in the overlay's Makefile and refresh its `digests` (`make -C overlay/syno-<arch>-<dsm>_<component>-<version> digests`); the next build of it is vN+1.

### The overlay/ directories

Each overlay is a directory of `overlay/`, named `syno-<arch>-<dsm>_<component>-<version>` -- a rust one adds the gcc it was built with, `_rust-1.82_gcc-4.9.3`. Its Makefile is four lines; the directory name says the rest:

```makefile
PKG_VERS = 8.5.0
PKG_REV  = v5

include ../../mk/spksrc.overlay.mk
```

It downloads one archive into `distrib/overlay/<dsm>/`, as a toolchain does into `distrib/toolchain/<dsm>/`, and extracts it into its **own** `work/`, never the base toolchain's: that is what lets two builds of a component sit side by side, only the generated pointers deciding which one is used. A generic arch (`x64`, `armv7`, `aarch64`) downloads the archive of the real arch whose toolchain it shares -- `x64-6.2.4` that of `x86-6.2.4`, `x64-7.1` that of `apollolake-7.1` (`overlay_dist_arch`, `mk/spksrc.common/macros/archs.mk`).

An arch has an overlay exactly when such a directory exists for it: adding one is adding the directory and its `digests`.

### Installed and cleaned with the toolchain

A base toolchain (`toolchain/syno-<arch>-<dsm>/`) `DEPENDS` on every overlay of its arch (`_OVERLAYS_ALL`), binutils first since the gcc overlay links its `as`/`ld` at install time, whether a build uses them or not. `make clean` on the base toolchain cleans them too, so a rebuild re-extracts them; `make dist-clean` at the top level runs `overlay-clean` over every one.

### Overlay switches

Every overlay decision is resolved in `mk/spksrc.common/overlay.mk` (the *decide* level above), read by the toolchain and the package side alike. It keeps three questions apart:

| | Variable | Meaning |
|---|---|---|
| Available | `_OVERLAY_<c>_DIR` | the consumer dir, empty when the arch ships none |
| Requested | `OVERLAY_<c>` | the switch |
| Active | `_OVERLAY_<c>_ON` | both of the above |

| Switch | Default | Effect |
|--------|---------|--------|
| `OVERLAY_GCC` | `1` | gcc 8.5 beside the vendor gcc, selected by its version suffix (`<target>-gcc-8.5`), with the binutils overlay it drives. `TC_GCC` then reports `8.5.0`, so `MIN_GCC_VERSION` floors and `version_ge` selections follow the compiler actually used. Inert where the arch ships no gcc overlay; `0` builds on the vendor gcc. |
| `OVERLAY_RUSTC` | `1` | Custom from-source rustc + Synology triple. `0` falls back to stock `rustup` — diagnostic only: the archs that ship an overlay do so precisely because the stock std does not fit them. |
| `OVERLAY_BINUTILS` | `1` | **Global**: overlay `as`/`ld` for *every* compile, beside the vendor gcc too, through vendor gcc drivers that carry `-B` to the shim (`overlay/<tc>_binutils-<v>/work/vendor-gcc/`), so a link that drops `LDFLAGS` still takes the overlay `ld`. On `88f6281`, whose gcc defaults to `-mcpu=marvell-f` (unknown to a modern `as`), those drivers ask for `-march=armv5te -mtune=marvell-f`, which emits the same code. `OVERLAY_BINUTILS=0` falls back to the vendor `as`/`ld`. The one exception is an active gcc overlay (`OVERLAY_GCC=1`): gcc 8.5 needs binutils 2.30 and turns it on, so an explicit `OVERLAY_BINUTILS=0` there stops the build rather than being ignored; add `OVERLAY_GCC=0` for the vendor toolchain. |
| `RUSTC_LINK_VIA_BINUTILS_OVERLAY` | `1` where a rust overlay exists, or a binutils overlay newer than the vendor ld | **Narrow**: only the Rust link takes the overlay `ld`; C keeps the vendor `as`/`ld`. A link passes no vendor `-mcpu` flag to `as`, so it is safe beside the vendor gcc. |
| `OVERLAY_GCC_VERSION` | newest the arch ships | Which gcc build to select, matching the consumer dir name; empty where the arch ships none. A version the arch does not ship stops the build, as for the two below. |
| `OVERLAY_RUSTC_VERSION` | newest the arch ships | Which rust build to select, among those made with the selected gcc -- the vendor-gcc ones while `OVERLAY_GCC` is off. |
| `OVERLAY_BINUTILS_VERSION` | newest the arch ships | Idem. |

`make setup` writes `OVERLAY_RUSTC` and `OVERLAY_BINUTILS` into `local.mk`, the tree-wide source of truth. It is read *before* `mk/spksrc.common/overlay.mk` and uses `?=`, which gives:

    command line  >  environment  >  local.mk  >  the defaults above

Note the `?=`: a plain `=` in `local.mk` would win over an environment prefix, silently ignoring the one-off override below.

```bash
OVERLAY_BINUTILS=1 make -C cross/bat-0.25 arch-qoriq-6.2.4   # just this build
```

A request that cannot be honored never fails the build: it degrades to the stock tools and says so, in a banner on the `tcvars` path (the switches are a per-package choice, and the toolchain's own `_all` is skipped once its cookie exists). You get one for a component the arch does not ship, one for a version it does not have, and one for the global overlay driving a vendor gcc it is not matched to.

Each generated `tc_vars.overlay.mk` records what the build actually resolved to, one block per overlay the arch ships:

```makefile
TC_BINUTILS_OVERLAY_ON := TRUE    # the global overlay: every compile takes its as/ld, for gcc 8.5
TC_BINUTILS_OVERLAY := 2.30       # its version, beside TC_BINUTILS, the one the build takes
TC_BINUTILS_OVERLAY_SHIM := …/syno-qoriq-6.2.4_binutils-2.30/work/shim  # the -B dir of both uses
TC_BINUTILS_OVERLAY_RUSTC_ON := TRUE  # the narrow use: the Rust link only, through that shim
TC_GCC_OVERLAY_ON := TRUE
TC_GCC_OVERLAY := 8.5.0
TC_GCC_SUFFIX := -8.5             # the drivers this build calls: <target>-gcc-8.5
TC_RUSTC_OVERLAY_ON := TRUE
TC_RUSTC_OVERLAY := 1.98.1
TC_RUSTC_OVERLAY_DIR := …/syno-qoriq-6.2.4_rust-1.98_gcc-8.5
```

`TC_<c>_OVERLAY_ON` says whether the build uses an overlay; `TC_<c>_OVERLAY`, `_DIR` and `_PATH` (its version, consumer dir and bin dir) are filled wherever the arch ships it, used or not, and `$(call tc,…)` takes a `_PATH` only when `_ON` is `TRUE`. The tree computes none of these names -- it keeps its own in `_OVERLAY_<c>_DIR` and `OVERLAY_<c>_ON` -- so the file, included at parse, never shadows a decision. Its flags are fixed with the overlays it records, though: a run whose switches resolve otherwise -- `OVERLAY_BINUTILS=1` on a work dir built without it -- stops with *tc_vars.mk was generated with the BINUTILS overlay OFF and this run has it ON: run make clean first*. The rule is the same for a work dir a `check` or an `overlay` report created: the optional dependencies resolved there depend on the overlays too.

Every `arch-<arch>-<tcvers>` build starts, right after its `[BEGIN]` line, with its toolchain and the `check` verdict, so a log always says what the build started with:

```
===>  Synology (vendor)   ✓ OK   binutils 2.22 · gcc 4.6.4 · glibc 2.15 · kernel 2.6.32
===>  Overlays (spksrc)   ✓ OK   binutils 2.30 · gcc 8.5   · rustc 1.98                       [make overlay-88f6281-6.2.4]
===>  Dependency checks   ✓ OK                                                                [make check-88f6281-6.2.4]
```

- **Synology (vendor)**: what the toolchain ships. Green where the build takes it, grey where an overlay replaces it; glibc and the kernel, which no overlay changes, are always grey.
- **Overlays (spksrc)**: what replaces it, in bold green. `OFF` (yellow) is an overlay the arch ships and this run does not use, `NONE` one it does not ship.
- **rustc** is always on the second line, as Synology ships none: an overlay's version, or rustup's with its origin, `1.101.0 (rustup stable)`. Until rustup is installed, `stable (rustup)`.
- A yellow rustc is a fallback, built with the vendor gcc under the gcc overlay.
- **`✗ REFUSED`** on a line means the build stops there: a version asked for that the arch does not ship, in red, a work dir made with other overlays, or a gate.

`make overlay-<arch>-<tcvers>` gives the details, with this run's switches: the same two rows, which `make check` shows too, then each overlay's state, the version used and how it was chosen (the newest shipped, marked `(newest)`, while `OVERLAY_<C>_VERSION` is `[default]`), the switch, the versions the arch ships, what degrades, and whether the work dir agrees:

```
===>  synocli-file · 88f6281-6.2.4 · overlays
      Synology (vendor)   ✓ OK   binutils 2.22 · gcc 4.6.4 · glibc 2.15 · kernel 2.6.32
      Overlays (spksrc)   ✓ OK   binutils 2.30 · gcc 8.5   · rustc 1.98
      Work dir            ✓ OK   work-88f6281-6.2.4    tc_vars.overlay.mk matches this run

      component  state  used    switch                               shipped for this arch
      binutils   ON     2.30    OVERLAY_BINUTILS=1                   2.30 (newest)
                                OVERLAY_BINUTILS_VERSION=[default]
      gcc        ON     8.5     OVERLAY_GCC=1                        8.5 (newest)
                                OVERLAY_GCC_VERSION=[default]
      rustc      ON     1.98    OVERLAY_RUSTC=1                      gcc 4.6.4: 1.82
                                                                     gcc 8.5: 1.82 1.98 (newest) ◄ used
                                OVERLAY_RUSTC_VERSION=[default]
                                RUSTC_LINK_VIA_BINUTILS_OVERLAY=1    binutils 2.30 overlay
```

`make help-<arch>-<tcvers>`, the same as `make help ARCH=<arch> TCVERSION=<tcvers>`, adds it and `check` to the package's help. Colours are on in a terminal and in CI, off when the output is piped or redirected or with `NO_COLOR=1`, which `local.mk` can set (see [local.mk](../reference/makefile-reference.md#localmk-configuration)).

### Building with the gcc overlay

The gcc overlay is on by default, tree-wide (`OVERLAY_GCC ?= 1`): on the 68 toolchains of DSM 5.2 to 7.1 that ship one, a package builds with gcc 8.5 and binutils 2.30, whatever its vendor gcc. It is inert where an arch ships none, which is every toolchain whose vendor gcc is already recent. `x64-7.1`, whose vendor gcc is 8.5 too, keeps one: built profile-guided, it takes about 12% less CPU time (see [Building and publishing an overlay](#building-and-publishing-an-overlay)). Kernel modules and drivers keep the vendor gcc, the one their kernel was built with: `spksrc.kernel.mk` and `spksrc.driver.mk` force `OVERLAY_GCC` off.

What changes for a build:

- **The drivers.** `$(call tc,gcc)` -- and `g++`, `cpp`, `gfortran` -- name the overlay's, `<target>-gcc-8.5`, through `TC_GCC_OVERLAY_PATH` and `TC_GCC_SUFFIX`, and so do `CC`, `CXX` and the rest of the generated environment. Their `as`/`ld` are binutils 2.30's.
- **The versions.** `TC_GCC` reports `8.5.0` and `TC_BINUTILS` `2.30`, so a `MIN_GCC_VERSION` floor the vendor gcc misses is met, and a package's `version_ge` selection follows the compiler that compiles; `TC_GCC_VENDOR` keeps the toolchain's own. `TC_HAS_LIBATOMIC` asks gcc 8.5, which ships libatomic where an old vendor gcc does not, and emits the `__atomic_*` calls that need it.
- **The headers.** The toolchain's include dir moves from `-I` to `-idirafter`: still searched, for the headers only it has, it no longer shadows gcc 8.5's own -- on `ppc853x-5.2` it holds the gcc 4.3.7 headers.
- **The runtimes.** The overlay's own libraries (libstdc++, libgcc_s, libatomic, ...) are searched first, with `-L` and `--rpath-link`, which `ld` uses for a shared library's own `DT_NEEDED`, ahead of the vendor ones in the sysroot. A package whose binaries need its libstdc++ or libgcc_s carries them (`TC_LIBS_OVERLAY`, `mk/spksrc.spk/strip.mk`): they are newer than those DSM ships.
- **Rust.** A rust overlay built with gcc 8.5 is preferred, the vendor-gcc one taken where an arch has none. An arch with no rust overlay takes stable rust, whichever gcc it builds with. Should stable stop building with an old vendor gcc, `RUST_OLD_GCC_PIN` (`mk/spksrc.cross/env-rust.mk`) names the release the arch takes there instead, and its toolchain installs both; no arch needs it today.

A compiler choice holds for a package *and its whole dependency tree*: C++ built by a vendor gcc older than 5 does not link with C++ built by gcc 8.5, whose library ABI differs. The switch crosses every sub-make on its command line (`FWRD_VARS`), which outranks a dependency's own; it does not cross an spk boundary (`FWRD_ARGS_SPK`): a meta package decides for itself, from the same default.

```bash
OVERLAY_GCC=0 make -C cross/zlib arch-x64-6.2.4   # just this build, on the vendor gcc
```

A work dir is made with its compiler: switching `OVERLAY_GCC` on an existing one stops with *run make clean first*, as for every overlay switch.

## Custom From-Source Rust Toolchains

A few legacy archs cannot use a stock `rustup` std: Tier-3 PowerPC e500 (`ppc853x`, `qoriq`) has no prebuilt std at all, and that of ARMv5 (`88f6281`) needs a newer glibc than DSM's. Every other arch takes rustup's `stable`: a rust overlay, where there is one, is always used instead of it, even when it is older. For these, spksrc builds Rust **from source** (rustc + cargo + host/target std, LLVM from the bundled source) against the arch's own gcc or the gcc 8.5 overlay, and ships it as an overlay (see [Toolchain Overlays](#toolchain-overlays)).

An arch opts in simply by having a rust overlay (`_OVERLAY_RUSTC_DIR`, `TC_RUSTC_OVERLAY_ON := TRUE` in its `tc_vars.overlay.mk`); the Synology-vendored triple (`…-unknown-…` → `…-synology-…`) is derived from the central arch map. With the gcc overlay on, the default, a package builds its C with gcc 8.5 and its Rust with the rust made with it, both linking through binutils 2.30. With `OVERLAY_GCC=0` the C keeps the vendor `gcc`+`ld`, the vendor-gcc rust is selected, and only the Rust link routes through the binutils 2.30 overlay (`RUSTC_LINK_VIA_BINUTILS_OVERLAY`).

### Building Rust

The toolchain is built as the published rustup ones are, not as a compiler developer's: x.py's `dist` profile, jemalloc, ThinLTO over `rustc_driver`, one codegen unit for the compiler and std, then profile-guided (`TOOLCHAIN_PGO`, above) with LLVM as a shared library, built by gcc with `HOST_OPTFLAGS`. Measured on qoriq-6.2.4 with rust 1.98, release builds of bat and fd -- not among the training crates -- take 38% and 27% less time than with the `compiler` profile used before, within about 10% of the official x86_64 rustc. The `compiler` profile also shipped a std built with its debug assertions on; PGO itself leaves the emitted code unchanged.

```bash
make -C native/rustc-1.82 arch-ppc853x-5.2  # one arch
make -C native/rustc-1.82 all-5.2          # every rust arch of a DSM version
make -C native/rustc-1.98 all-6.2.4        # built with the gcc 8.5 overlay (OVERLAY_GCC)
```

You do **not** build binutils separately: the Rust build makes `native/binutils-2.30` for the same `(arch, DSM)` automatically, profile-guided and archived, as gcc does (the `rustc_binutils_cobuild` step, gated on `RUSTC_LINK_VIA_BINUTILS_OVERLAY`). It is intentionally not a `DEPENDS` -- a `DEPENDS` cannot carry the per-arch parametrization -- so `make arch-<arch>-<vers>` is self-contained. The build prints a `Co-building binutils …` banner when it does so. Publish the result as in [Building and publishing an overlay](#building-and-publishing-an-overlay).

## Troubleshooting

### Toolchain Download Fails

Check if the URL is still valid:
```bash
grep TC_DIST_NAME toolchain/syno-x64-7.2/Makefile
# Verify URL accessibility
```

### tc_vars Not Generated

They belong to the build tree, so remove them there and rebuild the package:
```bash
rm -f cross/<package>/work-x64-7.2/tc_vars* cross/<package>/work-x64-7.2/.stage1-tcvars_done
make -C cross/<package> arch-x64-7.2
```
`stage0` writes `tc_vars.mk`, `tc_vars.overlay.mk` and `tc_vars.synology.mk` at parse time; `stage1` writes the rest of the set.

### Cross-Compiler Not Found

Ensure the toolchain is fully extracted:
```bash
ls toolchain/syno-x64-7.2/work/x86_64-pc-linux-gnu/bin/
```

## Related Documentation

- [Architecture](architecture.md) - Build pipeline overview
- [Makefile System](makefile-system.md) - mk/*.mk file details
- [Reference: Architectures](../reference/architectures.md) - Complete architecture reference
