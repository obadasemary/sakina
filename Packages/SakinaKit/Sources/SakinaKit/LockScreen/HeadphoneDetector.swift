public struct AudioOutput: Equatable, Sendable {
    public enum Transport: Sendable {
        case builtIn, bluetooth, other
    }

    public enum Terminal: Sendable {
        case headphones, speaker, unknown

        private static let headphoneCodes: Set<UInt32> = [0x6864_7068, 0x6864_706E, 0x0302, 0x0402]
        private static let speakerCodes: Set<UInt32> = [0x7370_6B72, 0x6973_706B, 0x6573_706B, 0x0301]

        public init(code: UInt32) {
            self = if Self.headphoneCodes.contains(code) {
                .headphones
            } else if Self.speakerCodes.contains(code) {
                .speaker
            } else {
                .unknown
            }
        }
    }

    public let uid: String
    public let transport: Transport
    public let terminal: Terminal

    public init(uid: String, transport: Transport, terminal: Terminal) {
        self.uid = uid
        self.transport = transport
        self.terminal = terminal
    }

    var isHeadphones: Bool {
        terminal == .headphones || (transport == .bluetooth && terminal == .unknown)
    }
}

public struct HeadphoneDetector: Sendable {
    private var known: Set<String>

    public init(connected: [AudioOutput]) {
        known = Self.headphones(in: connected)
    }

    public mutating func changed(to output: AudioOutput?, connected: [AudioOutput]) -> Bool {
        known.formIntersection(Self.headphones(in: connected))
        guard let output, output.isHeadphones else { return false }
        return known.insert(output.uid).inserted
    }

    private static func headphones(in outputs: [AudioOutput]) -> Set<String> {
        Set(outputs.filter(\.isHeadphones).map(\.uid))
    }
}
