"""Package a clean JAiPad commit. Only the explicit notarize action uploads a DMG."""
import argparse
from dataclasses import dataclass, field
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import plistlib
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from typing import NamedTuple, Optional
import uuid
import zipfile

import release_privacy as privacy

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "build/releases"
BUNDLE = "io.github.jamisonwen07.ipad-usb-modes"
EXTRAS = {
    "LICENSE": "LICENSE",
    "LICENSE-MIT": "LICENSE-MIT",
    "ThirdPartyNotices.txt": "ThirdPartyNotices.txt",
    "01 首次安裝.png": ".github/assets/first-launch-zh-Hant.png",
    "02 Install JAiPad.png": ".github/assets/first-launch-en.png",
}


class ReleaseFiles(NamedTuple):
    dmg: Path
    archive: Path
    sums: Path

    def checksums(self):
        return "".join(f"{digest(path)}  {path.name}\n" for path in (self.dmg, self.archive))


@dataclass(frozen=True)
class ReleaseContext:
    folder: Path
    version: str
    commit: str
    identity: Optional[str] = field(default=None, repr=False)

    @property
    def prefix(self):
        return "JAiPad-v" + self.version

    def files_in(self, directory: Path) -> ReleaseFiles:
        return ReleaseFiles(dmg=directory / (self.prefix + "-universal.dmg"),
                            archive=directory / (self.prefix + "-source.zip"),
                            sums=directory / "SHA256SUMS.txt")

    @property
    def pending(self) -> ReleaseFiles:
        return self.files_in(self.folder / "pending")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def run(*args, cwd=ROOT, capture=False):
    result = subprocess.run(args, cwd=cwd, check=True, stdout=subprocess.PIPE if capture else None)
    return result.stdout


def output(*args, **kwargs):
    return run(*args, capture=True, **kwargs).decode().strip()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def clean_commit():
    require(Path(output("git", "rev-parse", "--show-toplevel")).resolve() == ROOT,
            "請從 JAiPad 的 Git 倉庫建置，避免封存其他專案。")
    commit = output("git", "rev-parse", "--verify", "HEAD")
    require(not output("git", "status", "--porcelain", "--untracked-files=all"),
            "請先檢查並提交變更。發行只使用乾淨的 Git 提交。")
    require(not re.search(r"^160000 ", output("git", "ls-tree", "-r", commit), re.M),
            "來源包含未封裝的子模組。")
    return commit


def version_at(commit):
    info = plistlib.loads(run("git", "show", commit + ":Info.plist", capture=True))
    version = info["CFBundleShortVersionString"]
    build = info["CFBundleVersion"]
    require(info["CFBundleIdentifier"] == BUNDLE and re.fullmatch(r"\d+\.\d+\.\d+", version)
            and re.fullmatch(r"\d+", build), "App 識別碼或版本格式異常。")
    return version, build


def check_source(archive, prefix, commit):
    terms = privacy.private_terms()
    with zipfile.ZipFile(archive) as z:
        require(z.comment == commit.encode(), "來源 ZIP 的提交不符。")
        seen = set()
        for entry in z.infolist():
            path = PurePosixPath(entry.filename)
            require(path.parts and path.parts[0] == prefix and ".." not in path.parts
                    and path not in seen and "\\" not in entry.filename
                    and not stat.S_ISLNK(entry.external_attr >> 16), "來源 ZIP 包含不安全路徑。")
            seen.add(path)
            privacy.check_name(path, "原始碼 ZIP", terms)
            privacy.scan(entry.comment + entry.extra, "ZIP 中繼資料", terms=terms)
            # Reading each member to EOF also verifies its CRC.
            data = z.read(entry)
            # Previous offline tests used this fixed, synthetic notary reply.
            if path.parts[1:] == ("Tests", "ReleaseTests.py"):
                data = data.replace(b'self.job = "11111111-2222-' + b'3333-4444-555555555555"', b"")
            privacy.scan(data, "原始碼 ZIP", terms=terms)


def selected_identity():
    identity = os.environ.get("DEVELOPER_ID_SHA1", "").strip().upper()
    require(re.fullmatch("[0-9A-F]{40}", identity), "請指定 Developer ID Application 的 DEVELOPER_ID_SHA1。")
    return identity


