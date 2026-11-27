import CoreData
import Foundation

/// The context never escapes its own perform queue; only immutable samples do.
nonisolated final class SessionSolveSnapshotReader: @unchecked Sendable {
    private let context: NSManagedObjectContext
    @MainActor init(viewContext: NSManagedObjectContext) {
        context = NSManagedObjectContext(concurrencyType: .privateQueueConcurrencyType)
        var owner = viewContext
        while let parent = owner.parent { owner = parent }
        context.persistentStoreCoordinator = owner.persistentStoreCoordinator
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
    func load(sessionID: UUID, event: PuzzleEvent? = nil) async throws -> [SessionSolveSample] {
        try Task.checkCancellation()
        return try await context.perform {
            self.context.reset()
            return try self.context.fetchSolves(forSessionID: sessionID, event: event, ascending: false).map {
                SessionSolveSample(id: $0.id, date: $0.date, time: $0.time, resultRaw: $0.resultRaw,
                    scramble: $0.scramble, comment: $0.comment, eventRawValue: $0.event, inputSourceRaw: $0.inputSourceRaw,
                    eventAttempt: $0.eventAttempt)
            }
        }
    }

    func counts(sessionIDs: [UUID]) async throws -> [UUID: Int] {
        try Task.checkCancellation()
        return try await context.perform {
            self.context.reset()
            guard !sessionIDs.isEmpty else { return [:] }
            let stores = self.context.persistentStoreCoordinator?.persistentStores ?? []
            if !stores.isEmpty && stores.allSatisfy({ $0.type == NSSQLiteStoreType }) {
                return try self.groupedCounts(sessionIDs: sessionIDs)
            }
            return try Dictionary(uniqueKeysWithValues: sessionIDs.map { id in
                let request = NSFetchRequest<NSFetchRequestResult>(entityName: Solve.entityName)
                request.predicate = NSPredicate(format: "session.id == %@", id as CVarArg)
                return (id, try self.context.count(for: request))
            })
        }
    }

    func events(sessionID: UUID) async throws -> Set<PuzzleEvent> {
        try Task.checkCancellation()
        return try await context.perform {
            self.context.reset()
            let request = NSFetchRequest<NSDictionary>(entityName: Solve.entityName)
            request.resultType = .dictionaryResultType
            request.propertiesToFetch = ["event"]
            request.returnsDistinctResults = true
            request.includesPendingChanges = false
            request.predicate = NSPredicate(format: "session.id == %@", sessionID as CVarArg)
            return Set(try self.context.fetch(request).compactMap { row in
                (row["event"] as? String).flatMap(PuzzleEvent.fromSolveEvent)
            })
        }
    }

    // Runs only on context.perform. Group in SQLite instead of scanning the solve
    // table once per session; fetch session identities, never individual solves.
    private func groupedCounts(sessionIDs: [UUID]) throws -> [UUID: Int] {
        let sessions = NSFetchRequest<Session>(entityName: Session.entityName)
        sessions.predicate = NSPredicate(format: "id IN %@", sessionIDs)
        sessions.returnsObjectsAsFaults = false
        let identities = Dictionary(uniqueKeysWithValues: try context.fetch(sessions).map { ($0.objectID, $0.id) })
        let count = NSExpressionDescription()
        count.name = "solveCount"
        count.expression = NSExpression(forFunction: "count:", arguments: [NSExpression(forKeyPath: "id")])
        count.expressionResultType = .integer64AttributeType
        let request = NSFetchRequest<NSDictionary>(entityName: Solve.entityName)
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["session", count]
        request.propertiesToGroupBy = ["session"]
        request.predicate = NSPredicate(format: "session.id IN %@", sessionIDs)
        request.includesPendingChanges = false
        var values = Dictionary(uniqueKeysWithValues: sessionIDs.map { ($0, 0) })
        for row in try context.fetch(request) {
            guard let objectID = row["session"] as? NSManagedObjectID, let id = identities[objectID],
                  let value = row["solveCount"] as? NSNumber else {
                throw CocoaError(.coderReadCorrupt)
            }
            // Session UUIDs have no model uniqueness constraint; preserve the
            // original predicate's total even for distinct objects with one UUID.
            values[id, default: 0] += value.intValue
        }
        return values
    }
}
