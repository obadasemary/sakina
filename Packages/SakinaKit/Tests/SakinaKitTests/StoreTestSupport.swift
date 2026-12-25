import Foundation
import Observation
import SQLite3
import Testing

func runSQL(_ sql: String, on url: URL) throws {
    var database: OpaquePointer?
    defer { sqlite3_close(database) }
    try #require(sqlite3_open(url.path, &database) == SQLITE_OK)
    sqlite3_busy_timeout(database, 10_000)
    try #require(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK)
}

@MainActor
func isNotified<Value>(reading read: () -> Value, when change: () -> Void) -> Bool {
    let flag = ObservationFlag()
    withObservationTracking { _ = read() } onChange: { flag.isRaised = true }
    change()
    return flag.isRaised
}

private final class ObservationFlag: @unchecked Sendable {
    var isRaised = false
}
