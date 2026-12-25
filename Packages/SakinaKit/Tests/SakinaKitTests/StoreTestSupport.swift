import Foundation
import SQLite3
import Testing

func runSQL(_ sql: String, on url: URL) throws {
    var database: OpaquePointer?
    defer { sqlite3_close(database) }
    try #require(sqlite3_open(url.path, &database) == SQLITE_OK)
    sqlite3_busy_timeout(database, 10_000)
    try #require(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK)
}
