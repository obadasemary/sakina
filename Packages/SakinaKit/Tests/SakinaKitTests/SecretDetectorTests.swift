import Foundation
import SakinaKit
import Testing

func finishesInTime(_ work: @escaping @Sendable () -> Void) -> Bool {
    let finished = DispatchSemaphore(value: 0)
    Thread.detachNewThread {
        work()
        finished.signal()
    }
    return finished.wait(timeout: .now() + 30) == .success
}

func hostileText(_ part: String, bytes: Int = 199_000) -> String {
    String(repeating: part, count: bytes / part.utf8.count)
}

struct SecretDetectorTests {
    @Test(arguments: [
        "4111 1111 1111 1111", "4111-1111-1111-1111", "4111111111111111", " 4111 1111 1111 1111\n",
        "4222222222222", "6304000000000000000", "٤١١١ ١١١١ ١١١١ ١١١١", "۴۱۱۱-۱۱۱۱-۱۱۱۱-۱۱۱۱",
        "4111\u{A0}1111\u{A0}1111\u{A0}1111", "4111\u{202F}1111\t1111\n1111", "4111–1111—1111‑1111",
    ])
    func findsCardNumbers(text: String) {
        #expect(SecretDetector.looksSecret(text))
    }

    @Test(arguments: [
        "-----BEGIN PRIV" + "ATE KEY-----", "-----BEGIN RSA PRIV" + "ATE KEY-----",
        "-----BEGIN OPENSSH PRIV" + "ATE KEY-----\nabc\n-----END OPENSSH PRIV" + "ATE KEY-----",
        "my key:\n-----BEGIN EC PRIV" + "ATE KEY-----\nabc",
        "-----BEGIN PGP PRIV" + "ATE KEY BLOCK-----\n\nabc",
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
        #expect(SecretDetector.looksSecret("\(key) my key"))
        #expect(SecretDetector.looksSecret("\(key)\u{A0}my key"))
        #expect(SecretDetector.looksSecret("\(key)\n\(key)"))
        #expect(!SecretDetector.looksSecret("\(key.dropLast()) my key"))
        #expect(!SecretDetector.looksSecret("b\(key)"))
    }

    @Test(arguments: [
        "KEY=%", "export OPENAI_API_KEY=%", "KEY = %", "key: %", "key:\t%", "KEY=\"%\"", "KEY='%'", "KEY=“%”",
        "\"key\": \"%\",", "{\"url\":\"https://a.com/?a=1\",\"key\":\"%\"}", "A=1\nB=2\nKEY=%\nC=3", "a:b=%;c",
        "KEY==%", "k\u{200B}ey:\u{200B}%", "URL=https://a.com;KEY=%", "URL=https://a.com/?a=1;b=2;KEY=\"%\"",
        "Authorization: Bearer %", "authorization: bearer %", "Bearer %", "-H \"Authorization: Bearer %\"",
        "token = BEARER\t%", "Authorization:Bearer  \"%\"", "see https://a.com Bearer %",
    ])
    func findsKeysAfterAName(line: String) {
        for prefix in ["s" + "k-", "gh" + "p_", "AK" + "IA"] {
            let key = prefix + String(repeating: "a", count: 20 - prefix.count)
            #expect(SecretDetector.looksSecret(line.replacing("%", with: key)))
            #expect(!SecretDetector.looksSecret(line.replacing("%", with: String(key.dropLast()))))
            #expect(!SecretDetector.looksSecret(line.replacing("%", with: "b" + key)))
        }
    }

    @Test(arguments: [
        "https://a.com/?id=1&utm_source=newsletter", "https://a.com:8080/a?lang=sk-SK&utm_source=newsletter-of-may",
        "https://a.com/?p=sk-beauty-cream-for-dry-skin", "see https://a.com/?p=sk-beauty-cream-for-dry-skin",
        "10:30", "at 10:30: sk-", "name: a plain value that is quite long", "lang=sk-SK;region=europe-central-1",
        "stamp: 1703592000003", "card: 4111 1111 1111 1111", "key:\n" + "s" + "k-aaaaaaaaaaaaaaaaaaaaaaaa", "=", ":", "a=\"",
        "the bearer of this letter", "Bearer", "Bearer\n" + "s" + "k-aaaaaaaaaaaaaaaaaaaaaaaa",
        "forbearer " + "s" + "k-aaaaaaaaaaaaaaaaaaaaaaaa", "Bearer" + "s" + "k-aaaaaaaaaaaaaaaaaaaaaaaa",
        "https://a.com/a;b?p=1", "https://a.com/;p=sk-beauty", "see https://a.com; it is long",
    ])
    func ordinaryValuesAreNotSecret(text: String) {
        #expect(!SecretDetector.looksSecret(text))
    }

    @Test(arguments: [
        "4111 1111 1111 1112", "+20 100 123 4567", "sketch", "ghp notes", "الاجتماع الساعة ٤", "", "-",
        "424242424242", "42424242424242424242", "card 4111 1111 1111 1111",
        "٤١١١ ١١١١ ١١١١ ١١١٢", "-----BEGIN PGP PUBLIC KEY BLOCK-----",
        "-----BEGIN PUBLIC KEY-----", "-----BEGIN CERTIFICATE-----\nPRIVATE KEY-----",
    ])
    func ordinaryTextIsNotSecret(text: String) {
        #expect(!SecretDetector.looksSecret(text))
    }

    @Test(arguments: [
        "\u{200E}4111 1111 1111 1111", "\u{202A}4111 1111 1111 1111\u{202C}", "4111 11\u{200B}11 1111 1111",
        "\u{FEFF}gh" + "p_aB3dE5fG7hJ9kL1mN3pQ5rS7tU9vW1xY3zA5",
        "\u{FEFF} gh" + "p_aB3dE5fG7hJ9kL1mN3pQ5rS7tU9vW1xY3zA5",
        "gh\u{200D}" + "p_aB3dE5fG7hJ9kL1mN3pQ5rS7tU9vW1xY3zA5",
        "-----BEGIN\u{200B} PRIV\u{2060}" + "ATE KEY-----",
    ])
    func invisibleCharactersHideNoSecret(text: String) {
        #expect(SecretDetector.looksSecret(text))
    }

    @Test
    func aPrivateKeyNeedsItsWholeMarkOnOneLine() {
        let end = "PRIV" + "ATE KEY-----"
        #expect(SecretDetector.looksSecret("-----BEGIN a -----BEGIN \(end)"))
        #expect(SecretDetector.looksSecret("-----BEGIN a\r\n-----BEGIN \(end)"))
        #expect(!SecretDetector.looksSecret("-----BEGIN a\r\(end)"))
        #expect(!SecretDetector.looksSecret("\(end) -----BEGIN "))
        #expect(!SecretDetector.looksSecret("-----BEGIN PRIV" + "ATE KEY----"))
    }

    @Test(arguments: [
        "-----BEGIN ", "-----BEGIN  PRIV" + "ATE KEY ", "-----BEGIN \n", "-----BEGIN PRIV" + "ATE KEY\n", "-", " ",
        "\n", "4", "4 ", "\u{200B}", "\u{0301}\u{0316}", "=", ":", "= ", "=\"", "=s" + "k-", "=s" + "k-a", "://",
        "=\u{0301}", "=" + String(repeating: " ", count: 1000), "Bearer ", ": Bearer ", "bearer", ";", "://;",
        "Bearer" + String(repeating: " ", count: 1000),
    ])
    func hostileTextIsCheckedInTime(part: String) {
        let text = hostileText(part)
        #expect(
            finishesInTime {
                for hostile in [text, "a" + text + "a"] { _ = SecretDetector.looksSecret(hostile) }
            })
    }
}
