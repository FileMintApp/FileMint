#!/usr/bin/env python3
"""Build, sign and install FileMint Debug on the current development Mac."""
import argparse
import ctypes
from dataclasses import dataclass
import fcntl
import os
from pathlib import Path
import platform
import plistlib
import re
import subprocess
import sys
import tempfile
import time


ROOT = Path(__file__).resolve().parent.parent
APP = Path("/Applications/FileMint.app")
BUILD_APP_NAME = "FileMint.bundle"
APP_ID = "io.github.daigua.filemint"
FINDER_ID = APP_ID + ".findersync"
FINDER = Path("Contents/PlugIns/FileMintFinderSync.appex")
FINDER_HOST = Path("/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder")
FINDER_EXECUTABLE = FINDER / "Contents/MacOS/FileMintFinderSync"
LSREGISTER = ("/System/Library/Frameworks/CoreServices.framework/Frameworks/"
              "LaunchServices.framework/Support/lsregister")
DEVELOPER_ID_PREFIX = "Developer ID Application: "


class InstallError(RuntimeError):
    pass


def run(*args, **kwargs):
    return subprocess.run(args, check=True, text=True, **kwargs)


def output(*args):
    return run(*args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout


@dataclass(frozen=True)
class Signature:
    authority: str
    team: str
    requirement: str
    code_hash: str


def signatures(app):
    result = []
    for bundle, identifier in ((app, APP_ID), (app / FINDER, FINDER_ID)):
        metadata = output("/usr/bin/codesign", "--display", "--verbose=4", "-r-", bundle)
        values = [re.search(r"^" + prefix + r"(.+)$", metadata, re.MULTILINE) for prefix in
                  ("Identifier=", "Authority=", "TeamIdentifier=", "designated => ", "CDHash=")]
        if not all(values):
            raise InstallError(f"Missing Developer ID signing metadata for {bundle}")
        actual_id, authority, team, requirement, code_hash = (value[1] for value in values)
        if actual_id != identifier or not authority.startswith(DEVELOPER_ID_PREFIX):
            raise InstallError(f"Unexpected FileMint bundle identifier or signing identity in {bundle}")
        result.append(Signature(authority, team, requirement, code_hash))
    return tuple(result)


def signing_identity(previous):
    available = set(re.findall(r'"(Developer ID Application: [^"\n]+)"',
                               output("/usr/bin/security", "find-identity", "-v", "-p", "codesigning")))
    selected = os.environ.get("APPLE_CODESIGN_IDENTITY")
    if not selected and previous:
        selected = previous[0].authority
    if not selected and len(available) == 1:
        selected = next(iter(available))
    if selected not in available:
        raise InstallError("Select an available Developer ID Application identity with APPLE_CODESIGN_IDENTITY")
    return selected


def verify_copy(app, expected):
    run("/usr/bin/codesign", "--verify", "--deep", "--strict", app)
    if signatures(app) != expected:
        raise InstallError(f"Signed code hashes or identity changed in {app}")


def bundle_key(path):
    if path.is_symlink() or (path.exists() and not path.is_dir()):
        raise InstallError(f"Expected an application directory at {path}")
    try:
        metadata = path.stat()
    except FileNotFoundError:
        return None
    return metadata.st_dev, metadata.st_ino


def move_bundle(source, destination, *, exchange):
    rename = ctypes.CDLL(None, use_errno=True).renamex_np
    rename.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint]
    rename.restype = ctypes.c_int
    rename_swap, rename_excl = 0x02, 0x04  # Darwin <stdio.h>
    if rename(os.fsencode(source), os.fsencode(destination), rename_swap if exchange else rename_excl):
        error = ctypes.get_errno()
        raise OSError(error, os.strerror(error), str(destination))


def replace_bundle(staged, destination, previous_key, expected):
    if bundle_key(destination) != previous_key:
        raise InstallError("The installed bundle changed during preparation. Start a fresh install.")
    candidate_key = bundle_key(staged)
    try:
        move_bundle(staged, destination, exchange=previous_key is not None)
        verify_copy(destination, expected)
    except (Exception, KeyboardInterrupt):
        if bundle_key(destination) == candidate_key and bundle_key(staged) == previous_key:
            if previous_key is None:
                move_bundle(destination, staged, exchange=False)
            else:
                move_bundle(staged, destination, exchange=True)
                print("Restored the previous FileMint bundle.", flush=True)
        raise


@dataclass(frozen=True)
class FinderRegistration:
    path: Path
    election: str
    uuid: str


def finder_registrations():
    listing = output("/usr/bin/pluginkit", "-m", "-A", "-D", "-v", "-i", FINDER_ID)
    entries = []
    for line in listing.splitlines():
        parts = line.split("\t")
        if len(parts) > 1 and parts[-1].startswith("/"):
            election = parts[0].lstrip()[:1]
            uuid = parts[1] if len(parts) > 2 else ""
            entries.append(FinderRegistration(Path(parts[-1]), election, uuid))
    return entries