def developer_identity():
    identity = selected_identity()
    identities = output("/usr/bin/security", "find-identity", "-v", "-p", "codesigning")
    require(re.search(r'^\s*\d+\) ' + identity + r'\s+"Developer ID Application: ', identities, re.M),
            "找不到相符的有效 Developer ID Application 簽署身分。")
    return identity


def sign_app(app, identity, source):
    common = ("codesign", "--force", "--options", "runtime", "--timestamp", "--sign", identity)
    run(*common, "--identifier", BUNDLE + ".preview-input", app / "Contents/MacOS/PreviewInput")
    run(*common, "--entitlements", source / "JAiPad.entitlements", app)


def verify_signature(target, identity, identifier, disk=False):
    if identity:
        rule = (f'identifier "{identifier}" and anchor apple generic and '
                f'certificate leaf = H"{identity}" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists')
        run("codesign", "--verify", "--strict", "--all-architectures", "-R=" + rule, target)
    for arch in ([None] if disk else ["arm64", "x86_64"]):
        args = ["--arch", arch] if arch else []
        result = subprocess.run(["codesign", "-dvv", *args, target], check=True, capture_output=True)
        details = result.stderr.decode().splitlines()
        if identity:
            require(any(line.startswith("Timestamp=") for line in details), "缺少安全時間戳記。")
            privacy.embedded_certificate(target, arch, identity)
        else:
            require("Signature=adhoc" in details, "演練版含非臨時簽章。")


def verify_app(app, identity):
    privacy.app_bundle(app)
    run("codesign", "--verify", "--deep", "--strict", "--all-architectures", app)
    run(ROOT / "Scripts/verify-runtime.sh", app)
    verify_signature(app, identity, BUNDLE)
    verify_signature(app / "Contents/MacOS/PreviewInput", identity, BUNDLE + ".preview-input")


def check_image(batch: ReleaseContext, files: ReleaseFiles):
    dmg, archive = files.dmg, files.archive
    require(all(p.is_file() and not p.is_symlink() for p in (dmg, archive)), "發行附件類型錯誤。")
    check_source(archive, batch.prefix, batch.commit)
    privacy.scan(dmg.read_bytes(), "DMG", terms=privacy.private_terms(), disk=True)
    if batch.identity:
        verify_signature(dmg, batch.identity, BUNDLE + ".dmg", disk=True)
    else:
        info = subprocess.run(["codesign", "-dvv", dmg], capture_output=True,
                              env=dict(os.environ, LC_ALL="C"))
        require(info.returncode == 1 and b"code object is not signed at all" in info.stderr,
                "演練版 DMG 應為未簽署。")
    run("hdiutil", "verify", "-quiet", dmg)
    mount = Path(tempfile.mkdtemp(prefix="JAiPad-check-"))
    try:
        run("hdiutil", "attach", "-quiet", "-readonly", "-nobrowse", "-noautoopen", "-mountpoint", mount, dmg)
        try:
            privacy.volume(mount, archive.name, EXTRAS)
            require(digest(mount / archive.name) == digest(archive), "DMG 中的原始碼與附件不一致。")
            with zipfile.ZipFile(archive) as z:
                for name, relative in EXTRAS.items():
                    require((mount / name).read_bytes() == z.read(batch.prefix + "/" + relative),
                            "DMG 中的安裝圖解或授權文件不符。")
            verify_app(mount / "JAiPad.app", batch.identity)
        finally:
            run("hdiutil", "detach", "-quiet", mount)
    finally:
        # Never recursively delete a directory that may still be mounted.
        if mount.exists() and not os.path.ismount(mount):
            mount.rmdir()


