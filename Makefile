SHELL               := bash
PYTHON              := python
BIN_DIR             := bin
SCRIPT_DIR          := misc/build_scripts
CONTAINER_RUNTIME   ?=
container_runtime   = $(or $(CONTAINER_RUNTIME),$(shell if command -v docker >/dev/null 2>&1; then printf docker; elif command -v podman >/dev/null 2>&1; then printf podman; fi))

# Detect host OS
UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Linux)
  PLAT ?= linux
else ifeq ($(UNAME_S),Darwin)
  PLAT ?= macos
else ifneq (,$(MSYSTEM))
  ifneq ($(MSYSTEM),MINGW64)
    $(error Please run this Makefile in a MINGW64 shell. Current shell: $(MSYSTEM))
  endif
  PLAT ?= win
else ifneq (,$(findstring CYGWIN,$(UNAME_S)))
  PLAT ?= win
else
  PLAT ?= linux
endif

# Tool list
TOOLS := libjxl libavif imagemagick libjpeg-turbo oxipng

# Tool layout
bin_dir_linux := $(BIN_DIR)/linux
bin_dir_win   := $(BIN_DIR)/win
bin_dir_macos := $(BIN_DIR)/macos

bins_linux_libjxl        := cjxl djxl jxlinfo cjpegli
dest_linux_libjxl        :=
bins_linux_libavif       := avifenc avifdec
dest_linux_libavif       :=
bins_linux_imagemagick   :=
dest_linux_imagemagick   := imagemagick
bins_linux_libjpeg-turbo := jpegtran
dest_linux_libjpeg-turbo :=
bins_linux_oxipng        := oxipng
dest_linux_oxipng        :=

bins_win_libjxl          :=
dest_win_libjxl          := libjxl
bins_win_libavif         :=
dest_win_libavif         := libavif
bins_win_imagemagick     :=
dest_win_imagemagick     := imagemagick
bins_win_libjpeg-turbo   := jpegtran
dest_win_libjpeg-turbo   :=
bins_win_oxipng          :=
dest_win_oxipng          := oxipng

bins_macos_libjxl        := cjxl djxl jxlinfo cjpegli
dest_macos_libjxl        :=
bins_macos_libavif       :=
dest_macos_libavif       := libavif
bins_macos_imagemagick   :=
dest_macos_imagemagick   := imagemagick
bins_macos_libjpeg-turbo := jpegtran
dest_macos_libjpeg-turbo :=
bins_macos_oxipng        :=
dest_macos_oxipng        := oxipng

# Help
.PHONY: help usage
help:
	@echo "Usage: make <target> [PLAT=linux|win|macos] [CONTAINER_RUNTIME=<runtime>]"
	@echo "Container builds auto-detect Docker first, then Podman."
	@echo ""
	@echo "Setup:"
	@echo "  setup           Install runtime dependencies with uv"
	@echo "  setup-dev       Install runtime and development dependencies with uv"
	@echo ""
	@echo "Dependency tools:"
	@echo "  deps            Build all platform dependency tools"
	@echo "  $(TOOLS)"
	@echo "  exiftool        Build ExifTool on Windows and macOS"
	@echo ""
	@echo "Bundles and archives:"
	@echo "  build           Build the current platform bundle"
	@echo "  build-linux     Build Linux .7z and AppImage artifacts in a container"
	@echo "  build-win       Print native Windows build instructions"
	@echo "  build-macos     Explain current macOS bundle status"
	@echo "  build-all       Build dependencies and the current platform bundle"
	@echo "  src             Create a source archive under dist/"
	@echo ""
	@echo "Testing:"
	@echo "  test            Run the main pytest suite"
	@echo "  test-convert    Run functional conversion tests"
	@echo "  test-convert name=<test>  Run one functional conversion test"
	@echo "  test-no-cache   Run pytest with a cleared cache"
	@echo "  test-slowest    Show the slowest pytest tests"
	@echo "  coverage        Generate terminal and HTML coverage reports"
	@echo ""
	@echo "Maintenance:"
	@echo "  clean           Remove local test/build cache directories"
	@echo "  validate-appstream  Validate AppStream metadata with flatpak-builder-lint"
	@echo ""
	@echo "Examples:"
	@echo "  make setup-dev"
	@echo "  make test-convert name=test_jpeg_to_png"
	@echo "  make build-linux CONTAINER_RUNTIME=podman"

usage: help

# Prevent Linux DE from freezing.
ifeq ($(PLAT),linux)
  BUILD_JOBS := $(shell nproc 2>/dev/null || echo 1)
  ifneq ($(XDG_CURRENT_DESKTOP),)
    ifneq ($(BUILD_JOBS),1)
      BUILD_JOBS := $(shell expr $(BUILD_JOBS) - 1)
    endif
  endif
endif

# Usage: require_container_runtime
define require_container_runtime
	$(eval _CONTAINER_RUNTIME := $(container_runtime))
	@if [ -z "$(_CONTAINER_RUNTIME)" ]; then \
		echo "Error: this target requires Docker or Podman. Install one, or set CONTAINER_RUNTIME=docker|podman."; \
		exit 1; \
	fi
	@if ! command -v "$(_CONTAINER_RUNTIME)" >/dev/null 2>&1; then \
		echo "Error: container runtime '$(_CONTAINER_RUNTIME)' was not found. Install Docker or Podman, or set CONTAINER_RUNTIME=docker|podman."; \
		exit 1; \
	fi
