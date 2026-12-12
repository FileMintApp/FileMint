#!/usr/bin/env python3
"""Exercise Debug bundle replacement and launch verification."""
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import install_debug as installer


class DebugInstallTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        self.staged = root / "FileMint.bundle"
        self.destination = root / "FileMint.app"
        self.staged.mkdir()
        (self.staged / "new").touch()

    def previous_app(self):
        self.destination.mkdir()
        (self.destination / "old").touch()
        return installer.bundle_key(self.destination)

    def test_replacement_keeps_previous_bundle_until_verification(self):
        previous = self.previous_app()

        def verify(app, signatures):
            self.assertEqual(app, self.destination)
            self.assertTrue((app / "new").is_file())
            self.assertTrue((self.staged / "old").is_file())

        with patch.object(installer, "verify_copy", side_effect=verify):
            installer.replace_bundle(self.staged, self.destination, previous, ())
        self.assertTrue((self.destination / "new").is_file())

    def test_failed_verification_restores_previous_bundle(self):
        previous = self.previous_app()
        with patch.object(installer, "verify_copy", side_effect=installer.InstallError("signature failed")):
            with self.assertRaisesRegex(installer.InstallError, "signature failed"):
                installer.replace_bundle(self.staged, self.destination, previous, ())
        self.assertEqual(installer.bundle_key(self.destination), previous)
        self.assertTrue((self.destination / "old").is_file())
        self.assertTrue((self.staged / "new").is_file())

    def test_failed_first_install_removes_candidate_from_destination(self):
        with patch.object(installer, "verify_copy", side_effect=installer.InstallError("signature failed")):
            with self.assertRaisesRegex(installer.InstallError, "signature failed"):
                installer.replace_bundle(self.staged, self.destination, None, ())
        self.assertFalse(self.destination.exists())
        self.assertTrue((self.staged / "new").is_file())

    def test_concurrent_first_install_is_preserved(self):
        self.previous_app()
        with self.assertRaises(FileExistsError):
            installer.move_bundle(self.staged, self.destination, exchange=False)
        self.assertTrue((self.destination / "old").is_file())
        self.assertTrue((self.staged / "new").is_file())

    def test_backup_verification_cleans_only_its_own_extensions_even_on_failure(self):
        root = self.staged.parent
        entries = [installer.FinderRegistration(installer.APP / installer.FINDER, "+", "installed"),
                   installer.FinderRegistration(self.destination / installer.FINDER, "=", "other")]
        removed = []

        def run(*args, **kwargs):
            if args[0] == "/usr/bin/ditto":
                extracted = Path(args[-1]) / "FileMint.app"
                extracted.mkdir()
                restored = extracted.with_name("FileMint.bundle")
                entries.extend([installer.FinderRegistration(extracted / installer.FINDER, "=", "extracted"),
                                installer.FinderRegistration(restored / installer.FINDER, "=", "restored")])
            elif args[0] == "/usr/bin/pluginkit":
                self.assertEqual(args[1], "-r")
                removed.append(args[2])

        with patch.object(installer, "run", side_effect=run), patch.object(installer, "output") as ls, \
             patch.object(installer, "finder_registrations", return_value=entries), \
             patch.object(installer, "verify_copy", side_effect=installer.InstallError("signature failed")), \
             self.assertRaisesRegex(installer.InstallError, "signature failed"):
            installer.backup_previous(root, ())
        self.assertCountEqual(removed, [entry.path for entry in entries[2:]])
        restored = entries[-1].path.parents[2]
        ls.assert_called_once_with(installer.LSREGISTER, "-u", restored)
        self.assertFalse(restored.parent.exists())

    def test_finder_extension_may_be_discovered_only_after_launch(self):
        app = installer.APP
        finder = app / installer.FINDER
        commands = []

        def run(*args):
            commands.append(args)

        def registrations():
            self.assertIn(("/usr/bin/open", "-a", app), commands)
            return [installer.FinderRegistration(finder, "+", "current")]

        with patch.object(installer, "run", side_effect=run), \
             patch.object(installer, "process_ids", return_value={100}), \
             patch.object(installer, "finder_hosted_pids", return_value={200}), \
             patch.object(installer, "finder_registrations", side_effect=registrations), \
             patch.object(installer.time, "sleep"), redirect_stdout(StringIO()) as status:
            installer.launch_installed(set(), "+")

        self.assertEqual(commands, [("/usr/bin/open", "-a", app)])
        self.assertIn(f"Finder extension registered at {finder}", status.getvalue())
        self.assertIn("Finder extension process reloaded.", status.getvalue())

    def test_single_sample_does_not_hide_late_same_path_or_other_path_duplicates(self):
        finder = installer.APP / installer.FINDER
        first = f"+    {installer.FINDER_ID}(0.9.0)\tUUID-1\tdate\t{finder}\n"
        for other in (finder, self.destination / installer.FINDER):
            both = first + f"=    {installer.FINDER_ID}(0.9.0)\tUUID-2\tdate\t{other}\n (2 plug-ins)\n"
            with self.subTest(other=other), patch.object(installer, "output", side_effect=[first, both]), \
                 patch.object(installer, "finder_hosted_pids", return_value={200}), \
                 patch.object(installer.time, "monotonic", side_effect=[0, 1, 11]), \
                 patch.object(installer.time, "sleep"), \
                 self.assertRaisesRegex(installer.InstallError, "Expected one stable Finder extension"):
                installer.wait_for_finder(set())

    def test_disabled_registration_must_settle_without_changing_election(self):
        finder = installer.APP / installer.FINDER
        old = f"-    {installer.FINDER_ID}(0.9.0)\tUUID-1\tdate\t{finder}\n"
        new = old.replace("UUID-1", "UUID-2")
        with patch.object(installer, "output", side_effect=["", old, old, new, new, new]) as query, \
             patch.object(installer, "run") as run, patch.object(installer, "process_ids", return_value={100}), \
             patch.object(installer, "finder_hosted_pids") as processes, \
             patch.object(installer.time, "sleep"), redirect_stdout(StringIO()):
            installer.launch_installed(set(), "-")
        run.assert_called_once_with("/usr/bin/open", "-a", installer.APP)
        self.assertEqual(query.call_count, 6)
        processes.assert_not_called()

    def test_only_finder_hosted_instances_of_the_installed_extension_count(self):
        services = f"""services = {{
          0   -  {installer.FINDER_ID}
          201 -  {installer.FINDER_ID}.A
          202 -  {installer.FINDER_ID}.B
          999 -  {installer.FINDER_ID}.C
          204 -  another.extension
        }}"""
        # 203 belongs to an Open panel. 999 runs a different copy.
        result = subprocess.CompletedProcess([], 0, stdout=services)
        with patch.object(installer, "process_ids", side_effect=[{201, 202, 203, 204}, {708}]), \
             patch.object(installer.subprocess, "run", return_value=result) as query:
            self.assertEqual(installer.finder_hosted_pids(), {201, 202})
        self.assertEqual(query.call_args.args[0], ["/bin/launchctl", "print", "pid/708"])

    def test_one_registration_with_two_persistent_finder_instances_fails(self):
        registration = installer.FinderRegistration(installer.APP / installer.FINDER, "+", "current")
        with patch.object(installer, "finder_registrations", return_value=[registration]), \
             patch.object(installer, "finder_hosted_pids", return_value={200, 201}), \
             patch.object(installer.time, "monotonic", side_effect=[0, 1, 2, 11]), \
             patch.object(installer.time, "sleep"), self.assertRaisesRegex(installer.InstallError, "hosting 2"):
            installer.wait_for_finder({200})

    def test_transient_overlap_must_resolve_to_a_new_finder_process(self):
        registration = installer.FinderRegistration(installer.APP / installer.FINDER, "+", "current")
        with patch.object(installer, "finder_registrations", return_value=[registration]), \
             patch.object(installer, "finder_hosted_pids", side_effect=[{200, 201}, {201}, {201}, {201}]) as pids, \
             patch.object(installer.time, "sleep"):
            self.assertEqual(installer.wait_for_finder({200}), (registration, True))
        self.assertEqual(pids.call_count, 4)

    def test_finder_restart_cannot_confirm_reload_or_invalidate_a_stable_registration(self):
        registration = installer.FinderRegistration(installer.APP / installer.FINDER, "+", "current")
        service = subprocess.CompletedProcess([], 0, stdout=f"200 - {installer.FINDER_ID}.A\n")
        processes = [{200}, {708}, {200}, {708}, {200, 201}, {708, 709}]
        with patch.object(installer, "finder_registrations", return_value=[registration]), \
             patch.object(installer, "process_ids", side_effect=processes), \
             patch.object(installer.subprocess, "run", return_value=service), \
             patch.object(installer.time, "monotonic", side_effect=[0, 1, 2, 11]), \
             patch.object(installer.time, "sleep"):
            self.assertEqual(installer.wait_for_finder({200}), (registration, False))


if __name__ == "__main__":
    unittest.main()
