# Qt 6.8.3 SDK for Raspberry Pi Zero 2 W (GitHub Actions)

The workflow `.github/workflows/build-qt-sdk.yml` cross-compiles Qt 6.8.3 for the
Raspberry Pi Zero 2 W (Cortex-A53, Raspberry Pi OS Bookworm 64-bit). It follows
the same steps and configuration as `build-rpi-zero2w-aarch64-qt-6.8.3.sh`
(build recipe 4), split into separate stages. It produces one compressed SDK
that holds the cross toolchain, the sysroot, target Qt and host Qt.

## Running it

**Actions → Build Qt SDK for Raspberry Pi Zero 2 W → Run workflow**

| Input | Default | Meaning |
|---|---|---|
| `skip_modules` | empty | Comma-separated add-on modules to leave out (`qtshadertools`/`qtdeclarative` are required) |
| `trim_sysroot` | `true` | Remove docs, locales, icons, browsers, firmware and kernel modules from the sysroot |
| `create_release` | `true` | Publish the SDK as a GitHub release (it is always uploaded as a run artifact too) |
| `image_url` | Bookworm 2025-05-13 | Raspberry Pi OS arm64 image |

## Stages

```
plan ─┬─ toolchain ── sysroot ─┐
      └─ host-qt ──────────────┴─ qtbase ── quick ─┬─ network ─────────────────────┐
                                                   └─ tools-3d ── media ── extras ─┴─ package ── release
```

| # | Job | What it does (function in the original script) |
|---|---|---|
| 0 | Plan | Validates `skip_modules`, shows which modules each stage builds (`select_modules`) |
| 1 | Cross toolchain | Downloads Arm GNU 12.2.rel1, checks its SHA-256, checks for GCC 12 (`download_gnu_toolchain`) |
| 1 | Host Qt tools | Installs x86_64 Qt 6.8.3 with aqtinstall and checks the code generators (`install_host_qt`) |
| 2 | Sysroot | Downloads the image, loop-mounts the rootfs, adds the glibc development overlay, the EGLFS/KMS and module `-dev` packages and OpenSSL, writes the CMake toolchain file and tests C/C++ linking (`download_image` … `test_toolchain`) |
| 3 | qtbase | Configures (EGLFS KMS/GBM + LinuxFB, OpenSSL runtime, mtdev off), checks features, builds, installs (`build_qt`, qtbase part) |
| 4–8 | Module stages | Build the 34 add-on modules in dependency order with `qt-configure-module` (`build_qt`, modules part) |
| 9 | Verify and package | OpenSSL runtime, `qt-network-check`, deployment helpers, `verify_output`, then `xz -9e` compression |
| 10 | Release | Publishes the archive and `SHA256SUMS` |

Each stage writes its results to the run's summary page: sizes, the package
versions it picked, the qtbase feature table, a table of module build times and
free disk, ABI checks and the compression ratio. Long build steps print disk,
memory and load every 5 minutes.

### Time and space

* Each job stays under the 6-hour runner limit. `network` runs in parallel
  with `tools-3d → media → extras` because none of those modules use it.
* Jobs pass state to the next job as zstd-compressed artifacts. Only the
  installed `qt-target` goes forward, never build trees. Each module's object
  files and sources are deleted as soon as it is installed.
* Before a heavy job starts, unused preinstalled toolchains (~25 GB) are
  removed. The fixed SDK root `/opt/rpi-zero2w-aarch64-qt` is bind-mounted on
  the disk with the most free space.
* ccache is kept per stage. If a job fails, use **Re-run failed jobs**: earlier
  stages are reused and the retry mostly hits the cache.
* The final archive uses `xz -9e` with name-sorted tar entries to get the
  highest compression ratio. Archives larger than 1.9 GB are split into parts
  for the release.

## Using the SDK

```bash
cat rpi-zero2w-aarch64-qt-6.8.3-sdk.tar.xz.part-* > rpi-zero2w-aarch64-qt-6.8.3-sdk.tar.xz   # only if split
sha256sum -c SHA256SUMS
sudo mkdir -p /opt/rpi-zero2w-aarch64-qt && sudo chown "$USER" /opt/rpi-zero2w-aarch64-qt
tar -xJf rpi-zero2w-aarch64-qt-6.8.3-sdk.tar.xz -C /opt
/opt/rpi-zero2w-aarch64-qt/qt-target/bin/qt-cmake -S myapp -B build -G Ninja && cmake --build build
```

If you extract the SDK somewhere else, run `bash relocate-sdk.sh` in its root
once.

### Qt Creator kit

With Qt Creator closed, run:

```bash
bash /opt/rpi-zero2w-aarch64-qt/register-qtcreator-kit.sh --device <pi-ip> --user <pi-user>
```

This uses Qt Creator's `sdktool` to add the same kit you set up by hand.

| Kit setting | Value |
|---|---|
| C/C++ compiler | `toolchains/arm-gnu-toolchain-12.2.rel1-…/bin/aarch64-none-linux-gnu-gcc` / `g++` |
| Qt version | `qt-target/bin/qmake` (Embedded Linux type) |
| Sysroot | `sysroot` |
| Debugger | `gdb-multiarch`, or the toolchain's own `aarch64-none-linux-gnu-gdb` if that one runs on your host |
| Device | Generic Linux device for the Pi (only with `--device`) |
| CMake | Ninja, plus `CMAKE_TOOLCHAIN_FILE`, `CMAKE_PREFIX_PATH`, `Qt6_DIR`, `QT_HOST_PATH` and `QT_QMAKE_EXECUTABLE` |

Running it again replaces the kit, and `--remove` deletes it. `DEPLOYMENT.txt` and `deploy-qt-runtime.sh` in the SDK explain how to
deploy to the Pi.

## Differences from running the script locally

* Resume flags (`--resume`, `--reconfigure`, `--clean`, `--refresh-deps`) are
  replaced by re-running a failed job, plus ccache.
* The host also installs `libwayland-bin` (wayland-scanner, used by qtwayland),
  `zstd` and `ccache`.
* The sysroot is trimmed of files a cross-compiler never reads (set
  `trim_sysroot: false` to keep the full image).
