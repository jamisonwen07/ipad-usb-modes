"""Local checks for JAiPad release artifacts. Never log matched bytes or certificate values."""
import hashlib
import os
from pathlib import Path
import plistlib
import re
import ssl
import subprocess
import tempfile
from xml.parsers.expat import ExpatError


def require(ok, message):
    if not ok:
        raise ValueError("個資檢查未通過，" + message)


def inspect(*args, **kwargs):
    # Tool output may contain certificate subjects, user paths or an offending filename.
    result = subprocess.run(args, capture_output=True, **kwargs)
    require(result.returncode == 0, f"{Path(args[0]).name} 無法完成檢查。")
    return result.stdout


def certificate(der, identity):
    # Match the existing codesign selector. Trust and signature validity are verified by codesign.
    require(hashlib.sha1(der).hexdigest().upper() == identity, "簽署憑證與指定身分不一致。")
    details = inspect("/usr/bin/openssl", "x509", "-inform", "DER", "-noout", "-subject",
                      "-nameopt", "sep_multiline,sname,utf8,-esc_msb,esc_ctrl",
                      "-email", "-text", input=der)
    subject, marker, body = details.partition(b"\nCertificate:")
    require(marker and subject.startswith(b"subject="), "無法解析憑證。")
    require(b"@" not in subject and b"Subject Alternative Name" not in body,
            "憑證包含信箱或額外的主體別名。")
    require(not any(term in subject for term in private_terms()), "憑證含自訂清單中的資料。")
    fields = {}
    for line in subject.splitlines()[1:]:
        key, sep, value = line.strip().partition(b"=")
        require(sep and key in (b"CN", b"O", b"OU", b"UID", b"C") and key not in fields and value,
                "憑證含非預期的身分欄位。")
        fields[key] = value
    team = fields.get(b"OU", b"")
    name = fields.get(b"O", b"")
    require(re.fullmatch(rb"[A-Z0-9]{10}", team) and fields.get(b"UID", team) == team
            and name and fields.get(b"CN") == b"Developer ID Application: " + name + b" (" + team + b")",
            "Developer ID 的名稱或團隊欄位異常。")
    require(not re.search(rb"(?:[0-9][ .()+-]*){8}|://|\\[A-Fa-f0-9]{2}", name),
            "憑證名稱疑似含電話、網址或控制字元。")
    if b"C" in fields:
        require(re.fullmatch(rb"[A-Z]{2}", fields[b"C"]), "憑證國別欄位異常。")
    return "姓名或組織名、Team ID" + ("、國家或地區代碼" if b"C" in fields else "")


def keychain_certificate(identity):
    pem = inspect("/usr/bin/security", "find-certificate", "-a", "-p", "-c", "Developer ID Application:")
    for block in re.findall(rb"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", pem, re.S):
        der = ssl.PEM_cert_to_DER_cert(block.decode("ascii"))
        if hashlib.sha1(der).hexdigest().upper() == identity:
            labels = certificate(der, identity)
            print(f"憑證檢查通過。下載者可查到{labels}、憑證序號及有效期。")
            return
    raise ValueError("找不到指定的 Developer ID Application 公開憑證。")


def embedded_certificate(target, arch, identity):
    with tempfile.TemporaryDirectory() as tmp:
        options = ("--arch", arch) if arch else ()
        inspect("/usr/bin/codesign", "-d", *options, "--extract-certificates", target.resolve(), cwd=tmp)
        leaf = Path(tmp) / "codesign0"
        require(leaf.is_file(), "簽章缺少開發者憑證。")
        certificate(leaf.read_bytes(), identity)


EXCLUDED = {".git", "build", "upstream", ".signing-identity", ".ds_store", "authkey", "target",
            "id_rsa", "id_ed25519", "notary-log.json", "submission.json", "privacy-report.json",
            ".netrc", ".git-credentials", "credentials.json", ".npmrc"}
