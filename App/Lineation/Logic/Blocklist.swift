import Foundation

/// Words never offered as suggestions in the word strip: slurs and profanity that the pronouncing dictionary
/// includes. Stored encoded so the source doesn't spell them out. Syllable counts and the writer's own text are
/// never affected; this only filters what Lineation suggests.
enum Blocklist {
    private static let encoded = [
        "YXNzaG9sZQphc3Nob2xlcwpiYXN0YXJkCmJhc3RhcmRzCmJlYW5lcgpiZWFuZXJzCmJpdGNoCmJpdGNoZXMKY2hpbmsKY2hpbmtz",
        "CmNvY2sKY29ja3MKY29vbgpjb29ucwpjcmFja2VyCmNyYWNrZXJzCmNyaXBwbGUKY3JpcHBsZXMKY3VtCmN1bnQKY3VudHMKZGFn",
        "bwpkYWdvcwpkYXJraWUKZGFya3kKZGljawpkaWNrcwpkeWtlCmR5a2VzCmZhZwpmYWdnb3QKZmFnZ290cwpmYWdvdApmYWdzCmZ1",
        "Y2sKZnVja2VyCmZ1Y2tlcnMKZnVja2luZwpmdWNrcwpnb29rCmdvb2tzCmdyaW5nbwpneXAKZ3lwcGVkCmd5cHN5CmhhbGZicmVl",
        "ZApoZWViCmhvbW8KaG9tb3MKaG9ua2llcwpob25reQpoeW1pZQppbmp1bgpqYXAKamFwcwpqaWdhYm9vCmppZ2dhYm9vCmppenoK",
        "a2lrZQpraWtlcwprcmF1dAprcmF1dHMKbWlkZ2V0Cm1pZGdldHMKbW9uZ29sb2lkCm1vdGhlcmZ1Y2tlcgptb3RoZXJmdWNrZXJz",
        "Cm11bGF0dG8KbmF6aQpuYXppcwpuZWdybwpuZWdyb2VzCm5pZ2dhCm5pZ2dhcwpuaWdnZXIKbmlnZ2VycwpwYWtpCnBha2lzCnBp",
        "Y2thbmlubnkKcG9vZgpwb29mcwpwb29mdGVyCnB1c3NpZXMKcHVzc3kKcXVlZXIKcXVlZXJzCnJhZ2hlYWQKcmFnaGVhZHMKcmFw",
        "ZQpyYXBlZApyYXBpc3QKcmFwaXN0cwpyZWRza2luCnJlZHNraW5zCnJldGFyZApyZXRhcmRlZApyZXRhcmRzCnNhbWJvCnNhbmRu",
        "aWdnZXIKc2hlbWFsZQpzaGl0CnNoaXRzCnNoaXR0eQpza2FuawpzbHV0CnNsdXRzCnNwYXoKc3BhenoKc3BpYwpzcGljawpzcGlj",
        "cwpzcXVhdwp0YXJiYWJ5CnRhcmQKdG93ZWxoZWFkCnRvd2VsaGVhZHMKdHJhbm5pZXMKdHJhbm55CnR3YXQKdHdhdHMKd2Fuawp3",
        "YW5rZXIKd2Fua2Vycwp3ZXRiYWNrCndldGJhY2tzCndoaXRleQp3aG9yZQp3aG9yZXMKd29wCndvcHM=",
    ].joined()

    static let words: Set<String> = {
        guard let data = Data(base64Encoded: encoded), let text = String(data: data, encoding: .utf8) else { return [] }
        return Set(text.split(separator: "\n").map(String.init))
    }()

    /// True when a suggestion should be hidden: the word itself or a simple plural or -ed/-ing form of one.
    static func blocks(_ word: String) -> Bool {
        let w = word.lowercased()
        if words.contains(w) { return true }
        // Endings are only stripped from longer words, so "spices" or "japes" aren't caught by a short slur.
        for suffix in ["s", "es", "ed", "ing", "er", "ers", "y"] where w.hasSuffix(suffix) {
            let base = String(w.dropLast(suffix.count))
            if base.count >= 5 && words.contains(base) { return true }
        }
        return false
    }
}
