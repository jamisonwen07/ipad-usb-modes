"""Offline release tests. Never resolve a real identity or contact Apple."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import uuid
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Scripts"))
import release


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.prefix = "JAiPad-v1.2.3"
        self.folder = self.root / "notarized-test"
        pending = self.folder / "pending"
        pending.mkdir(parents=True)
        self.dmg = pending / (self.prefix + "-universal.dmg")
        self.archive = pending / (self.prefix + "-source.zip")
        self.dmg.write_bytes(b"image")
        self.archive.write_bytes(b"source")
        self.job = str(uuid.uuid4())
        self.commit = "a" * 40
        self.identity = "A" * 40
        self.batch = release.ReleaseContext(folder=self.folder, version="1.2.3",
                                            commit=self.commit, identity=self.identity)
        self.profile = "fixture"
        self.result = {"id": self.job, "status": "Accepted"}
        self.log = {"jobId": self.job, "status": "Accepted", "sha256": release.digest(self.dmg)}
        self.commands = []

        def fake(*args, **kwargs):
            self.commands.append(args)
            if args[:2] == ("xcrun", "notarytool"):
                self.assertIn("--keychain-profile", args)
                self.assertNotIn("--password", args)
                return json.dumps({"submit": {"id": self.job}, "log": self.log,
                                   "wait": self.result, "info": self.result}[args[2]]).encode()
            if args[:3] == ("xcrun", "stapler", "staple"):
                args[3].write_bytes(b"stapled")
            if args[:2] == ("xcrun", "stapler"):
                return b""
            if args[0] == "/usr/bin/security":
                return f'  1) {self.identity} "Developer ID Application: Test"'.encode()
            if args[0] == "git":
                if "--show-toplevel" in args:
                    return str(release.ROOT).encode()
                return b"dirty" if args[1] == "status" else b"test"
            if args[0] in ("codesign", "spctl", "shasum"):
                return b""
            self.fail(f"Unexpected command {args[0]}")

        for item in (patch.object(release, "OUTPUT", self.root),
                     patch.object(release, "run", side_effect=fake),
                     patch.object(release.privacy, "keychain_certificate"),
                     patch.dict(os.environ, {"PRIVACY_TERMS_FILE": ""}),
                     patch.dict(os.environ, {"RUN": self.folder.name, "NOTARY_PROFILE": self.profile,
                                             "DEVELOPER_ID_SHA1": self.identity})):
            item.start()
            self.addCleanup(item.stop)

    def submit(self):
        (self.folder / "build.json").write_text(json.dumps({"version": "1.2.3", "commit": self.commit}))
        with patch.object(release, "check_image"):
            release.submit(self.batch, self.profile)

    def prepare_batch(self, batch):
        self.assertEqual(batch.commit, self.commit)
        self.assertEqual(batch.prefix, self.prefix)
        (self.folder / "pending").rename(batch.folder / "pending")
        self.folder = batch.folder
        self.dmg = batch.pending.dmg
        self.archive = batch.pending.archive

    def test_local_never_uses_keychain_or_notary(self):
        with patch.object(release, "clean_commit", return_value="a" * 40), \
             patch.object(release, "version_at", return_value=("1.2.3", "5")), \
             patch.object(release, "build", side_effect=self.prepare_batch) as build, \
             patch.object(release, "check_image") as check:
            release.release("local")
        batch = build.call_args.args[0]
        self.assertIsNone(batch.identity)
        check.assert_called_once()
        self.assertIs(check.call_args.args[0], batch)
        release.privacy.keychain_certificate.assert_not_called()
        self.assertEqual([c[0] for c in self.commands], ["shasum"])
        self.assertEqual((self.folder / "assets" / self.dmg.name).read_bytes(), b"image")
        self.assertFalse((self.folder / "pending").exists())

    def test_batch_paths_share_names_but_keep_pending_and_final_files_separate(self):
        batch = release.ReleaseContext(folder=self.folder, version="12.3.45",
                                       commit=self.commit, identity=self.identity)
        self.assertNotIn(self.identity, repr(batch))
        self.assertEqual(batch.prefix, "JAiPad-v12.3.45")
        self.assertEqual(batch.pending, batch.files_in(self.folder / "pending"))
        for directory in (self.folder / "pending", self.root / "stage", self.folder / "assets"):
            files = batch.files_in(directory)
            self.assertEqual(files.dmg, directory / "JAiPad-v12.3.45-universal.dmg")
            self.assertEqual(files.archive, directory / "JAiPad-v12.3.45-source.zip")
            self.assertEqual(files.sums, directory / "SHA256SUMS.txt")

    def test_completed_signed_batch_uses_its_metadata_for_offline_audit(self):
        self.submit()
        with patch.object(release, "check_image"):
            release.release("resume")
        self.commands.clear()
        with patch.object(release, "check_image") as check:
            release.release("audit")
        batch, files = check.call_args.args
        self.assertEqual(batch.commit, self.commit)
        self.assertEqual(batch.identity, self.identity)
        self.assertEqual(files.dmg, self.folder / "assets" / self.dmg.name)
        self.assertEqual(files.archive, self.folder / "assets" / self.archive.name)
        self.assertEqual(files.dmg.read_bytes(), b"stapled")
        self.assertEqual(self.commands, [])

    def test_missing_credentials_and_wrong_certificate_stop_early(self):
        for key in ("DEVELOPER_ID_SHA1", "NOTARY_PROFILE"):
            with patch.dict(os.environ, {key: ""}), self.assertRaises(ValueError):
                release.release("notarize")
        with patch.object(release, "output", return_value=f'1) {self.identity} "Apple Development: Test"'), \
             self.assertRaises(ValueError):
            release.developer_identity()
        self.assertEqual(self.commands, [])

    def test_dirty_checkout_prevents_build(self):
        with self.assertRaises(ValueError):
            release.clean_commit()
        self.assertFalse(any("submit" in c for c in self.commands))

    def test_source_rejects_local_files_and_traversal(self):
        for name in (".signing-identity", "build/a", "Upstream/a", "../secret", "key.p8", ".env.local"):
            with zipfile.ZipFile(self.archive, "w") as z:
                z.comment = b"fixture"
                z.writestr(self.prefix + "/" + name, b"fixture")
            with self.assertRaises(ValueError):
                release.check_source(self.archive, self.prefix, "fixture")
        with zipfile.ZipFile(self.archive, "w") as z:
            z.comment = b"fixture"
            z.writestr(self.prefix + "/Info.plist", b"fixture")
        with self.assertRaises(ValueError):
            release.check_source(self.archive, self.prefix, "wrong")
        release.check_source(self.archive, self.prefix, "fixture")

    def test_sign_order_and_runtime(self):
        app = self.root / "JAiPad.app"
        release.sign_app(app, self.identity, self.root)
        release.sign_image(self.dmg, self.identity)
        helper, main, image = self.commands
        self.assertEqual(helper[-1].name, "PreviewInput")
        self.assertEqual(main[-1], app)
        self.assertNotIn("--entitlements", helper)
        self.assertIn(self.root / "JAiPad.entitlements", main)
        self.assertEqual(image[-1], self.dmg)
        self.assertIn(release.BUNDLE + ".dmg", image)
        for command in (helper, main):
            self.assertIn("runtime", command)
        for command in self.commands:
            for flag in ("--timestamp", self.identity):
                self.assertIn(flag, command)

    def test_rejection_and_mismatches_do_not_staple(self):
        self.submit()
        for target, key, bad in ((self.result, "status", "Invalid"), (self.log, "status", "Rejected"),
                                 (self.log, "sha256", "wrong"), (self.log, "jobId", "bad"),
                                 (self.result, "id", "bad")):
            with patch.dict(target, {key: bad}), self.assertRaises(ValueError):
                release.release("resume")
        self.assertTrue((self.folder / "notary-log.json").exists())
        self.assertFalse(any("stapler" in c for c in self.commands))
        self.assertFalse((self.folder / "assets").exists())

    def test_formal_flow_submits_only_the_outer_disk_image(self):
        # This is a protocol test. No subprocess or real credential is used.
        with patch.object(release, "clean_commit", return_value="a" * 40), \
             patch.object(release, "version_at", return_value=("1.2.3", "5")), \
             patch.object(release, "build", side_effect=self.prepare_batch) as build, \
             patch.object(release, "check_image") as check:
            release.release("notarize")
        batch = build.call_args.args[0]
        self.assertEqual(batch.identity, self.identity)
        self.assertEqual(check.call_count, 2)
        self.assertTrue(all(call.args[0] is batch for call in check.call_args_list))
        self.assertEqual(check.call_args_list[0].args[1], batch.pending)
        self.assertNotEqual(check.call_args_list[1].args[1], batch.pending)
        release.privacy.keychain_certificate.assert_called_once_with(self.identity)
        uploads = [c for c in self.commands if "submit" in c]
        self.assertEqual(len(uploads), 1)
        self.assertEqual(uploads[0][3], self.dmg)
        self.assertTrue((self.folder / "assets/SHA256SUMS.txt").exists())
        report = (self.folder / "privacy-report.json").read_text()
        for value in (self.identity, self.profile, self.job, str(self.root)):
            self.assertNotIn(value, report)

    def test_privacy_failure_stops_before_the_first_upload(self):
        for failure in (ValueError("PII"), OSError("unreadable")):
            with patch.object(release, "check_image", side_effect=failure), self.assertRaises(type(failure)):
                release.submit(self.batch, self.profile)
        self.assertEqual(self.commands, [])
        self.assertFalse((self.folder / "submission.json").exists())

    def test_change_during_scan_prevents_upload(self):
        def change(*args):
            self.dmg.write_bytes(b"changed")
        with patch.object(release, "check_image", side_effect=change), self.assertRaises(ValueError):
            release.submit(self.batch, self.profile)
        self.assertEqual(self.commands, [])

    def test_certificate_rejection_prevents_build_and_upload(self):
        release.privacy.keychain_certificate.side_effect = ValueError("unexpected fields")
        with patch.object(release, "build") as build, self.assertRaises(ValueError):
            release.release("notarize")
        build.assert_not_called()
        self.assertFalse(any("notarytool" in c for c in self.commands))

    def test_standalone_checks_never_submit(self):
        release.release("certificate")
        release.privacy.keychain_certificate.assert_called_once_with(self.identity)
        self.commands.clear()
        self.folder.rename(self.root / "local-test")
        self.folder = self.root / "local-test"
        assets = self.folder / "assets"
        (self.folder / "pending").rename(assets)
        (assets / "SHA256SUMS.txt").write_text(self.batch.files_in(assets).checksums())
        (self.folder / "build.json").write_text(json.dumps({"version": "1.2.3", "commit": self.commit}))
        with patch.dict(os.environ, {"RUN": self.folder.name}), patch.object(release, "check_image") as check:
            release.release("audit")
            self.assertIsNone(check.call_args.args[0].identity)
            (assets / "extra").touch()
            with self.assertRaises(ValueError):
                release.release("audit")
            (assets / "extra").unlink()
            (assets / "SHA256SUMS.txt").write_text("changed")
            with self.assertRaises(ValueError):
                release.release("audit")
        self.assertEqual(self.commands, [])

    def test_post_staple_privacy_failure_never_exposes_assets(self):
        self.submit()
        with patch.object(release, "check_image", side_effect=ValueError("PII")), self.assertRaises(ValueError):
            release.release("resume")
        self.assertFalse((self.folder / "assets").exists())
        self.assertFalse((self.folder / "privacy-report.json").exists())
        self.assertEqual(self.dmg.read_bytes(), b"image")

    def test_tamper_prevents_wait_and_staple(self):
        self.submit()
        for path in (self.dmg, self.archive):
            original = path.read_bytes()
            path.write_bytes(b"changed")
            with self.assertRaises(ValueError):
                release.release("resume")
            path.write_bytes(original)
        self.assertFalse(any("wait" in c or "stapler" in c for c in self.commands))

    def test_timeout_resume_and_post_staple_checksum(self):
        self.submit()
        with patch.dict(self.result, status="In Progress"), self.assertRaises(ValueError):
            release.release("resume")
        with patch.object(release, "check_image") as check:
            release.release("resume")
            check.assert_called_once()
        commands = [c[2] for c in self.commands if c[0] == "xcrun"]
        self.assertEqual(commands, ["submit", "wait", "wait", "log", "staple", "validate"])
        self.assertTrue(any(c[0] == "spctl" for c in self.commands))
        assets = self.folder / "assets"
        self.assertEqual(sorted(p.name for p in assets.iterdir()),
                         sorted([self.dmg.name, self.archive.name, "SHA256SUMS.txt"]))
        self.assertIn(hashlib.sha256(b"stapled").hexdigest(), (assets / "SHA256SUMS.txt").read_text())
        self.assertEqual(self.dmg.read_bytes(), b"image")
        with self.assertRaises(ValueError):
            release.release("resume")

    def test_failed_validation_does_not_publish(self):
        self.submit()
        with patch.object(release, "check_image", side_effect=subprocess.CalledProcessError(1, ["hdiutil"])), \
             self.assertRaises(subprocess.CalledProcessError):
            release.release("resume")
        self.assertEqual(self.dmg.read_bytes(), b"image")
        self.assertFalse((self.folder / "assets").exists())

    def test_failed_gatekeeper_assessment_keeps_original_for_retry(self):
        self.submit()
        original = release.run.side_effect

        def deny(*args, **kwargs):
            if args[0] == "spctl":
                raise subprocess.CalledProcessError(3, args)
            return original(*args, **kwargs)

        release.run.side_effect = deny
        with self.assertRaises(subprocess.CalledProcessError):
            release.release("resume")
        self.assertEqual(self.dmg.read_bytes(), b"image")
        self.assertFalse((self.folder / "assets").exists())

if __name__ == "__main__":
    unittest.main(buffer=True)