SUFFIXES = (".p8", ".p12", ".pfx", ".pem", ".key", ".cer", ".crt", ".der", ".certsigningrequest",
            ".keychain-db", ".keychain", ".mobileprovision", ".provisionprofile", ".log")


def check_name(path, area, terms=()):
    for part in path.parts:
        name = part.lower()
        require(name not in EXCLUDED and not name.startswith((".env", "._"))
                and not name.endswith(SUFFIXES), f"{area} 含本機、憑證或紀錄檔。")
    scan(str(path).encode(), area, terms=terms)


def private_terms():
    """Optional exact strings, one per line, kept outside the repository."""
    filename = os.environ.get("PRIVACY_TERMS_FILE")
    if not filename:
        return ()
    path = Path(filename).expanduser().resolve()
    require(path.is_file() and not path.is_relative_to(Path(__file__).resolve().parents[1]),
            "自訂比對清單須位於專案外。")
    lines = path.read_text(encoding="utf-8-sig").splitlines()
    values = [line.strip() for line in lines if line.strip()]
    require(values, "自訂比對清單是空的。")
    return tuple(value.encode(codec) for value in values for codec in ("utf-8", "utf-16le", "utf-16be"))


ADDRESS = re.compile(rb"@[a-zA-Z0-9.-]{1,253}\.[a-zA-Z]{2,63}\b")
LOCAL_PART = re.compile(rb"[\w.+%-]+\Z")
LOCAL = re.compile(rb"/(?:Users|home|var/folders)/[^/\"'\s\\]+")
DEVICE = re.compile(rb"\b[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{16}|(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})\b")
SECRET = re.compile(rb"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----|(?:gh[pousr]_|github_pat_|"
                    rb"sk-(?:proj-)?|xox[baprs]-)[\w-]{20,}|(?:AKIA|ASIA)[A-Z0-9]{16}\b")
CONTACT = re.compile(rb"""(?i)\b(?:apple[-_ ]?id|e-?mail|phone|telephone|password|api[-_]?key|"""
                     rb"""access[-_]?token|client[-_]?secret|udid|serialnumber)\b["']?\s*(?:[:=]|</key>\s*<string>)\s*"""
                     rb"""["']?[a-z0-9+][a-z0-9+./_-]{7,}""")
TW_MOBILE = re.compile(rb"(?<!\w)(?:\+886[ -]?9|09)[0-9]{2}[ -]?[0-9]{3}[ -]?[0-9]{3}(?!\w)")
DEVICE_PREFERENCES = {"USBDeviceIdentifier", "WiFiAutoConnectDevice", "AutoOpenDisplayReceiverDevice"}
DEVICE_FIELD = re.compile(
    rb"\b(?:" + b"|".join(key.encode() for key in sorted(DEVICE_PREFERENCES)) +
    rb""")\b["']?\s*[:=]\s*["']?(?:[a-fA-F0-9]{24}|[a-fA-F0-9]{40})\b"""
)


def check_device_preferences(data, area):
    # main.m stores identifiers without hyphens. A bare 40-digit hex string
    # can also be a Git commit, so check the preference key and value together.
    if data.startswith(b"bplist00"):
        fmt = plistlib.FMT_BINARY
    elif re.match(rb"^(?:\xef\xbb\xbf)?\s*<(?:plist\b|\?xml\b|!--|!DOCTYPE\b)", data) and b"<plist" in data:
        fmt = plistlib.FMT_XML
    else:
        return
    try:
        pending = [plistlib.loads(data, fmt=fmt)]
    except (plistlib.InvalidFileException, ExpatError, ValueError, TypeError, OverflowError):
        raise ValueError(f"個資檢查未通過，{area} 無法解析屬性列表。") from None
    seen = set()
    while pending:
        item = pending.pop()
        if not isinstance(item, (dict, list)) or id(item) in seen:
            continue
        seen.add(id(item))
        if isinstance(item, dict):
            for key in DEVICE_PREFERENCES.intersection(item):
                require(not item[key], f"{area} 含已登錄的裝置識別碼。")
            pending.extend(item.values())
        else:
            pending.extend(item)


