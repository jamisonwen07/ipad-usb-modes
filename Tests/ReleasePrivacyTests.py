"""Local fixtures only. No Keychain, signing identity, network or Apple service."""
import contextlib
import hashlib
import io
import os
from pathlib import Path
import plistlib
import ssl
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Scripts"))
import release
import release_privacy as privacy


class PrivacyTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        env = patch.dict(os.environ, {"PRIVACY_TERMS_FILE": ""})
        env.start()
        self.addCleanup(env.stop)
        self.address = "test-person" + "@example.invalid"

    def fixture(self, extra="", alt=""):
        # A disposable self-signed X.509 fixture. Discard the key, never create a CSR.
        team = "T" * 10
        name = "Sample Signer"
        subject = f"/UID={team}/CN=Developer ID Application: {name} ({team})/OU={team}/O={name}/C=TW"
        config = self.root / "fixture.cnf"
        config.write_text("[req]\ndistinguished_name=dn\n[dn]\n" +
                          ("[alt]\nsubjectAltName=" + alt + "\n" if alt else ""))
        der = subprocess.run(["/usr/bin/openssl", "req", "-x509", "-newkey", "rsa:2048",
                              "-nodes", "-keyout", os.devnull, "-days", "1", "-outform", "DER",
                              "-config", config, "-subj", subject + extra,
                              *(["-extensions", "alt"] if alt else [])],
                             capture_output=True, check=True).stdout
        return der, hashlib.sha1(der).hexdigest().upper()

    def test_leaf_preflight_reports_only_categories(self):
        der, fingerprint = self.fixture()
        real = privacy.inspect

        def local(tool, *args, **kwargs):
            if tool == "/usr/bin/security":
                return ssl.DER_cert_to_PEM_cert(der).encode()
            return real(tool, *args, **kwargs)

        output = io.StringIO()
        with patch.object(privacy, "inspect", side_effect=local), contextlib.redirect_stdout(output):
            privacy.keychain_certificate(fingerprint)
            with self.assertRaises(ValueError):
                privacy.keychain_certificate("0" * 40)
        self.assertIn("國家", output.getvalue())
        for marker in ("Sample Signer", "T" * 10, fingerprint, "TW"):
            self.assertNotIn(marker, output.getvalue())
        with self.assertRaises(ValueError):
            privacy.certificate(der, "0" * 40)

    def test_subject_and_alternate_contacts_are_blocked_and_redacted(self):
        for extra, alt in [("/emailAddress=" + self.address, ""), ("", "email:" + self.address),
                           ("/L=SampleTown", ""), ("/telephoneNumber=" + "1" * 10, "")]:
            cert = self.fixture(extra, alt)
            with self.assertRaises(ValueError) as failure:
                privacy.certificate(*cert)
            for value in (self.address, "SampleTown", "1" * 10):
                self.assertNotIn(value, str(failure.exception))

    def test_every_architecture_and_disk_must_check_the_embedded_leaf(self):
        result = subprocess.CompletedProcess([], 0, stderr=b"Timestamp=fixture\n")
        with patch.object(release, "run"), patch.object(subprocess, "run", return_value=result), \
             patch.object(privacy, "embedded_certificate") as leaf, patch.object(privacy, "app_bundle"):
            release.verify_app(self.root, "id")
            release.verify_signature(self.root / "fixture.dmg", "id", "bundle", disk=True)
            self.assertEqual([c.args[1] for c in leaf.call_args_list],
                             ["arm64", "x86_64", "arm64", "x86_64", None])

    def test_extraction_must_match_and_cleanup(self):
        def extract(*args, cwd):
            self.out = Path(cwd)
            (self.out / "codesign0").write_bytes(b"wrong")
        with patch.object(privacy, "inspect", side_effect=extract), self.assertRaises(ValueError):
            privacy.embedded_certificate(self.root, "arm64", "0" * 40)
        self.assertFalse(self.out.exists())

    def test_resources_and_binary_payloads(self):
        for text in (self.address, "/Users/" + "fixture/work", "-----BEGIN " + "PRIVATE KEY-----",
                     "ghp_" + "x" * 32, "A" * 8 + "-" + "b" * 16, "09" + "1" * 8,
                     "<key>password</key><string>" + "x" * 12 + "</string>"):
            for encoding in ("utf-8", "utf-16le", "utf-16be"):
                with self.assertRaises(ValueError) as failure:
                    privacy.scan(b"\x00" + text.encode(encoding), "App")
                self.assertNotIn(text, str(failure.exception))

    def test_narrow_exceptions(self):
        credit = b"CRYPTOGAMS by <appro@" + b"openssl.org>"
        privacy.scan(credit, "helper", helper=True)
        noise = b"icns\xdbM@" + b"v.jl\x00"
        privacy.scan(noise, "icon")
        with self.assertRaises(ValueError):
            privacy.scan(credit, "App")
        for data in (credit + b" <other@" + b"openssl.org>", noise + self.address.encode()):
            with self.assertRaises(ValueError):
                privacy.scan(data, "helper", helper=True)

    def test_disk_block_noise_does_not_exempt_real_contacts(self):
        short = b"xx@" + b"x.co"
        fragment = b"\x82" + short + b"\xab"
        privacy.scan(fragment, "DMG", disk=True)
        with self.assertRaises(ValueError):
            privacy.scan(fragment, "App")
        for address in (short, self.address.encode()):
            with self.assertRaises(ValueError):
                privacy.scan(fragment + b"\0" + address, "DMG", disk=True)

    def test_short_disk_fragment_between_printable_punctuation(self):
        short = b"x@" + b"x.co"
        noise = b"\x9b&" + short + b"/\xf1"
        privacy.scan(noise, "DMG", disk=True)
        with self.assertRaises(ValueError):
            privacy.scan(noise, "mounted file")
        for field in (b"<" + short + b">", b'address="' + short + b'"',
                      b"mailto:" + short, b"data&" + short + b"/more",
                      b"\0" + short, b"\0" + self.address.encode()):
            with self.subTest(length=len(field)), self.assertRaises(ValueError):
                privacy.scan(noise + field, "DMG", disk=True)

    def test_short_unicode_contact_next_to_binary_data(self):
        for encoding in ("utf-16le", "utf-16be"):
            field = b"\xff\0" + ("x@" + "x.co").encode(encoding) + b"\0\xff"
            for prefix, disk in ((b"icns", False), (b"", True)):
                with self.subTest(encoding=encoding, disk=disk), self.assertRaises(ValueError):
                    privacy.scan(prefix + field, "fixture", disk=disk)

    def test_device_preferences_in_source_zip_are_rejected_without_logging_values(self):
        for key in ("USBDeviceIdentifier", "WiFiAutoConnectDevice", "AutoOpenDisplayReceiverDevice"):
            for size in (24, 40):
                identifier = "aB37" * (size // 4)
                for fmt in (plistlib.FMT_XML, plistlib.FMT_BINARY):
                    with self.subTest(key=key, size=size, fmt=fmt):
                        archive = io.BytesIO()
                        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
                            z.comment = b"fixture"
                            data = plistlib.dumps({"profiles": [{key: identifier}]}, fmt=fmt)
                            z.writestr("fixture/Preferences.plist", data)
                        with self.assertRaisesRegex(ValueError, "裝置") as failure:
                            release.check_source(archive, "fixture", "fixture")
                        self.assertNotIn(identifier, str(failure.exception))

    def test_device_preferences_in_app_and_unrelated_commit_hashes(self):
        item = self.root / "Settings.plist"
        commit = "ab37" * 10
        with patch.object(privacy, "attributes"):
            for fmt in (plistlib.FMT_XML, plistlib.FMT_BINARY):
                item.write_bytes(plistlib.dumps({"commit": commit, "USBDeviceIdentifier": ""}, fmt=fmt))
                privacy.app_bundle(self.root)
                item.write_bytes(plistlib.dumps({"USBDeviceIdentifier": commit}, fmt=fmt))
                with self.assertRaisesRegex(ValueError, "裝置"):
                    privacy.app_bundle(self.root)
        privacy.scan(("git revision " + commit).encode(), "source")

    def test_text_exports_and_plists_with_long_headers(self):
        identifier = b"Ab12" * 6
        for data in (b'{"WiFiAutoConnectDevice":"' + identifier + b'"}',
                     b"AutoOpenDisplayReceiverDevice = " + identifier + b";",
                     b"<!--" + b" " * 1200 + b"--><plist><dict><key>USBDeviceIdentifier</key>"
                     b"<string>" + identifier + b"</string></dict></plist>"):
            with self.subTest(length=len(data)), self.assertRaisesRegex(ValueError, "裝置"):
                privacy.scan(data, "fixture")
        privacy.scan(b'{"commit":"' + b"ab12" * 10 + b'"}', "source")

    def test_unreadable_plists_stop_without_reporting_payload(self):
        for data in (b"bplist00PrivateExample", b"<plist><string>PrivateExample"):
            with self.assertRaises(ValueError) as failure:
                privacy.scan(data, "fixture")
            self.assertNotIn("PrivateExample", str(failure.exception))

    def test_bom_does_not_hide_the_first_private_term(self):
        terms = self.root / "terms.txt"
        terms.write_text("第一筆測試\r\n\nSecondTerm\n", encoding="utf-8-sig")
        with patch.dict(os.environ, {"PRIVACY_TERMS_FILE": str(terms)}):
            values = privacy.private_terms()
            for term in ("第一筆測試", "SecondTerm"):
                for encoding in ("utf-8", "utf-16le", "utf-16be"):
                    with self.subTest(term=term, encoding=encoding), self.assertRaises(ValueError):
                        privacy.scan(term.encode(encoding), "fixture", terms=values)
            privacy.scan(b"secondterm", "fixture", terms=values)
            terms.write_text("\n   \n", encoding="utf-8-sig")
            with self.assertRaisesRegex(ValueError, "空"):
                privacy.private_terms()

    def test_private_terms_block_paths_and_contents(self):
        terms = self.root / "local.txt"
        word = "範例" + "使用者"
        terms.write_text(word + "\n")
        with patch.dict(os.environ, {"PRIVACY_TERMS_FILE": str(terms)}):
            with self.assertRaises(ValueError):
                privacy.check_name(Path(word), "ZIP", privacy.private_terms())
            with self.assertRaises(ValueError):
                privacy.scan(word.encode("utf-16be"), "App", terms=privacy.private_terms())
            terms.write_text("")
            with self.assertRaises(ValueError):
                privacy.private_terms()

    def test_compressed_zip_payload_and_name(self):
        archive = self.root / "fixture.zip"
        for name, contents in [("file.txt", self.address), ("cert.cer", "test"),
                               ("submission.json", "test"), (self.address, "test")]:
            with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
                z.comment = b"fixture"
                z.writestr("fixture/" + name, contents)
            with self.assertRaises(ValueError) as failure:
                release.check_source(archive, "fixture", "fixture")
            self.assertNotIn(self.address, str(failure.exception))

    def test_app_payload_and_link(self):
        item = self.root / "asset.bin"
        item.write_bytes(self.address.encode("utf-16be"))
        with patch.object(privacy, "attributes"):
            with self.assertRaises(ValueError):
                privacy.app_bundle(self.root)
            item.write_bytes(b"safe")
            privacy.app_bundle(self.root)
            (self.root / "escape").symlink_to(self.root.parent)
            with self.assertRaises(ValueError):
                privacy.app_bundle(self.root)

    def test_dmg_rejects_hidden_files_and_unexpected_links(self):
        (self.root / "JAiPad.app").mkdir()
        (self.root / "Applications").symlink_to("/Applications")
        archive = self.root / "source.zip"
        archive.touch()
        with patch.object(privacy, "attributes"):
            privacy.volume(self.root, archive.name, {})
            hidden = self.root / ".hidden"
            hidden.touch()
            with self.assertRaises(ValueError):
                privacy.volume(self.root, archive.name, {})
            hidden.unlink()
            archive.unlink()
            archive.symlink_to(self.root.parent)
            with self.assertRaises(ValueError):
                privacy.volume(self.root, archive.name, {})

    def test_metadata_blocked_without_path_disclosure(self):
        with patch.object(privacy, "inspect", return_value=b"private: com.apple.metadata:kMDItemWhereFroms"):
            with self.assertRaises(ValueError) as failure:
                privacy.attributes(self.root, "DMG")
            self.assertNotIn("private", str(failure.exception))


if __name__ == "__main__":
    unittest.main(buffer=True)