def build(batch: ReleaseContext):
    files = batch.pending
    files.archive.parent.mkdir()
    with tempfile.TemporaryDirectory(dir=batch.folder) as scratch:
        snapshot = Path(scratch) / files.archive.name
        run("git", "archive", "--format=zip", "--prefix=" + batch.prefix + "/", "-o", snapshot, batch.commit)
        check_source(snapshot, batch.prefix, batch.commit)
        snapshot.rename(files.archive)
        run("ditto", "-x", "-k", files.archive, scratch)
        source = Path(scratch) / batch.prefix
        print("從對應原始碼執行測試與 Universal 建置…", flush=True)
        run("make", "test-release", "test", "test-input", "test-video", "test-ui", cwd=source)
        # Reuse stripping, privacy checks, resources and the two-architecture public build.
        result = output("./Scripts/public-app.sh", cwd=source)
        app = source / result.splitlines()[-1]
        require(app.name == "JAiPad.app" and app.resolve().is_relative_to(source / "build"),
                "公開版建置路徑異常。")
        if batch.identity:
            sign_app(app, batch.identity, source)
        verify_app(app, batch.identity)
        contents = Path(scratch) / "payload"
        contents.mkdir()
        app.rename(contents / "JAiPad.app")
        (contents / "Applications").symlink_to("/Applications")
        for name, relative in EXTRAS.items():
            shutil.copyfile(source / relative, contents / name)
        shutil.copyfile(files.archive, contents / files.archive.name)
        run("hdiutil", "create", "-quiet", "-fs", "HFS+", "-format", "UDZO",
            "-volname", batch.prefix.replace("-", " "), "-srcfolder", contents, files.dmg)
    if batch.identity:
        sign_image(files.dmg, batch.identity)


def sign_image(dmg, identity):
    run("codesign", "--sign", identity, "--timestamp", "--identifier", BUNDLE + ".dmg", dmg)


def notary(profile, command, arg, *options):
    value = output("xcrun", "notarytool", command, arg, "--keychain-profile", profile,
                   "--output-format", "json", *options)
    return json.loads(value)


def submit(batch: ReleaseContext, profile):
    files = batch.pending
    state = {"dmg": digest(files.dmg), "source": digest(files.archive)}
    check_image(batch, files)
    require(state["dmg"] == digest(files.dmg) and state["source"] == digest(files.archive),
            "檢查後附件已變動，停止送件。")
    print("送件前個資檢查通過。正式簽章會公開憑證名稱與 Team ID。", flush=True)
    response = notary(profile, "submit", files.dmg, "--no-wait")
    state["id"] = str(uuid.UUID(response["id"]))
    (batch.folder / "submission.json").write_text(json.dumps(state, indent=2) + "\n")
    print(f"送件編號 {state['id']}。中斷後可執行 make release-resume RUN={batch.folder.name}", flush=True)


def accepted(batch: ReleaseContext, profile):
    files = batch.pending
    state = json.loads((batch.folder / "submission.json").read_text())
    job = str(uuid.UUID(state["id"]))
    require(state["dmg"] == digest(files.dmg) and state["source"] == digest(files.archive),
            "等待公證的 DMG 或原始碼已變動，已停止。")
    try:
        result = notary(profile, "wait", job, "--timeout", "30m")
    except subprocess.CalledProcessError:
        # Some notarytool versions exit nonzero for a rejected submission.
        result = notary(profile, "info", job)
    require(str(uuid.UUID(result["id"])) == job, "公證回覆的送件編號不符。")
    status = result["status"]
    require(status != "In Progress", "Apple 仍在處理。請使用 release-resume 繼續，避免重複送件。")
    log = notary(profile, "log", job)
    (batch.folder / "notary-log.json").write_text(json.dumps(log, indent=2) + "\n")
    require(status == "Accepted" and log["status"] == "Accepted",
            "公證未通過，請查看本機 notary-log.json。")
    require(str(uuid.UUID(log["jobId"])) == job and log["sha256"].lower() == state["dmg"],
            "公證紀錄與原始送件不符。")
    if log.get("issues"):
        print("Apple 公證紀錄含警告，發行前請檢查 notary-log.json。")


