import SakinaKit
import Testing

struct SecretDetectorTests {
    @Test(arguments: [
        "4111 1111 1111 1111", "4111-1111-1111-1111", "4111111111111111", " 4111 1111 1111 1111\n",
        "4222222222222", "6304000000000000000",
    ])
    func findsCardNumbers(text: String) {
        #expect(SecretDetector.looksSecret(text))
    }

    @Test(arguments: [
        "-----BEGIN PRIV" + "ATE KEY-----", "-----BEGIN RSA PRIV" + "ATE KEY-----",
        "-----BEGIN OPENSSH PRIV" + "ATE KEY-----\nabc\n-----END OPENSSH PRIV" + "ATE KEY-----",
        "my key:\n-----BEGIN EC PRIV" + "ATE KEY-----\nabc",
    ])
    func findsPrivateKeys(text: String) {
        #expect(SecretDetector.looksSecret(text))
    }

    @Test(arguments: [
        "s" + "k-", "sk_" + "live_", "rk_" + "live_", "gh" + "p_", "gh" + "o_", "github" + "_pat_", "gl" + "pat-",
        "xo" + "xb-", "xo" + "xp-", "AK" + "IA", "AI" + "za", "np" + "m_",
    ])
    func findsKeyPrefixes(prefix: String) {
        let key = prefix + String(repeating: "a", count: 20 - prefix.count)
        #expect(SecretDetector.looksSecret(key))
        #expect(SecretDetector.looksSecret(" \(key)\n"))
        #expect(!SecretDetector.looksSecret(String(key.dropLast())))
        #expect(!SecretDetector.looksSecret("\(key) b"))
        #expect(!SecretDetector.looksSecret("b\(key)"))
    }

    @Test(arguments: [
        "4111 1111 1111 1112", "+20 100 123 4567", "sketch", "ghp notes", "الاجتماع الساعة ٤", "", "-",
        "424242424242", "42424242424242424242", "card 4111 1111 1111 1111",
        "-----BEGIN PUBLIC KEY-----", "-----BEGIN CERTIFICATE-----\nPRIVATE KEY-----",
    ])
    func ordinaryTextIsNotSecret(text: String) {
        #expect(!SecretDetector.looksSecret(text))
    }
}
