<h1>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/brand/header-dark.svg">
  <img src=".github/brand/header-light.svg" alt="Xila Native Zig app template - A Zig starter for your first native Xila application." width="1280">
</picture>
</h1>

[Documentation](https://www.xila.dev/docs/) ·
[Community](https://matrix.to/#/#xila:anneraud.fr)

Build a small native application in Zig for the Xila embedded OS. The starter
opens a window with a label and a button. Each press of the button updates the
label.

The firmware must include graphics. To start the executable from a file, it must
also include the native loader. A native application shares memory with Xila, so
run only code that you trust. For an application in a
sandbox, use the
[WebAssembly Zig template](https://github.com/xila-project/wasm_zig_application_template).

## Requirements

The host must run Linux: the `sdk:build` task uses `flock`, `mv -T` and GNU tar.
Install [mise](https://mise.jdx.dev/) and the host tools. On Debian or Ubuntu,
run the following commands.

```sh
sudo apt-get update
sudo apt-get install git clang lld llvm cmake make zstd python3
# Install the compiler runtime for each embedded target you intend to build.
sudo apt-get install gcc-arm-none-eabi
sudo apt-get install gcc-riscv64-unknown-elf
```

Use CMake 3.20 or newer, GNU tar, and Python 3.12 or newer. If the distribution
ships an older Python, set `UV_PYTHON=3.12` in your environment so uv can install
and select Python 3.12. The RISC-V toolchain needs the `rv32imac` / `ilp32`
multilib. Instead of installing the packages by hand, run
`mise run sdk:build --install-packages` to let the pinned Core checkout's
`ci:packages-sdk*` task for the selected target install them with `sudo` and
`apt-get`. CI does the same.

mise installs Zig 0.17.1. Zig makes one object. The linker and the C library of the
Xila SDK make the executable, which is the reason for the other tools.

The first SDK build needs network access for the pinned Core source, the mise
and uv tools, and Core's pinned picolibc source. Keep the caches and the checkout
under `target/core/` to rebuild offline after the first build.

## Create your application

1. Select **Use this template** on GitHub and clone your new repository, or
   clone this repository directly.
2. Set your package identifier and version in `xila-package.json`. If you rename
   the executable, update its name in `CMakeLists.txt`, `mise.toml`,
   `xila-package.json` and `shortcuts/main.json`.
3. Edit `src/main.zig` to implement your application. The application name and icon
   are in `src/main.zig` (the running application) and in `shortcuts/main.json`
   (the launcher).
4. Make the repository your own:
   - Replace the header at the top of this README and delete `.github/brand/`,
     which holds the Xila template header assets and their notice.
   - Replace the "Part of Xila" footer at the bottom of this README.
   - Replace the copyright holder in `LICENSE`, or choose another license.
   - Rewrite the License section below to match.

## Build a package

Install the package builder on the host. Download the program for your computer from
the [release page](https://github.com/xila-project/package_manager/releases/tag/xila-package-builder-v0.11.0)
and put `xila-package` in a directory of your `PATH`. With Rust, you can build it
instead:

```sh
cargo install --locked --git https://github.com/xila-project/package_manager \
  --tag xila-package-builder-v0.11.0 xila-package-builder
```

Review the mise configuration before trusting it. From the project directory,
prepare the SDK once for your target.

```sh
mise trust
mise run sdk:build
```

Build a package with the prepared SDK. The builder runs CMake, and `mise exec`
supplies Zig to it.

```sh
mise exec -- xila-package build .
```

The result is `target/example.xila.native-zig-app-0.1.0.xpk` for Linux x86-64.
For another target, set `XILA_SDK_TARGET` when preparing the SDK and pass the
same triple to `mise exec -- xila-package build . --target <triple>`. Use `--output` to give
each target a distinct archive path.

The builder does not replace a package. Before you build the same version again,
delete the old package or give another path with `--output`.

To check the archive signature on the host, build with a signing seed and
verify the result with the corresponding public key.

```sh
mise exec -- xila-package build . --signing-key <seed> --output target/signed.xpk
xila-package verify target/signed.xpk <public-key>
```

The on-device installer accepts a native archive when its target is compatible
with the target of the firmware. For a signed archive, copy the archive and your
public key to the device, then run the following command.

```text
sudo package install <archive> --public-key <public-key>
```

The executable starts only if the firmware includes the native loader. See
[Native packages](https://github.com/xila-project/applications/blob/main/executables/package/README.md#native-packages)
in the documentation of the installer.

## Build and check an executable

Review the configuration before trusting it. The SDK task fetches Core at the
exact `core_revision` in `mise.toml` and runs Core's SDK build.

```sh
mise trust
mise run sdk:build
mise run build
mise run check
```

The default target is Linux x86-64. Find the unpacked SDK through
`target/sdk/<target>/current/` and the application at
`target/sdk/<target>/current/build/<app_name>.elf`. Rerun `build` and `check`
after editing the Zig source. `CMakeLists.txt` converts the header
`xila/graphics.h` to the Zig module `xila` with `zig translate-c`. Read
`build/xila.zig` in the same directory to find the names of the calls.

Set `XILA_SDK_TARGET` for all three tasks to build for another target.

```sh
export XILA_SDK_TARGET=thumbv7em-none-eabihf
mise run sdk:build
mise run build
mise run check
```

| Target | Xila platform |
| --- | --- |
| `x86_64-unknown-linux-gnu` | Linux x86-64 host |
| `thumbv7em-none-eabihf` | Arm Cortex-M4F, hard float |
| `riscv32imac-unknown-none-elf` | RV32IMAC, soft float |

Zig has no code generator for Xtensa, so it cannot build for the ESP32-S3.

### Two output modes

`mise run build` links the application into a loadable static-PIE ELF
(`build/<app_name>.elf`), which `mise run check` validates against the loader
contract. `mise run build:linked` packs the same object with Core's
`tools/sdk/build.py link-archive` into `build/lib<app_name>.a`: a statically linked archive whose only global defined
symbol is the entry `xila_linked_<app_name>`. `mise run check:linked` verifies
that contract with `llvm-nm`: one global `T` symbol, and no weak or unexpected
strong undefined symbol. CI runs both modes for every target.

```sh
mise run build:linked
mise run check:linked
```

Mount the archive in the firmware with `xila-executable`'s linked-program
support:

```rust
xila::executable::linked_executable!(unsafe pub Hello => xila_linked_hello, exclusive, stack_size = 64 * 1024);
```

`xila_linked_start` resets the SDK and POSIX runtime state on every launch,
including after a cancellation, while the global variables of the application
persist across launches of the same program.

Run `mise run format:zig` to format the Zig sources.

## Run through Core's host loader

The published board images do not include the loader for native executables.
It is a developer feature (`native-dev`) of
[Platforms](https://github.com/xila-project/platforms), and it does not sandbox
the program.

Today you can exercise the Linux x86-64 ELF through Core's
[SDK host tests](https://github.com/xila-project/core/blob/main/libraries/executable/tests/sdk.rs).
In a separate Core checkout at the SDK revision, run
`cargo test --locked -p xila-executable --features native-dev --test sdk`.
To load your own ELF, use the same test helpers to register `NativeFormat` and
install the executable in the test VFS. Pass its VFS path and arguments to
`execute_with`, redirect stdout and stderr to test files, and use `join` to
read the exit status.

## Update the SDK pin

Look up Core's main revision with
`git ls-remote https://github.com/xila-project/core.git refs/heads/main`.
Review the revision and put its full SHA in `core_revision` in `mise.toml`.
Verify the pin on all three targets before committing it.

```sh
sh -ec '
for target in x86_64-unknown-linux-gnu thumbv7em-none-eabihf riscv32imac-unknown-none-elf; do
  XILA_SDK_TARGET="$target" mise run sdk:build
  XILA_SDK_TARGET="$target" mise run build
  XILA_SDK_TARGET="$target" mise run check
  XILA_SDK_TARGET="$target" mise run build:linked
  XILA_SDK_TARGET="$target" mise run check:linked
done' && git add mise.toml && git commit -m "Update the Xila Core SDK pin"
```

The commit only runs when every target builds and passes the check.

`sdk:build` owns SDK acquisition and stages the toolchain and checker at the
same paths on every build. Release archives are tracked in
[xila-project/core#762](https://github.com/xila-project/core/issues/762).

Each pin leaves a checkout under `target/core/<sha>` and a staging directory
`target/sdk/<target>/sdk.*` for every SDK build. Once you no longer need an
older pin, you can delete its `target/core/<sha>` checkout and the `sdk.*`
directories that `current` no longer points to, or the whole `target/`
directory, including the `target/core/<sha>.lock` files. The next `sdk:build`
fetches what it needs again.

`sdk:build` runs Core's own `mise run sdk:build` with mise's configuration search
stopped at this repository, so this repository's `[vars]` and `[tools]` don't
change Core's build. Environment variables still reach it: mise exports this
repository's `[env]` to the task, so avoid setting compiler variables such as
`CC` or `CFLAGS` there. Your global mise configuration also still applies.

## License

This template is released under the [MIT License](LICENSE), except the
`.github/brand/` header assets, which are covered by their own notice.
Applications created from it may use any license. If you redistribute a binary
linked with picolibc, include the SDK's `COPYING.picolibc`; the
[Xila native SDK documentation](https://github.com/xila-project/core/blob/main/libraries/abi/application/sdk/README.md)
gives the SDK and compiler runtime license details.

<!-- xila:footer:start -->

---

Part of **[Xila](https://www.xila.dev/)** ·
[Repositories](https://github.com/xila-project) ·
[Community](https://matrix.to/#/#xila:anneraud.fr)

Special thanks to [Martin Legand](https://www.behance.net/martinlegand) for generously designing the Xila logo.

<!-- xila:footer:end -->