endef

# Usage: container_build <Dockerfile> <src> <dst>
define container_build
	mkdir -p $(3)
	$(_CONTAINER_RUNTIME) build --build-arg BUILD_JOBS=$(BUILD_JOBS) -f $(1) --progress=plain --iidfile tmp.txt . && \
	image_id=$$(cat tmp.txt) && \
	container_id=$$($(_CONTAINER_RUNTIME) create $${image_id}) && \
	$(_CONTAINER_RUNTIME) cp $${container_id}:$(2) $(3) && \
	$(_CONTAINER_RUNTIME) rm $${container_id} && \
	$(_CONTAINER_RUNTIME) rmi -f $${image_id}
	rm tmp.txt
endef

.PHONY: $(TOOLS)
$(TOOLS): %: build-%-$(PLAT)

.PHONY: deps
deps: $(TOOLS)

ifeq ($(PLAT),win)
deps: build-exiftool-win
endif
ifeq ($(PLAT),macos)
deps: build-exiftool-macos
endif

.PHONY: build
build: build-$(PLAT)

.PHONY: build-linux
build-linux:
	$(call require_container_runtime)
	rm -rf dist
	$(call container_build,$(SCRIPT_DIR)/linux/Dockerfile.build,/export/.,dist)

.PHONY: build-win
build-win:
	@echo "Cannot call from MSYS2 to avoid runtime mismatch when bundling. Open CMD and run:"
	@echo "python misc\build_scripts\windows\build.py"

.PHONY: build-macos
build-macos:
	@echo "macOS Makefile bundle orchestration is not available in this tree."
	@echo "Dependency tool builds and experimental manual packaging are documented in README.md."
	@exit 1

.PHONY: build-all
build-all: deps build

define build_cleanup
	@rm -rf \
		$(addprefix $(bin_dir_$(PLAT))/, $(bins_$(PLAT)_$(1))) \
		$(if $(dest_$(PLAT)_$(1)),\
			$(bin_dir_$(PLAT))/$(dest_$(PLAT)_$(1)))
endef

.PHONY: build-%-win
build-%-win:
	@echo "Building $*"
	$(call build_cleanup,$*)
	bash $(SCRIPT_DIR)/windows/$*.sh

.PHONY: build-%-linux
build-%-linux:
	$(call require_container_runtime)
	@echo "Building $*"
	$(call build_cleanup,$*)
	$(call container_build,$(SCRIPT_DIR)/linux/Dockerfile.$*,/src/bin/.,$(bin_dir_linux)$(if $(dest_linux_$*),/$(dest_linux_$*),))

.PHONY: build-%-macos
build-%-macos:
	@echo "Building $*"
	$(call build_cleanup,$*)
	bash $(SCRIPT_DIR)/macos/$*.sh

.PHONY: exiftool
ifeq ($(PLAT),win)
exiftool:
	@rm -rf ./bin/win/exiftool
	bash $(SCRIPT_DIR)/windows/exiftool.sh
else ifeq ($(PLAT),macos)
exiftool:
	@rm -rf ./bin/macos/exiftool
	bash $(SCRIPT_DIR)/macos/exiftool.sh
else
exiftool:
	$(error The 'exiftool' target is only available on Windows and macOS)
endif

# Misc.

.PHONY: clean
clean:
	rm -rf _pyinstaller __pycache__ htmlcov .coverage .pytest_cache

.PHONY: src
src:
	rm -rf ./dist
	mkdir -p dist/src
	
	cp .gitignore .rsync-exclude
	sed -i '/^\/bin\//d; /^\/misc\//d' .rsync-exclude
	rsync -a --exclude-from=.rsync-exclude --exclude=.git --exclude=screenshots ./ dist/src/
	rm .rsync-exclude

	cd dist && 7z a -t7z -mx1 src_`date +%Y%m%d_%H%M%S`.7z src/
	rm -rf ./dist/src

.PHONY: setup
setup:
	uv sync --no-dev

.PHONY: setup-dev
setup-dev:
	uv sync --group dev

# Testing

.PHONY: test
test:
	uv run python test.py

.PHONY: test-slowest
test-slowest:
	uv run python -m pytest --durations=10 --durations-min=0.02 tests/

.PHONY: test-no-cache
test-no-cache:
	uv run python -m pytest --cache-clear tests/

.PHONY: test-convert
test-convert:
	@if [ -n "$(name)" ]; then \
		QT_QPA_PLATFORM=offscreen xvfb-run -a uv run python -m unittest test_convert.TestMainWindow.$(name); \
	else \
		QT_QPA_PLATFORM=offscreen xvfb-run -a uv run python test_convert.py; \
	fi

.PHONY: coverage
coverage:
	uv run python -m pytest --cov=core --cov=ui --cov=main --cov=data --cov=build --cov-report term-missing tests/
	uv run coverage html

.PHONY: validate-appstream
validate-appstream:
	flatpak run --command=flatpak-builder-lint org.flatpak.Builder appstream ./misc/eu.codepoems.xl-converter.metainfo.xml
