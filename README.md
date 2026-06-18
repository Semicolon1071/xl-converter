<div align="center">
    <img src="assets/icons/logo.svg" style="width: 120px; height: auto;">
<h3 align="center">XL Converter</h3>

Easy-to-use image converter for modern formats.

Available for Windows and Linux.

![](misc/images/screenshot_0.png)

Read the [Manual](https://xl-docs.codepoems.eu)
</div>

## Features

#### JPEGLI

Generate fully compatible JPEG images with up to [35% better compression ratio](https://opensource.googleblog.com/2024/04/introducing-jpegli-new-jpeg-coding-library.html).

#### Format Support

Maximize image compression with **JPEG XL** and **AVIF**. Also available: **WebP**, **JPEG**, and **PNG**.

#### Parallel Encoding

Run encoders in parallel for increased throughput.

#### Lossless JPEG Transcoding

Reduce the file size of your JPEG images by 16% - 22% with Lossless JPEG Transcoding. This process is reversible.

#### Downscaling

Scale down images to resolution, percent, shortest (and longest) side, and megapixels.

## Download

[Official website](https://codepoems.eu/xl-converter)

## Building from Source

> [!NOTE]
> The recommended way of using XL Converter is through the [official binary releases](https://codepoems.eu/xl-converter). The building process is time-consuming.

### Prerequisites

- [uv](https://docs.astral.sh/uv/getting-started/installation/) (Python package manager)
- [git](https://git-scm.com/)

### Local Development Setup

Clone the repo:

```bash
git clone -b stable --depth 1 https://github.com/JacobDev1/xl-converter.git
cd xl-converter
```

Run the application:

```bash
uv run python main.py
```

That's it! `uv run` automatically creates and manages the virtual environment for you.

**Optional:** If you're using an IDE, you may want to set up the Python interpreter path explicitly:

```bash
uv sync --group dev
```

Then configure your editor to use the Python at `.venv/bin/python` (or `.venv\Scripts\python` on Windows).

Useful Makefile entry points:

```bash
make help
make setup-dev
make test
make test-convert
```

### Windows 10

Additional prerequisites:

- [Python 3.13](https://python.org/downloads/) (check `Add python.exe to PATH`)
- [MSYS2](https://msys2.org/)
- Visual Studio 2022 (with Windows 10 or 11 SDK)
- [Inno Setup 6](https://jrsoftware.org/isinfo.php)
- [7-Zip](https://www.7-zip.org/) installed at `C:\Program Files\7-Zip\7z.exe`
- Latest [vc_redist](https://aka.ms/vs/17/release/vc_redist.x64.exe)

Launch MSYS2 MINGW64 and run:

```bash
pacman -Syu
```

If MSYS2 asks to restart, agree, and relaunch it.

Install packages:

```bash
pacman -S --needed \
    git \
    cmake \
    wget \
    make \
    nasm \
    base-devel \
    mingw-w64-x86_64-gcc \
    mingw-w64-x86_64-toolchain \
    mingw-w64-x86_64-cmake \
    mingw-w64-x86_64-ninja \
    mingw-w64-x86_64-gtest \
    mingw-w64-x86_64-giflib \
    mingw-w64-x86_64-libpng \
    mingw-w64-x86_64-libjpeg-turbo \
    mingw-w64-x86_64-rust \
    mingw-w64-x86_64-7zip
```

Relaunch MSYS2 MINGW64 again.

> [!IMPORTANT]
> If you installed or upgraded any package, restart the MSYS2 environment. Otherwise, building will start failing for random reasons.

Run each build target individually; each has additional requirements:

- `make libjpeg-turbo`
- `make libavif`
- `make imagemagick`
- `make libjxl`
- `make oxipng`
- `make exiftool`

After building dependencies, follow the [Local Development Setup](#local-development-setup) above.

For final Windows bundles, open native CMD (not MSYS2), enter the project directory, and run the Windows build orchestrator:

```cmd
python misc\build_scripts\windows\build.py
```

The script runs tests, syncs the uv environment, builds and installs the PyInstaller bootloader, and exports the portable archive and Inno Setup installer to `dist/`. Use `--skip-tests` to skip tests or `--force-clean` to rebuild the local `.venv` and PyInstaller checkout.

### Linux (Ubuntu-based)

Additional prerequisites:

- Docker or Podman (set up to run without root). The Makefile auto-detects Docker first, then Podman. Set `CONTAINER_RUNTIME=docker` or `CONTAINER_RUNTIME=podman` to override.

Install packages:

```bash
sudo apt update
sudo apt install git make curl
```

Install [xcb QPA](https://doc.qt.io/qt-6/linux-requirements.html) dependencies:

```bash
sudo apt install '^libxcb.*-dev' libfontconfig1-dev libfreetype6-dev libx11-dev libx11-xcb-dev libxext-dev libxfixes-dev libglu1-mesa-dev libxrender-dev libxi-dev libxkbcommon-dev libxkbcommon-x11-dev
```

Compile dependencies:

```bash
make deps
```

To force a specific container runtime:

```bash
make deps CONTAINER_RUNTIME=podman
```

After building dependencies, follow the [Local Development Setup](#local-development-setup) above.

For final Linux bundles, use the containerized build:

```bash
make build-linux
```

This runs the build in a container, builds and installs the PyInstaller bootloader, runs the test suites, and exports the `.7z`, `.AppImage`, and `version.json` artifacts to `dist/`.

### macOS

> [!NOTE]
> The native macOS support is experimental. Use Wine instead.

Additional prerequisites:

- [MacPorts](https://macports.org/)
- [Rust](https://www.rust-lang.org/)

Add the following line to `/opt/local/etc/macports/macports.conf`:

```txt
macosx_deployment_target 11.0
```

Install dependencies:

```bash
sudo port -s install nasm cmake git wget gtest coreutils ninja gmake gsed pkgconfig +universal llvm-17 clang-17 giflib5 +universal libjpeg-turbo +universal libpng +universal zlib +universal brotli +universal webp +universal libiconv +universal libomp +universal imath +universal glib2 +universal gettext +universal openjpeg +universal lcms2 +universal fontconfig +universal freetype +universal libjxl +universal libheif +universal liblqr +universal tiff +universal libtool +universal
```

Run each build target individually:

- `make libjpeg-turbo`
- `make libjxl`
- `make libavif`
- `make oxipng`
- `make imagemagick`

After building dependencies, follow the [Local Development Setup](#local-development-setup) above. A complete macOS Makefile bundle orchestrator is not present in this tree, so treat native macOS bundling as experimental.

For experimental manual packaging, clone PyInstaller, compile the bootloader, install it into the project environment, and run `build.py` on macOS:

```bash
uv sync --no-dev
git clone -b v6.11.1 --depth 1 https://github.com/pyinstaller/pyinstaller.git misc/pyinstaller
cd misc/pyinstaller/bootloader
uv run --project ../../.. python waf all --clang
cd ../../..
uv pip install --project . misc/pyinstaller
uv run python build.py
```

The exported bundle is for testing and is not expected to work on another machine.

## Info

> [!TIP]
> To manage multiple Python versions on Windows, you can use: the `py` launcher or pyenv-win.

## Testing

### Unit Tests

```bash
make test
```

You can control which tests to run. Run `uv run python test.py --help` to learn more.

Additional pytest targets:

```bash
make test-no-cache
make test-slowest
make coverage
```

### Functional Tests

`test_convert.py` is a separate test suite focusing on validating program's output.

#### Linux

```bash
sudo apt install xvfb
make test-convert
```

Run a single functional test with:

```bash
make test-convert name=<test>
```

#### Windows

```bash
uv run python test_convert.py
```

## Contributing

Before contributing to issues or sending pull requests, please review [CONTRIBUTING.md](./.github/CONTRIBUTING.md).
