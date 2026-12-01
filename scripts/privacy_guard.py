#!/usr/bin/env python3
"""Fails CI if app code could send poems anywhere.

Lineation keeps every poem on the iPhone. Nothing leaves except through the share sheet or an export the writer
starts. This guard keeps it that way: no network clients, no web views, no URLs to servers, no analytics or crash
reporting SDKs, and no third-party packages.
Usage: privacy_guard.py check | selftest
"""
import re
import sys
from pathlib import Path

FORBIDDEN = [
    (r"\bURLSession\b", "network (URLSession)"),
    (r"\bURLRequest\b", "network request"),
    (r"\bNWConnection\b|\bNWListener\b|\bNWBrowser\b", "network (Network.framework)"),
    (r"import\s+Network\b", "Network.framework"),
    (r"\bCFStream\w*|\bInputStream\s*\(\s*url|\bOutputStream\s*\(\s*url", "network streams"),
    (r"\bWKWebView\b|import\s+WebKit\b", "web view"),
    (r"\bSFSafariViewController\b", "in-app browser"),
    (r"\bData\s*\(\s*contentsOf:\s*URL\s*\(\s*string", "downloading data"),
    (r"https?://", "a web address"),
    (r"import\s+(Firebase\w*|Mixpanel|Amplitude|Segment\w*|Sentry|Bugsnag|Crashlytics|AppCenter\w*|TelemetryDeck|PostHog)",
     "analytics or crash reporting SDK"),
    (r"\bCKContainer\b|import\s+CloudKit\b", "iCloud sync (not in 1.0)"),
    (r"\bMFMailComposeViewController\b", "sending mail from the app"),
]

PACKAGE_FILES = ["Package.swift", "Package.resolved", "Podfile", "Cartfile"]


def scan(text: str):
    hits = []
    for pattern, why in FORBIDDEN:
        for m in re.finditer(pattern, text):
            line = text.count("\n", 0, m.start()) + 1
            hits.append((line, why))
    return hits


def check(root: Path) -> int:
    failures = 0
    for path in sorted((root / "App" / "Lineation").rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        for line, why in scan(text):
            print(f"::error file={path},line={line}::{why} is not allowed in Lineation: poems stay on the iPhone")
            failures += 1
    for name in PACKAGE_FILES:
        for p in root.rglob(name):
            if ".git" in p.parts or "build" in p.parts:
                continue
            print(f"::error file={p}::third-party packages are not allowed in Lineation")
            failures += 1
    project = root / "project.yml"
    if project.exists() and re.search(r"^\s*packages\s*:", project.read_text(encoding="utf-8"), re.M):
        print(f"::error file={project}::third-party packages are not allowed in Lineation")
        failures += 1
    if failures == 0:
        print("Privacy guard: no network use, web views, analytics, sync or third-party packages found.")
    return 1 if failures else 0


def selftest() -> int:
    assert scan("let s = URLSession.shared")
    assert scan("var r = URLRequest(url: u)")
    assert scan("let c = NWConnection(host: h, port: p, using: .tcp)")
    assert scan("import Network")
    assert scan("let w = WKWebView()")
    assert scan("import WebKit")
    assert scan('let u = "https://example.com"')
    assert scan('let u = "http://example.com"')
    assert scan("import FirebaseAnalytics")
    assert scan("import Sentry")
    assert scan("import CloudKit")
    assert scan("let d = try Data(contentsOf: URL(string: s)!)")
    assert not scan("let url = try NotebookExport.temporaryFile(named: n, data: d)")
    assert not scan("UIActivityViewController(activityItems: items, applicationActivities: nil)")
    assert not scan("let d = UserDefaults.standard")
    assert not scan("import StoreKit")
    assert not scan("let networkless = true")
    print("Privacy guard self-test passed.")
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    sys.exit(selftest() if cmd == "selftest" else check(Path(__file__).resolve().parent.parent))