def unregister_temporary(app, extra_finder=None):
    paths = {app / FINDER, extra_finder}
    for entry in finder_registrations():
        if entry.path in paths:
            run("/usr/bin/pluginkit", "-r", entry.path)
            paths.remove(entry.path)
    if app.is_dir():
        try:
            output(LSREGISTER, "-u", app)
        except subprocess.CalledProcessError as error:
            if "-10814" not in error.stdout:  # No registration for this staged bundle.
                raise


def build_candidate(staged, record, identity):
    build_log = record / "xcodebuild.log"
    print(f"Building arm64 Debug. Build log at {build_log}", flush=True)
    with tempfile.TemporaryDirectory(prefix="build.", dir=record) as temporary:
        derived_data = Path(temporary)
        products = derived_data / "Build/Products/Debug"
        built = products / BUILD_APP_NAME
        try:
            with build_log.open("w") as log:
                run("make", "project", stdout=log, stderr=subprocess.STDOUT)
                run("/usr/bin/xcodebuild", "-project", "FileMint.xcodeproj", "-scheme", "FileMint",
                    "-configuration", "Debug", "-destination", "platform=macOS,arch=arm64",
                    "-derivedDataPath", derived_data, "-clonedSourcePackagesDirPath", ROOT / "build/SourcePackages",
                    "ENABLE_DEBUG_DYLIB=NO", "CODE_SIGNING_ALLOWED=NO", "CODE_SIGNING_REQUIRED=NO", "build",
                    stdout=log, stderr=subprocess.STDOUT)
            run("bash", "scripts/sign_app.sh", built, env=dict(os.environ, APPLE_CODESIGN_IDENTITY=identity))
            run("/usr/bin/ditto", built, staged)
        finally:
            unregister_temporary(built, products / FINDER.name)

    run("bash", "scripts/verify_bundle.sh", staged)
    expected = signatures(staged)
    for bundle, signature in zip((staged, staged / FINDER), expected):
        run("bash", "scripts/verify_developer_id_signature.sh", bundle,
            env=dict(os.environ, APPLE_CODESIGN_IDENTITY=identity, APPLE_TEAM_ID=signature.team))
    return expected


def backup_previous(record, previous):
    archive = record / "previous-FileMint.app.zip"
    run("bash", "scripts/make_zip.sh", APP, env=dict(os.environ, ZIP_PATH=str(archive)))
    with tempfile.TemporaryDirectory(prefix="check-backup.", dir=record) as temporary:
        extracted = Path(temporary) / APP.name
        restored = Path(temporary) / BUILD_APP_NAME
        try:
            run("/usr/bin/ditto", "-x", "-k", archive, temporary)
            extracted.rename(restored)
            verify_copy(restored, previous)
        finally:
            unregister_temporary(restored if restored.is_dir() else extracted, extracted / FINDER)
    print(f"Verified previous app backup at {archive}", flush=True)


def process_ids(executable, *, current_user=False):
    pattern = rf"^{re.escape(str(executable))}([[:space:]]|$)"
    user = ["-u", str(os.getuid())] if current_user else []
    result = subprocess.run(["/usr/bin/pgrep", *user, "-f", pattern], text=True, stdout=subprocess.PIPE)
    if result.returncode == 1:
        return set()
    result.check_returncode()
    return {int(pid) for pid in result.stdout.split()}


def wait_for(check, seconds):
    deadline = time.monotonic() + seconds
    while True:
        result = check()
        if result or time.monotonic() >= deadline:
            return result
        time.sleep(0.5)