def has_address(raw, compressed, original=None):
    for match in ADDRESS.finditer(raw):
        left = raw[max(0, match.start() - 65):match.start()]
        local = LOCAL_PART.search(left)
        if not local:
            continue
        # Compressed pixels and disk blocks can form a short address by chance.
        # A single printable byte of punctuation is weak evidence. Look for a
        # normal field boundary or surrounding text. This heuristic does not
        # apply to ordinary files read from the mounted volume or source ZIP.
        if compressed and len(local[0]) + len(match[0]) < 9 and local.start():
            # Removing NULs can erase the boundary before a UTF-16 field.
            # Confirm the actual encoded bytes before discounting binary noise.
            if original is not None:
                address = (local[0] + match[0]).decode("ascii")
                if any(address.encode(codec) in original for codec in ("utf-16le", "utf-16be")):
                    return True
            prefix = left[:local.start()]
            if prefix[-1] not in b"\0\t\r\n \"'<([{:=,;":
                context = prefix[-4:] + raw[match.end():match.end() + 4]
                if not all(32 <= byte <= 126 or byte in b"\t\r\n" for byte in context):
                    continue
        return True
    return False


def scan(data, area, *, helper=False, terms=(), disk=False):
    require(not any(s in data for s in terms), f"{area} 含自訂清單中的資料。")
    check_device_preferences(data, area)
    # Include strings embedded in Mach-O files, binary plists and localized resources.
    for raw in (data, data.replace(b"\x00", b"")) if b"\x00" in data else (data,):
        require(not LOCAL.search(raw), f"{area} 含本機路徑。")
        require(not SECRET.search(raw), f"{area} 疑似含私鑰或存取權杖。")
        require(not DEVICE.search(raw) and not DEVICE_FIELD.search(raw), f"{area} 疑似含裝置或送件識別碼。")
        require(not CONTACT.search(raw) and not TW_MOBILE.search(raw), f"{area} 疑似含帳號、聯絡資料或密碼。")
        if helper:
            # Two upstream assembly credits in PreviewInput. No domain-wide exception.
            for credit in (b"CRYPTOGAMS by <", b"derived from ARMv4 version by <"):
                raw = raw.replace(credit + b"appro@" + b"openssl.org>", b"")
        compressed = disk or data.startswith(b"icns")
        require(not has_address(raw, compressed, data if raw is not data else None),
                f"{area} 疑似含電子郵件地址。")


def attributes(root, area):
    # Inspect links themselves, never the target of the installer shortcut.
    names = inspect("/usr/bin/xattr", "-rs", root)
    require(all(line.endswith(b": com.apple.provenance") for line in names.splitlines()),
            f"{area} 含非預期的延伸屬性。")


def app_bundle(app):
    terms = private_terms()
    attributes(app, "App")
    for folder, dirs, files in os.walk(app, onerror=raise_io):
        for name in dirs + files:
            path = Path(folder) / name
            relative = path.relative_to(app)
            require(not path.is_symlink(), "App 含未核准的連結。")
            check_name(relative, "App", terms)
            if name in files:
                require(path.is_file(), "App 含非一般檔案。")
                helper = str(relative) == "Contents/MacOS/PreviewInput"
                scan(path.read_bytes(), "PreviewInput" if helper else "App", helper=helper, terms=terms)


def raise_io(error):
    raise error


def volume(root, archive_name, extras):
    names = {"JAiPad.app", "Applications", archive_name, *extras}
    require({p.name for p in root.iterdir()} == names, "DMG 有多餘或缺少的項目。")
    require((root / "Applications").is_symlink() and os.readlink(root / "Applications") == "/Applications",
            "DMG 的 Applications 捷徑異常。")
    for name in names - {"Applications"}:
        path = root / name
        require(not path.is_symlink() and (path.is_dir() if name == "JAiPad.app" else path.is_file()),
                "DMG 含未核准的連結或檔案類型。")
    attributes(root, "DMG")
