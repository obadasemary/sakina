import CryptoKit
import Foundation
@testable import SakinaKit
import Testing

struct BundledContentTests {
    @Test(arguments: [
        ("adhkar", "b3ddf5866eb46155b60ade5fd9356d829a3848f42dbb92315084eae8ae9f5b17"),
        ("quran-pages", "68feca149095f2d4b68962a3f59e2a198acb47d0612968f178229f52cba0c297"),
        ("recitations", "5205ef14f3c3df6e2224dd53c8faa000a95a39a8a4b7c16d40410b2ff3958ee5"),
        ("stations", "c4081e246bdc7d3369e07840cf62a082f8b4828329d84ff0646f57d521a2c319"),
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
