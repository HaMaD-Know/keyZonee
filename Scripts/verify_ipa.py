#!/usr/bin/env python3
"""Checks that an IPA is a complete KeyZonee build. Runs on any platform.

Usage: python3 Scripts/verify_ipa.py KeyZonee.ipa [--signed]
"""
import plistlib
import struct
import sys
import zipfile

APP = "Payload/KeyZonee.app/"
APP_ID = "com.keyzonee.app"
GROUP = b"group.com.keyzonee.app"
RESOURCES = ["lexicon_en.bin", "nextword_en.bin", "emoji_search.tsv", "PrivacyInfo.xcprivacy"] + [
    f"emoji_{name}.tsv" for name in
    ("smileys", "people", "animals", "food", "travel", "activities", "objects", "symbols", "flags")]

failures = []


def check(condition, message):
    print(("ok      " if condition else "FAILED  ") + message)
    if not condition:
        failures.append(message)


def inspect_binary(data, label):
    magic, cpu, _, file_type, command_count, _, _, _ = struct.unpack_from("<8I", data)
    check(magic == 0xFEEDFACF and cpu == 0x0100000C, f"{label} is a 64-bit ARM Mach-O binary")
    check(file_type == 2, f"{label} is an executable image")
    offset, platform, minimum = 32, None, None
    for _ in range(command_count):
        command, size = struct.unpack_from("<2I", data, offset)
        if command == 0x32:  # LC_BUILD_VERSION
            platform, version = struct.unpack_from("<2I", data, offset + 8)
            minimum = (version >> 16, version >> 8 & 0xFF)
        offset += size
    check(platform == 2, f"{label} was built for physical iOS devices")
    check(minimum == (17, 0), f"{label} supports iOS 17.0 and later (found {minimum})")
    check(GROUP in data or signed, f"{label} carries the App Group entitlement")


arguments = [a for a in sys.argv[1:] if not a.startswith("--")]
signed = "--signed" in sys.argv
if len(arguments) != 1:
    sys.exit(__doc__)

with zipfile.ZipFile(arguments[0]) as ipa:
    check(ipa.testzip() is None, "the archive is not damaged")
    names = set(ipa.namelist())
    check(all(n.startswith("Payload/") for n in names), "everything is inside Payload")
    for name in ("KeyZonee", "Info.plist", "Assets.car", "LICENSE", "PRIVACY.md", "THIRD_PARTY_NOTICES.md"):
        check(APP + name in names, f"the app contains {name}")

    app = plistlib.loads(ipa.read(APP + "Info.plist"))
    app_id = app.get("CFBundleIdentifier", "")
    check(signed or app_id == APP_ID, f"app bundle identifier is {app_id}")
    check(app.get("CFBundleExecutable") == "KeyZonee", "app executable is KeyZonee")
    check(app.get("CFBundleDisplayName") == "KeyZonee", "app display name is KeyZonee")
    check(app.get("MinimumOSVersion") == "17.0", "minimum system is iOS 17.0")
    check(sorted(app.get("UIDeviceFamily", [])) == [1, 2], "the app supports iPhone and iPad")
    check("CFBundleIcons" in app, "the app has an icon")
    print(f"        version {app.get('CFBundleShortVersionString')} ({app.get('CFBundleVersion')}), "
          f"built with Xcode {app.get('DTXcode')} and SDK {app.get('DTSDKName')}")
    inspect_binary(ipa.read(APP + "KeyZonee"), "the app")

    extensions = sorted({n[len(APP + "PlugIns/"):].split("/")[0] for n in names
                         if n.startswith(APP + "PlugIns/") and n != APP + "PlugIns/"})
    check(len(extensions) == 1 and extensions[0].endswith(".appex"), f"one extension is embedded: {extensions}")
    if extensions:
        base = f"{APP}PlugIns/{extensions[0]}/"
        info = plistlib.loads(ipa.read(base + "Info.plist"))
        configuration = info.get("NSExtension", {})
        attributes = configuration.get("NSExtensionAttributes", {})
        executable = info.get("CFBundleExecutable", "")
        identifier = info.get("CFBundleIdentifier", "")
        check(identifier.startswith(app_id + "."), f"extension bundle identifier is {identifier}")
        check(signed or identifier == APP_ID + ".keyboard", "extension bundle identifier is the documented one")
        check(info.get("CFBundlePackageType") == "XPC!", "the extension has the right package type")
        check(configuration.get("NSExtensionPointIdentifier") == "com.apple.keyboard-service",
              "the extension is an iOS custom keyboard")
        check(configuration.get("NSExtensionPrincipalClass") == f"{executable}.KeyboardViewController",
              f"principal class is {configuration.get('NSExtensionPrincipalClass')}")
        check(attributes.get("PrimaryLanguage") == "en-US", "the keyboard's language is en-US")
        check("RequestsOpenAccess" in attributes, "RequestsOpenAccess is declared")
        for key in ("CFBundleShortVersionString", "CFBundleVersion"):
            check(info.get(key) == app.get(key), f"{key} matches the app")
        for resource in RESOURCES:
            check(base + resource in names, f"the extension contains {resource}")
        check(base + executable in names, f"the extension contains its executable, {executable}")
        inspect_binary(ipa.read(base + executable), "the extension")

    profiles = [n for n in names if n.endswith("embedded.mobileprovision")]
    check(len(profiles) == 2 if signed else not profiles,
          "both bundles have provisioning profiles" if signed else "no provisioning profile is included")
    suspicious = [n for n in names if n.endswith((".p12", ".pem", ".key", ".cer", ".env"))]
    check(not suspicious, "no credentials are included")

if failures:
    sys.exit(f"\n{len(failures)} check(s) failed")
print("\nAll checks passed")
