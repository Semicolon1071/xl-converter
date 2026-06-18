#!/usr/bin/env python3
"""
A build orchestrator for Windows.

Run from a native Win32 shell.
"""

import argparse
import shutil
import tempfile
import sys
import subprocess
from pathlib import Path
import logging
import os
import platform
import stat

INNOSETUP_PATH = Path('C:/Program Files (x86)/Inno Setup 6/ISCC.exe')
SEVENZIP_PATH = Path('C:/Program Files/7-Zip/7z.exe')     # Used by the other build.py
PYINSTALLER_TAG = 'v6.11.1'
RUN_DIR = Path.cwd()
VENV_DIR = RUN_DIR / '.venv'
PYINSTALLER_DIR = RUN_DIR / 'misc' / 'pyinstaller'

logging.basicConfig(level=logging.INFO, format='[%(levelname)s] %(message)s')
logger = logging.getLogger(__name__)

def check_exists(path: Path, what: str) -> None:
    """Raises FileNotFoundError if a file does not exists, does not raise anything if it does."""
    if not path.exists():
        raise FileNotFoundError(f'{what} not found at {path}')

def check_tools(*tools: str) -> None:
    for tool in tools:
        if shutil.which(tool) is None:
            raise Exception(f'{tool} was not found in PATH')

def run(cmd: list[str], cwd: str | Path | None = None) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(cmd, cwd=cwd, check=True, stderr=subprocess.PIPE)
    except subprocess.CalledProcessError as e:
        logger.error(f"Command failed\n\t{cmd}\n\tstderr: {e.stderr}")
        raise

def remove_read_only(path: str) -> None:
    """Removes "Read-only" attribute from files and folders recursively."""
    for file_path in Path(path).rglob("*"):
        if file_path.is_file():
            try:
                file_path.chmod(stat.S_IWRITE)
            except Exception as e:
                raise OSError(f"[removeReadOnly] Failed to remove \"Read-only\" attribute. {e}")

def rmtree(path: str | Path) -> None:
    """Wrapper for shutil.rmtree. Handles Read-only attributes."""
    remove_read_only(path)
    shutil.rmtree(path)

def check_msvc_installed() -> None:
    try:
        proc = subprocess.run(
            [
                os.path.expandvars(r'%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe'),
                '-latest',
                '-products', '*',
                '-requires', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
                '-property', 'installationPath',
                '-nologo'
            ],
            text=True,
            check=True,
            capture_output=True,
        )
        if not proc.stdout.strip():
            raise Exception('Visual Studio exists but C++ build tools are not installed.')
    except (FileNotFoundError, subprocess.CalledProcessError) as e:
        raise Exception('Visual Studio with Windows 10 or 11 SDK and C++ build tools is required.') from e

def check_environ() -> None:
    if platform.system() != "Windows":
        raise Exception("Run this script on Windows.")

    if 'MSYSTEM' in os.environ:
        raise Exception('Run this script from CMD.')

    if any(not os.path.isdir(d) for d in ('core', 'data', 'misc', 'ui')):
        raise Exception('Run this script from project\'s root directory.')

def uv_sync(groups: list[str] | None = None, no_dev: bool = False) -> None:
    cmd = ['uv', 'sync']
    if no_dev:
        cmd.append('--no-dev')
    if groups:
        for group in groups:
            cmd.extend(['--group', group])
    run(cmd, cwd=RUN_DIR)

def uv_run(*args: str, cwd: str | Path | None = None) -> subprocess.CompletedProcess:
    return run(['uv', 'run', '--project', str(RUN_DIR), *args], cwd=cwd or RUN_DIR)

def pyinstaller_available() -> bool:
    return subprocess.run(
        ['uv', 'run', '--project', str(RUN_DIR), 'python', '-c', 'import PyInstaller'],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        cwd=RUN_DIR,
    ).returncode == 0

def build_cli(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description='Windows build orchestrator')
    parser.add_argument(
        '--skip-tests',
        action='store_true',
        help='Skip tests.'
    )
    parser.add_argument(
        '--force-clean',
        action='store_true',
        help='Delete old environments.'
    )
    parser.add_argument(
        '--inno-path',
        default=INNOSETUP_PATH,
        help='Path to Inno Setup compiler (ISCC.exe).'
    )
    parser.add_argument(
        '--pyinstaller-tag',
        default=PYINSTALLER_TAG,
        help='PyInstaller git tag.'
    )
    return parser.parse_args(argv)

def main() -> None:
    # ArgumentParser
    args = build_cli()

    # Prepare EXEs
    inno_exe = Path(args.inno_path)

    check_environ()
    check_exists(inno_exe, 'Inno Setup (ISCC.exe)')
    check_tools('git', 'uv')
    check_exists(SEVENZIP_PATH, '7zip')
    check_msvc_installed()

    # Clean
    if args.force_clean:
        if VENV_DIR.exists():
            rmtree(VENV_DIR)
        if PYINSTALLER_DIR.exists():
            rmtree(PYINSTALLER_DIR)

    # Run tests
    if not args.skip_tests:
        uv_sync(['dev'])
        uv_run('python', str(RUN_DIR / 'test.py'))
        uv_run('python', str(RUN_DIR / 'test_convert.py'))

    # Setup build environment
    uv_sync(no_dev=True)

    # Setup PyInstaller if not already installed
    if not pyinstaller_available():
        if not PYINSTALLER_DIR.exists():
            run(['git', 'clone', '--depth', '1', '-b', args.pyinstaller_tag, 'https://github.com/pyinstaller/pyinstaller.git', PYINSTALLER_DIR])
        bootloader = PYINSTALLER_DIR / 'bootloader'

        # Build bootloader
        uv_run('python', str(bootloader / 'waf'), 'all', cwd=bootloader)
        run(['uv', 'pip', 'install', '--project', str(RUN_DIR), str(PYINSTALLER_DIR)], cwd=RUN_DIR)
        if not pyinstaller_available():
            raise Exception('PyInstaller installation did not register in the project environment.')

    # Build
    with tempfile.TemporaryDirectory() as tmp_dir:
        export_dir = Path(tmp_dir) / 'export'
        export_dir.mkdir()
        dist_dir = RUN_DIR / 'dist'

        # Portable
        uv_run('python', str(RUN_DIR / 'build.py'), '-b', 'portable')
        for f in dist_dir.glob('*.7z'):
            shutil.move(str(f), str(export_dir))

        # InnoSetup
        uv_run('python', str(RUN_DIR / 'build.py'), '-b', 'innosetup', '-u')
        run([str(inno_exe), 'install.iss'], cwd=dist_dir)
        for f in (dist_dir / 'Output').glob('*.exe'):
            shutil.move(str(f), str(export_dir))
        for f in dist_dir.glob('*.json'):
            shutil.move(str(f), str(export_dir))

        # Move build artifacts
        rmtree(dist_dir)
        dist_dir.mkdir()
        for i in export_dir.iterdir():
            shutil.move(str(i), str(dist_dir))

    logging.info('Build artifacts in ./dist/')

if __name__ == '__main__':
    try:
        main()
    except Exception as e:
        logger.error(f'{e}\nBuild aborted')
        sys.exit(1)