def finish(batch: ReleaseContext, profile):
    pending = batch.pending
    assets = batch.folder / "assets"
    require(not assets.exists(), "此批附件已完成，不會覆蓋。")
    if batch.identity:
        accepted(batch, profile)
    # Keep the original upload intact if stapling, assessment or checksum validation fails.
    with tempfile.TemporaryDirectory(dir=batch.folder) as tmp:
        stage = Path(tmp) / "assets"
        stage.mkdir()
        files = batch.files_in(stage)
        shutil.copyfile(pending.dmg, files.dmg)
        shutil.copyfile(pending.archive, files.archive)
        require(digest(files.dmg) == digest(pending.dmg) and digest(files.archive) == digest(pending.archive),
                "附件複製後內容不符。")
        if batch.identity:
            run("xcrun", "stapler", "staple", files.dmg)
            run("xcrun", "stapler", "validate", files.dmg)
            run("spctl", "--assess", "--type", "open", "--context", "context:primary-signature", files.dmg)
        # Check exactly the copies that will be distributed, including resumed runs.
        check_image(batch, files)
        files.sums.write_text(files.checksums())
        run("shasum", "-a", "256", "-c", files.sums.name, cwd=stage)
        report = {"status": "passed", "checked": ["JAiPad.app", "PreviewInput", "DMG", "source ZIP"],
                  "certificate": "Developer ID (name, Team ID, possible region)" if batch.identity else "ad hoc",
                  "dmg_sha256": digest(files.dmg), "source_sha256": digest(files.archive)}
        (batch.folder / "privacy-report.json").write_text(json.dumps(report, indent=2) + "\n")
        stage.rename(assets)
    if not batch.identity:
        # A local rehearsal has no unfinished Apple submission to resume.
        pending.dmg.unlink()
        pending.archive.unlink()
        pending.archive.parent.rmdir()
    print("已驗證 Apple 公證票證。" if batch.identity else "本機演練完成，臨時簽署，未送交公證。")
    print("個資檢查通過。檢查摘要 privacy-report.json 僅保留於本機。")
    print("附件目錄", assets.relative_to(ROOT) if assets.is_relative_to(ROOT) else assets.name)


def audit(batch: ReleaseContext):
    assets = batch.folder / "assets"
    require(assets.is_dir() and not assets.is_symlink(), "找不到已完成的附件目錄。")
    files = batch.files_in(assets)
    require(set(assets.iterdir()) == set(files)
            and all(p.is_file() and not p.is_symlink() for p in files),
            "附件目錄有額外檔案或缺少必要附件。")
    require(files.sums.read_bytes() == files.checksums().encode(), "附件校驗碼不符。")
    check_image(batch, files)
    print("現有 DMG、App、簽章與原始碼 ZIP 個資檢查通過。")


def release(action):
    profile = identity = None
    if action == "certificate":
        privacy.keychain_certificate(selected_identity())
        return
    if action in ("notarize", "resume"):
        profile = os.environ.get("NOTARY_PROFILE", "").strip()
        require(profile, "請設定 NOTARY_PROFILE，指定已存在的鑰匙圈設定檔。")
        identity = developer_identity()
        privacy.keychain_certificate(identity)
    if action in ("resume", "audit"):
        name = os.environ.get("RUN", "")
        require(re.fullmatch(r"(?:notarized|local)-[a-zA-Z0-9._-]+", name)
                and (action == "audit" or name.startswith("notarized-")), "請以 RUN 指定發行目錄名稱。")
        folder = OUTPUT / name
        require(not folder.is_symlink() and folder.is_dir(), "找不到送件目錄。")
        metadata = json.loads((folder / "build.json").read_text())
        version, commit = metadata["version"], metadata["commit"]
        require(re.fullmatch(r"\d+\.\d+\.\d+", version), "無法辨識版本。")
        if action == "audit" and name.startswith("notarized-"):
            identity = selected_identity()
        batch = ReleaseContext(folder=folder, version=version, commit=commit, identity=identity)
        if action == "audit":
            return audit(batch)
        return finish(batch, profile)

    require(action in ("local", "notarize"), "未知的發行動作。")
    commit = clean_commit()
    version, number = version_at(commit)
    mode = "notarized" if identity else "local"
    OUTPUT.mkdir(parents=True, exist_ok=True)
    folder = Path(tempfile.mkdtemp(prefix=f"{mode}-v{version}-{number}-", dir=OUTPUT))
    metadata = {"version": version, "build": number, "commit": commit, "mode": mode}
    (folder / "build.json").write_text(json.dumps(metadata, indent=2) + "\n")
    batch = ReleaseContext(folder=folder, version=version, commit=commit, identity=identity)
    print(f"{batch.prefix} ({number}) · {commit[:12]} · {folder.name}", flush=True)
    build(batch)
    if batch.identity:
        submit(batch, profile)
    finish(batch, profile)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["local", "notarize", "resume", "certificate", "audit"])
    try:
        release(parser.parse_args().action)
    except subprocess.CalledProcessError as exc:
        sys.exit(f"發行停止，{Path(exc.cmd[0]).name} 結束碼 {exc.returncode}。")
    except (OSError, KeyError, zipfile.BadZipFile, UnicodeError, json.JSONDecodeError):
        sys.exit("發行停止，無法讀取或驗證發行資料。")
    except ValueError as exc:
        sys.exit(f"發行停止，{exc}")
