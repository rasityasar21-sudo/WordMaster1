#!/usr/bin/env python3
"""Idempotently add the minimum microphone declarations to generated platforms."""

from pathlib import Path
import plistlib
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]

manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
if manifest.exists():
    tree = ET.parse(manifest)
    root = tree.getroot()
    android_ns = "http://schemas.android.com/apk/res/android"
    ET.register_namespace("android", android_ns)
    permission = "android.permission.RECORD_AUDIO"
    found = any(
        node.tag == "uses-permission"
        and node.attrib.get(f"{{{android_ns}}}name") == permission
        for node in root
    )
    if not found:
        application = root.find("application")
        node = ET.Element("uses-permission")
        node.set(f"{{{android_ns}}}name", permission)
        if application is not None:
            root.insert(list(root).index(application), node)
        else:
            root.append(node)
        tree.write(manifest, encoding="utf-8", xml_declaration=True)

info = ROOT / "ios/Runner/Info.plist"
if info.exists():
    with info.open("rb") as stream:
        values = plistlib.load(stream)
    values["NSMicrophoneUsageDescription"] = (
        "WordMaster uses the microphone only when you choose to record "
        "your speaking practice. Recordings stay on this device."
    )
    with info.open("wb") as stream:
        plistlib.dump(values, stream, sort_keys=False)
