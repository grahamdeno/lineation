import Foundation

/// The only web addresses in the app: Lineation's own privacy policy and support page, opened in Safari when the
/// writer taps them. Nothing is sent. scripts/privacy_guard.py allows exactly these two, in this file only.
enum Links {
    static let privacyPolicy = URL(string: "https://lineation.tangomike.app/privacy.html")!
    static let support = URL(string: "https://lineation.tangomike.app/support.html")!
}
