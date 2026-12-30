"""Package a clean JAiPad commit. Only the explicit notarize action uploads a DMG."""
import argparse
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
import uuid
import zipfile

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
    with zipfile.ZipFile(archive) as z:
        require(z.comment == commit.encode(), "來源 ZIP 的提交不符。")
        for entry in z.infolist():
            path = PurePosixPath(entry.filename)
            require(path.parts and path.parts[0] == prefix and ".." not in path.parts
                    and not stat.S_ISLNK(entry.external_attr >> 16), "來源 ZIP 包含不安全路徑。")
            for part in path.parts[1:]:
                name = part.lower()
                require(name not in {".git", "build", "upstream", ".signing-identity", ".ds_store",
                                     "authkey", "target", "id_rsa", "id_ed25519"}
                        and not name.startswith(".env")
                        and not name.endswith((".p8", ".p12", ".pfx", ".pem", ".key", ".mobileprovision")),
                        "來源 ZIP 含本機、建置或憑證檔案，已停止。")
        require(z.testzip() is None, "原始碼 ZIP 驗證失敗。")


def developer_identity():
    identity = os.environ.get("DEVELOPER_ID_SHA1", "").strip().upper()
    require(re.fullmatch("[0-9A-F]{40}", identity), "請指定 Developer ID Application 的 DEVELOPER_ID_SHA1。")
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
        else:
            require("Signature=adhoc" in details, "演練版含非臨時簽章。")


def verify_app(app, identity):
    run("codesign", "--verify", "--deep", "--strict", "--all-architectures", app)
    run(ROOT / "Scripts/verify-runtime.sh", app)
    verify_signature(app, identity, BUNDLE)
    verify_signature(app / "Contents/MacOS/PreviewInput", identity, BUNDLE + ".preview-input")


def check_image(dmg, archive, prefix, identity):
    if identity:
        verify_signature(dmg, identity, BUNDLE + ".dmg", disk=True)
    run("hdiutil", "verify", "-quiet", dmg)
    mount = Path(tempfile.mkdtemp(prefix="JAiPad-check-"))
    try:
        run("hdiutil", "attach", "-quiet", "-readonly", "-nobrowse", "-noautoopen", "-mountpoint", mount, dmg)
        try:
            require(os.readlink(mount / "Applications") == "/Applications", "Applications 捷徑錯誤。")
            require(digest(mount / archive.name) == digest(archive), "DMG 中的原始碼與附件不一致。")
            with zipfile.ZipFile(archive) as z:
                for name, relative in EXTRAS.items():
                    require((mount / name).read_bytes() == z.read(prefix + "/" + relative),
                            "DMG 中的安裝圖解或授權文件不符。")
            verify_app(mount / "JAiPad.app", identity)
        finally:
            run("hdiutil", "detach", "-quiet", mount)
    finally:
        # Never recursively delete a directory that may still be mounted.
        if mount.exists() and not os.path.ismount(mount):
            mount.rmdir()


def build(run_dir, commit, prefix, identity):
    pending = run_dir / "pending"
    pending.mkdir()
    archive = pending / (prefix + "-source.zip")
    dmg = pending / (prefix + "-universal.dmg")
    with tempfile.TemporaryDirectory(dir=run_dir) as scratch:
        snapshot = Path(scratch) / archive.name
        run("git", "archive", "--format=zip", "--prefix=" + prefix + "/", "-o", snapshot, commit)
        check_source(snapshot, prefix, commit)
        snapshot.rename(archive)
        run("ditto", "-x", "-k", archive, scratch)
        source = Path(scratch) / prefix
        print("從對應原始碼執行測試與 Universal 建置…", flush=True)
        run("make", "test-release", "test", "test-input", "test-video", "test-ui", cwd=source)
        # Reuse stripping, privacy checks, resources and the two-architecture public build.
        result = output("./Scripts/public-app.sh", cwd=source)
        app = source / result.splitlines()[-1]
        require(app.name == "JAiPad.app" and app.resolve().is_relative_to(source / "build"),
                "公開版建置路徑異常。")
        if identity:
            sign_app(app, identity, source)
        verify_app(app, identity)
        contents = Path(scratch) / "payload"
        contents.mkdir()
        app.rename(contents / "JAiPad.app")
        (contents / "Applications").symlink_to("/Applications")
        for name, relative in EXTRAS.items():
            shutil.copyfile(source / relative, contents / name)
        shutil.copyfile(archive, contents / archive.name)
        run("hdiutil", "create", "-quiet", "-fs", "HFS+", "-format", "UDZO",
            "-volname", prefix.replace("-", " "), "-srcfolder", contents, dmg)
    if identity:
        sign_image(dmg, identity)
    check_image(dmg, archive, prefix, identity)
    return dmg, archive


def sign_image(dmg, identity):
    run("codesign", "--sign", identity, "--timestamp", "--identifier", BUNDLE + ".dmg", dmg)


