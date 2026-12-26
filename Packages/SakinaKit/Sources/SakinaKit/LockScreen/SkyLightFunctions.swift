import Foundation

public struct SkyLightFunctions: Sendable {
    typealias Connection = @convention(c) () -> Int32
    typealias CreateSpace = @convention(c) (Int32, Int32, Int32) -> Int32
    typealias SetLevel = @convention(c) (Int32, Int32, Int32) -> Int32
    typealias ShowSpaces = @convention(c) (Int32, CFArray) -> Int32
    typealias AddWindows = @convention(c) (Int32, Int32, CFArray, Int32) -> Int32

    private static let framework = "/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight"
    private static let aboveLockScreen: Int32 = 400
    private static let removingFromOtherSpaces: Int32 = 7

    private let connection: Connection
    private let createSpace: CreateSpace
    private let setLevel: SetLevel
    private let showSpaces: ShowSpaces
    private let addWindows: AddWindows

    public init?(lookup: (String) -> UnsafeMutableRawPointer?) {
        guard let connection = lookup("SLSMainConnectionID"),
              let createSpace = lookup("SLSSpaceCreate"),
              let setLevel = lookup("SLSSpaceSetAbsoluteLevel"),
              let showSpaces = lookup("SLSShowSpaces"),
              let addWindows = lookup("SLSSpaceAddWindowsAndRemoveFromSpaces")
        else { return nil }
        self.connection = unsafeBitCast(connection, to: Connection.self)
        self.createSpace = unsafeBitCast(createSpace, to: CreateSpace.self)
        self.setLevel = unsafeBitCast(setLevel, to: SetLevel.self)
        self.showSpaces = unsafeBitCast(showSpaces, to: ShowSpaces.self)
        self.addWindows = unsafeBitCast(addWindows, to: AddWindows.self)
    }

    public static func system() -> SkyLightFunctions? {
        guard let library = dlopen(framework, RTLD_NOW) else { return nil }
        return SkyLightFunctions { dlsym(library, $0) }
    }

    public func makeSpaceAboveLockScreen() -> Int32 {
        let space = createSpace(connection(), 1, 0)
        let level = setLevel(connection(), space, Self.aboveLockScreen)
        let shown = showSpaces(connection(), [space] as CFArray)
        NSLog("Lock screen space: \(space), level: \(level), shown: \(shown)")
        return space
    }

    public func add(windowNumber: Int, to space: Int32) {
        let added = addWindows(connection(), space, [windowNumber] as CFArray, Self.removingFromOtherSpaces)
        NSLog("Lock screen window added: \(added)")
    }
}
