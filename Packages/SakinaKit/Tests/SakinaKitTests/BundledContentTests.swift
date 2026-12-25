import CryptoKit
import Foundation
@testable import SakinaKit
import Testing

struct BundledContentTests {
    @Test(arguments: [
        ("adhkar", "b3ddf5866eb46155b60ade5fd9356d829a3848f42dbb92315084eae8ae9f5b17"),
        ("quran-pages", "68feca149095f2d4b68962a3f59e2a198acb47d0612968f178229f52cba0c297"),
        ("recitations", "dc8948164a006d09c3e64ea9585f6d481c0fc42e1e0454d73e89c792e54243ce"),
        ("stations", "bb7313d42fe62841678870afe0b4a097473398d100ff6ba69735d9bd3a64b2aa"),
    ])
    func theContentChangesOnlyThroughTheGeneratorAndANewReview(name: String, sha256: String) throws {
        let digest = SHA256.hash(data: try bundledJSON(name))
        #expect(digest.map { String(format: "%02x", $0) }.joined() == sha256)
    }

    @Test func theTimingsChangeOnlyThroughTheGeneratorToo() throws {
        var hash = SHA256()
        for reciter in Recitations.reciters {
            hash.update(data: try bundledJSON(Recitations.timingFile(of: reciter.id)))
        }
        #expect(
            hash.finalize().map { String(format: "%02x", $0) }.joined()
                == "0a11978059b18eaea411beb5498ee7eca67e0117661a5ac0a02689fe40a9d7ed"
        )
    }
}