def finder_hosted_pids():
    # Open and Save panels can run the same executable under a different host.
    candidates = process_ids(APP / FINDER_EXECUTABLE)
    hosts = process_ids(FINDER_HOST, current_user=True)
    if not candidates or len(hosts) != 1:
        return set()
    result = subprocess.run(["/bin/launchctl", "print", f"pid/{hosts.pop()}"], text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    if result.returncode:
        return set()  # Finder can exit during inspection. Reload remains unverified.
    hosted = set()
    for line in result.stdout.splitlines():
        fields = line.split()
        if (len(fields) == 3 and fields[0].isdigit()
                and (fields[2] == FINDER_ID or fields[2].startswith(FINDER_ID + "."))):
            hosted.add(int(fields[0]))
    return hosted & candidates


def wait_for_finder(previous_pids):
    # A single matching path can be an intermediate registration during replacement.
    deadline = time.monotonic() + 10
    last_entries = last_pids = None
    registration_samples = process_samples = 0
    while True:
        entries = finder_registrations()
        installed = len(entries) == 1 and entries[0].path == APP / FINDER
        enabled = installed and entries[0].election == "+"
        pids = finder_hosted_pids() if enabled else set()
        registration_samples = registration_samples + 1 if entries == last_entries else 1
        process_samples = process_samples + 1 if pids == last_pids else 1
        last_entries, last_pids = entries, pids
        stable = installed and registration_samples >= 3
        reloaded = process_samples >= 3 and len(pids) == 1 and pids.isdisjoint(previous_pids)
        if stable and (not enabled or reloaded):
            return entries[0], reloaded
        if time.monotonic() >= deadline:
            if not stable:
                paths = ", ".join(str(entry.path) for entry in entries) or "none"
                raise InstallError(f"Expected one stable Finder extension at the installed path. Registrations: {paths}")
            if len(pids) > 1:
                raise InstallError(f"Finder is hosting {len(pids)} FileMint extension processes after installation.")
            return entries[0], False
        time.sleep(0.5)


def launch_installed(previous_finder_pids, previous_election):
    # Replacement can already trigger discovery. Forcing re-registration here
    # races Finder's reload. First launch also discovers a new extension.
    run("/usr/bin/open", "-a", APP)
    if not wait_for(lambda: process_ids(APP / "Contents/MacOS/FileMint"), 15):
        raise InstallError(f"Launch did not produce a running FileMint at {APP}")
    print(f"Running FileMint at {APP}", flush=True)

    registration, reloaded = wait_for_finder(previous_finder_pids)
    print(f"Finder extension registered at {registration.path}", flush=True)
    if previous_election in ("+", "-") and previous_election != registration.election:
        print("Finder extension election changed. Check the system's Finder Extensions setting.", file=sys.stderr)
    if registration.election == "+":
        print("Finder extension process reloaded." if reloaded else
              "Finder extension is enabled. Reload of its process is still unverified.", flush=True)


def install(record):
    previous_key = bundle_key(APP)
    previous = None
    if previous_key is not None:
        run("/usr/bin/codesign", "--verify", "--deep", "--strict", APP)
        previous = signatures(APP)
    identity = signing_identity(previous)
    previous_election = next((entry.election for entry in finder_registrations() if entry.path == APP / FINDER), None)

    with tempfile.TemporaryDirectory(prefix=".filemint-debug.", dir=APP.parent) as temporary:
        staged = Path(temporary) / BUILD_APP_NAME
        try:
            expected = build_candidate(staged, record, identity)
            if previous:
                if any(old.requirement != new.requirement for old, new in zip(previous, expected)):
                    raise InstallError("The Debug app or Finder extension signing requirement changed")
                backup_previous(record, previous)
            with (staged / "Contents/Info.plist").open("rb") as source:
                info = plistlib.load(source)
            with (staged / FINDER / "Contents/Info.plist").open("rb") as source:
                finder_info = plistlib.load(source)
            if finder_info["CFBundleVersion"] != info["CFBundleVersion"]:
                raise InstallError("Debug app and Finder extension build numbers differ")

            print("Requesting normal FileMint quit before bundle replacement.", flush=True)
            run("/usr/bin/xcrun", "swift", "scripts/quit_for_debug_install.swift", APP_ID, APP)
            if process_ids(APP / "Contents/MacOS/FileMint"):
                raise InstallError("FileMint is still running. Finish its work and quit before retrying.")
            previous_finder_pids = process_ids(APP / FINDER_EXECUTABLE)
            if previous:
                verify_copy(APP, previous)
            replace_bundle(staged, APP, previous_key, expected)
            print(f"Installed FileMint {info['CFBundleShortVersionString']} ({info['CFBundleVersion']}) Debug at {APP}",
                  flush=True)
        finally:
            unregister_temporary(staged)
    launch_installed(previous_finder_pids, previous_election)


def main():
    argparse.ArgumentParser(description=__doc__).parse_args()
    try:
        if platform.system() != "Darwin" or platform.machine() != "arm64":
            raise InstallError("Debug installation requires an arm64 Mac")
        if os.getuid() == 0 or not os.access(APP.parent, os.W_OK):
            raise InstallError("Run as the signed-in Mac user with write access to /Applications")
        run("/bin/launchctl", "print", f"gui/{os.getuid()}", stdout=subprocess.DEVNULL)
        os.chdir(ROOT)
        os.environ.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")
        base = ROOT / "build/local-debug-install.noindex"
        base.mkdir(parents=True, exist_ok=True)
        with (base / "install.lock").open("a") as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError as error:
                raise InstallError("Another Debug installation is in progress") from error
            record = Path(tempfile.mkdtemp(prefix="run.", dir=base))
            install(record)
    except (InstallError, OSError, subprocess.CalledProcessError) as error:
        if isinstance(error, subprocess.CalledProcessError) and error.stdout:
            print(error.stdout.strip(), file=sys.stderr)
        print(f"Debug installation stopped. {error}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main())