def notary(profile, command, arg, *options):
    value = output("xcrun", "notarytool", command, arg, "--keychain-profile", profile,
                   "--output-format", "json", *options)
    return json.loads(value)


def submit(folder, profile, dmg, archive):
    state = {"dmg": digest(dmg), "source": digest(archive)}
    response = notary(profile, "submit", dmg, "--no-wait")
    state["id"] = str(uuid.UUID(response["id"]))
    (folder / "submission.json").write_text(json.dumps(state, indent=2) + "\n")
    print(f"送件編號 {state['id']}。中斷後可執行 make release-resume RUN={folder.name}", flush=True)


def accepted(folder, profile, dmg, archive):
    state = json.loads((folder / "submission.json").read_text())
    job = str(uuid.UUID(state["id"]))
    require(state["dmg"] == digest(dmg) and state["source"] == digest(archive),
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
    (folder / "notary-log.json").write_text(json.dumps(log, indent=2) + "\n")
    require(status == "Accepted" and log["status"] == "Accepted",
            "公證未通過，請查看本機 notary-log.json。")
    require(str(uuid.UUID(log["jobId"])) == job and log["sha256"].lower() == state["dmg"],
            "公證紀錄與原始送件不符。")
    if log.get("issues"):
        print("Apple 公證紀錄含警告，發行前請檢查 notary-log.json。")


def finish(folder, prefix, identity, profile):
    dmg = folder / "pending" / (prefix + "-universal.dmg")
    archive = folder / "pending" / (prefix + "-source.zip")
    assets = folder / "assets"
    require(not assets.exists(), "此批附件已完成，不會覆蓋。")
    if identity:
        accepted(folder, profile, dmg, archive)
    # Keep the original upload intact if stapling, assessment or checksum validation fails.
    with tempfile.TemporaryDirectory(dir=folder) as tmp:
        stage = Path(tmp) / "assets"
        stage.mkdir()
        image = stage / dmg.name
        source = stage / archive.name
        shutil.copyfile(dmg, image)
        shutil.copyfile(archive, source)
        require(digest(image) == digest(dmg) and digest(source) == digest(archive),
                "附件複製後內容不符。")
        if identity:
            run("xcrun", "stapler", "staple", image)
            run("xcrun", "stapler", "validate", image)
            run("spctl", "--assess", "--type", "open", "--context", "context:primary-signature", image)
            check_image(image, source, prefix, identity)
        sums = "".join(f"{digest(path)}  {path.name}\n" for path in (image, source))
        (stage / "SHA256SUMS.txt").write_text(sums)
        run("shasum", "-a", "256", "-c", "SHA256SUMS.txt", cwd=stage)
        stage.rename(assets)
    if not identity:
        # A local rehearsal has no unfinished Apple submission to resume.
        dmg.unlink()
        archive.unlink()
        (folder / "pending").rmdir()
    print("已驗證 Apple 公證票證。" if identity else "本機演練完成，臨時簽署，未送交公證。")
    print("附件目錄", assets)


def release(action):
    profile = identity = None
    if action != "local":
        profile = os.environ.get("NOTARY_PROFILE", "").strip()
        require(profile, "請設定 NOTARY_PROFILE，指定已存在的鑰匙圈設定檔。")
        identity = developer_identity()
    if action == "resume":
        name = os.environ.get("RUN", "")
        require(re.fullmatch(r"notarized-[a-zA-Z0-9._-]+", name), "請以 RUN 指定送件目錄名稱。")
        folder = OUTPUT / name
        require(not folder.is_symlink() and folder.is_dir(), "找不到送件目錄。")
        version = json.loads((folder / "build.json").read_text())["version"]
        require(re.fullmatch(r"\d+\.\d+\.\d+", version), "無法辨識版本。")
        finish(folder, "JAiPad-v" + version, identity, profile)
        return

    commit = clean_commit()
    version, number = version_at(commit)
    prefix = "JAiPad-v" + version
    mode = "notarized" if identity else "local"
    OUTPUT.mkdir(parents=True, exist_ok=True)
    folder = Path(tempfile.mkdtemp(prefix=f"{mode}-v{version}-{number}-", dir=OUTPUT))
    metadata = {"version": version, "build": number, "commit": commit, "mode": mode}
    (folder / "build.json").write_text(json.dumps(metadata, indent=2) + "\n")
    print(f"{prefix} ({number}) · {commit[:12]} · {folder}", flush=True)
    dmg, archive = build(folder, commit, prefix, identity)
    if identity:
        submit(folder, profile, dmg, archive)
    finish(folder, prefix, identity, profile)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["local", "notarize", "resume"])
    try:
        release(parser.parse_args().action)
    except subprocess.CalledProcessError as exc:
        sys.exit(f"發行停止，{Path(exc.cmd[0]).name} 結束碼 {exc.returncode}。")
    except (ValueError, OSError, KeyError, zipfile.BadZipFile) as exc:
        sys.exit(f"發行停止，{exc}")
