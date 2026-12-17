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
    (r"\bNSURLConnection\b", "network (NSURLConnection)"),
    (r"\bMultipeerConnectivity\b|\bMCSession\b", "nearby sharing (MultipeerConnectivity)"),
    (r"\bNSUbiquitousKeyValueStore\b", "iCloud key-value sync"),
    (r"\bCSSearchableI|\bimport\s+CoreSpotlight\b", "Spotlight indexing (poem text would leave the app)"),
    (r"UserDefaults\(suiteName", "shared app group defaults (would let other targets see poems)"),
    (r"UIApplication\.shared\.open", "opening URLs from code"),
    (r"\bMFMessageComposeViewController\b", "sending messages from code"),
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

# The one named exception: Lineation's own privacy policy and support page, opened in Safari from Settings.
# Allowed only as these exact addresses, and only in this file.
ALLOWED_URL_FILE = "Links.swift"
ALLOWED_URLS = {
    "https://lineation.tangomike.app/privacy.html",
    "https://lineation.tangomike.app/support.html",
}


def scan(text: str, filename: str = ""):
    hits = []
    for pattern, why in FORBIDDEN:
        for m in re.finditer(pattern, text):
            if why == "a web address" and filename == ALLOWED_URL_FILE:
                url = re.match(r"https?://[^\s\"')]+", text[m.start():])
                if url and url.group(0) in ALLOWED_URLS:
                    continue
            line = text.count("\n", 0, m.start()) + 1
            hits.append((line, why))
    return hits


def check(root: Path) -> int:
    failures = 0
    # The app, code shared with its extensions, and the widget extension itself.
    sources = [root / "App" / d for d in ("Lineation", "Shared", "LineationWidgets")]
    for path in sorted(p for d in sources if d.exists() for p in d.rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        for line, why in scan(text, path.name):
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
    assert scan("let c = NSURLConnection(request: r, delegate: nil)")
    assert scan("let s = MCSession(peer: p)")
    assert scan("NSUbiquitousKeyValueStore.default.set(1, forKey: k)")
    assert scan("import CoreSpotlight")
    assert scan("let d = UserDefaults(suiteName: \"group.x\")")
    assert scan("UIApplication.shared.open(url)")
    assert scan("let m = MFMessageComposeViewController()")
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
    # The named exception covers only the two exact addresses, and only in Links.swift.
    ok = 'URL(string: "https://lineation.tangomike.app/privacy.html")!'
    assert not scan(ok, "Links.swift")
    assert not scan('URL(string: "https://lineation.tangomike.app/support.html")!', "Links.swift")
    assert scan(ok, "SettingsView.swift")
    assert scan('URL(string: "https://lineation.tangomike.app/collect")!', "Links.swift")
    assert scan('URL(string: "https://example.com/privacy.html")!', "Links.swift")
    assert scan('URL(string: "https://lineation.tangomike.app/privacy.html?u=1")!', "Links.swift")
    print("Privacy guard self-test passed.")
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    sys.exit(selftest() if cmd == "selftest" else check(Path(__file__).resolve().parent.parent))
