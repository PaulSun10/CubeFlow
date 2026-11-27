import CoreData
import Foundation

enum SolveResult: String, CaseIterable {
    case solved
    case plusTwo
    case dnf
}

enum SolveInputSource: String, Codable, CaseIterable, Sendable {
    case appTimer
    case manualEntry
    case bluetoothTimer
    case smartCube
    case smartCubeAndBluetoothTimer

    nonisolated var localizationKey: String {
        switch self {
        case .appTimer: "solve.method.touch"
        case .manualEntry: "solve.method.typing"
        case .smartCube: "solve.method.smart_cube"
        case .bluetoothTimer: "solve.method.smart_timer"
        case .smartCubeAndBluetoothTimer: "solve.method.combined"
        }
    }
}

final class Solve: NSManagedObject, Identifiable {
    static let entityName = "Solve"

    @NSManaged var id: UUID
    @NSManaged var time: Double
    @NSManaged var date: Date
    @NSManaged var scramble: String
    @NSManaged var event: String
    @NSManaged var resultRaw: String
    @NSManaged var inputSourceRaw: String?
    @NSManaged var reconstructionData: Data?
    @NSManaged var session: Session?

    var result: SolveResult {
        get { SolveResult(rawValue: resultRaw) ?? .solved }
        set { resultRaw = newValue.rawValue }
    }

    var comment: String {
        get { SolveCommentStore.shared.comment(for: id) }
        set { SolveCommentStore.shared.setComment(newValue, for: id) }
    }

    var inputSource: SolveInputSource? {
        get { inputSourceRaw.flatMap(SolveInputSource.init(rawValue:)) }
        set { inputSourceRaw = newValue?.rawValue }
    }

    var reconstruction: SolveReconstruction? {
        get {
            guard !isEventAttempt, let reconstructionData else { return nil }
            return try? JSONDecoder().decode(SolveReconstruction.self, from: reconstructionData)
        }
        set {
            guard !isEventAttempt else { return }
            reconstructionData = try? newValue.map { try JSONEncoder().encode($0) }
        }
    }

    nonisolated var isEventAttempt: Bool { inputSourceRaw == EventAttempt.storageSource }

    nonisolated var eventAttempt: EventAttempt? {
        isEventAttempt ? EventAttempt.decode(reconstructionData) : nil
    }

    /// Store a versioned, mutually exclusive payload in the existing binary
    /// field so the programmatic Core Data schema and existing stores stay compatible.
    @MainActor
    static func saveEventAttempt(_ attempt: EventAttempt, event: String, session: Session,
                                 context: NSManagedObjectContext) throws -> Solve {
        if let existing = try context.fetchSolve(with: attempt.id) {
            guard existing.eventAttempt == attempt, existing.session?.id == session.id else {
                throw CocoaError(.validationMultipleErrors)
            }
            return existing
        }
        let payload = try JSONEncoder().encode(attempt)
        let wallDuration = attempt.elapsed + (attempt.pausedDuration ?? 0)
        let solve = Solve(time: attempt.elapsed, date: attempt.startedAt.addingTimeInterval(wallDuration),
                          scramble: attempt.scrambles.first ?? "", event: event,
                          result: attempt.isDNF ? .dnf : .solved, session: session, context: context)
        solve.id = attempt.id
        solve.inputSourceRaw = EventAttempt.storageSource
        solve.reconstructionData = payload
        do { try context.save() }
        catch {
            context.delete(solve)
            throw error
        }
        return solve
    }

    convenience init(
        time: Double,
        date: Date = .now,
        scramble: String = "",
        comment: String = "",
        event: String,
        result: SolveResult = .solved,
        inputSource: SolveInputSource? = nil,
        reconstruction: SolveReconstruction? = nil,
        session: Session?,
        context: NSManagedObjectContext? = nil
    ) {
        self.init(context: context ?? session?.managedObjectContext ?? PersistenceController.shared.container.viewContext)
        self.id = UUID()
        self.time = time
        self.date = date
        self.scramble = scramble
        if !comment.isEmpty {
            self.comment = comment
        }
        self.event = event
        self.resultRaw = result.rawValue
        self.inputSourceRaw = inputSource?.rawValue
        self.reconstruction = reconstruction
        self.session = session
    }
}

private final class SolveCommentStore: @unchecked Sendable {
    static let shared = SolveCommentStore()

    private let lock = NSLock()
    private let defaultsKey = "solveCommentsByID"
    private var comments: [String: String]

    private init() {
        comments = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: String] ?? [:]
    }

    func comment(for id: UUID) -> String {
        lock.lock()
        defer { lock.unlock() }
        return comments[id.uuidString] ?? ""
    }

    func setComment(_ comment: String, for id: UUID) {
        lock.lock()
        let key = id.uuidString
        guard comments[key] != comment, !(comment.isEmpty && comments[key] == nil) else {
            lock.unlock()
            return
        }
        if comment.isEmpty {
            comments.removeValue(forKey: key)
        } else {
            comments[key] = comment
        }
        UserDefaults.standard.set(comments, forKey: defaultsKey)
        lock.unlock()
    }
}

extension Solve {
    @nonobjc nonisolated class func fetchRequest() -> NSFetchRequest<Solve> {
        NSFetchRequest<Solve>(entityName: entityName)
    }
}
