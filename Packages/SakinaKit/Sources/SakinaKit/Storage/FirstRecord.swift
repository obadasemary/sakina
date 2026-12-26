import Foundation
import SwiftData

extension ModelContext {
    func first<Record: PersistentModel>(
        by order: SortDescriptor<Record>, where matches: (Record) -> Bool
    ) throws -> Record? {
        let pageSize = 20
        var page = FetchDescriptor<Record>(sortBy: [order])
        page.fetchLimit = pageSize
        for offset in stride(from: 0, to: Int.max, by: pageSize) {
            page.fetchOffset = offset
            let records = try fetch(page)
            if let record = records.first(where: matches) { return record }
            if records.count < pageSize { break }
        }
        return nil
    }
}
