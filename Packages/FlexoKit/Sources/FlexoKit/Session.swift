import Foundation

public struct SessionSettings: Codable, Hashable, Sendable {
    /// Segundos para colocarse antes de cada estiramiento.
    public var prepareSeconds: Int
    /// Segundos para cambiar de lado.
    public var switchSideSeconds: Int
    /// Multiplica los segundos de cada paso (0.5…2).
    public var holdMultiplier: Double

    public init(prepareSeconds: Int = 5, switchSideSeconds: Int = 3, holdMultiplier: Double = 1) {
        self.prepareSeconds = prepareSeconds; self.switchSideSeconds = switchSideSeconds; self.holdMultiplier = holdMultiplier
    }

    // Campos que falten (de una versión anterior) toman su valor por defecto en vez de invalidar todo.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SessionSettings()
        prepareSeconds = try c.decodeIfPresent(Int.self, forKey: .prepareSeconds) ?? d.prepareSeconds
        switchSideSeconds = try c.decodeIfPresent(Int.self, forKey: .switchSideSeconds) ?? d.switchSideSeconds
        holdMultiplier = try c.decodeIfPresent(Double.self, forKey: .holdMultiplier) ?? d.holdMultiplier
    }
}

public enum Side: String, Codable, Sendable {
    case left, right
    public var displayName: String { self == .left ? "Lado izquierdo" : "Lado derecho" }
}

public struct Segment: Hashable, Sendable {
    public enum Kind: Hashable, Sendable { case prepare, switchSide, hold }
    public let kind: Kind
    public let stepIndex: Int
    public let stretchID: String
    public let side: Side?
    public let seconds: Int
}

/// La rutina convertida en una secuencia de tramos con tiempo.
public struct SessionPlan: Sendable {
    public let segments: [Segment]
    public let stepCount: Int

    public init(routine: Routine, library: StretchLibrary, settings: SessionSettings = .init()) {
        var out: [Segment] = []
        let steps = routine.steps.filter { library[$0.stretchID] != nil }
        for (i, step) in steps.enumerated() {
            let stretch = library[step.stretchID]!
            let hold = max(5, Int((Double(step.seconds) * settings.holdMultiplier).rounded()))
            if settings.prepareSeconds > 0 {
                out.append(Segment(kind: .prepare, stepIndex: i, stretchID: stretch.id, side: stretch.isUnilateral ? .left : nil,
                                   seconds: settings.prepareSeconds))
            }
            if stretch.isUnilateral {
                out.append(Segment(kind: .hold, stepIndex: i, stretchID: stretch.id, side: .left, seconds: hold))
                if settings.switchSideSeconds > 0 {
                    out.append(Segment(kind: .switchSide, stepIndex: i, stretchID: stretch.id, side: .right,
                                       seconds: settings.switchSideSeconds))
                }
                out.append(Segment(kind: .hold, stepIndex: i, stretchID: stretch.id, side: .right, seconds: hold))
            } else {
                out.append(Segment(kind: .hold, stepIndex: i, stretchID: stretch.id, side: nil, seconds: hold))
            }
        }
        segments = out
        stepCount = steps.count
    }

    public var totalSeconds: Int { segments.reduce(0) { $0 + $1.seconds } }
    public var holdSeconds: Int { segments.filter { $0.kind == .hold }.reduce(0) { $0 + $1.seconds } }
}

/// Temporizador de una sesión, sin dependencias de UI: la app le llama `tick` cada segundo.
public struct SessionEngine: Sendable {
    public enum Event: Equatable, Sendable {
        case segmentStarted(Int)
        case countdown(Int)
        case finished
    }

    public let plan: SessionPlan
    public private(set) var index = 0
    public private(set) var remaining: Int
    public private(set) var isPaused = false
    public private(set) var isFinished = false
    /// Segundos realmente transcurridos sin pausa.
    public private(set) var elapsed = 0

    public init(plan: SessionPlan) {
        self.plan = plan
        self.remaining = plan.segments.first?.seconds ?? 0
        self.isFinished = plan.segments.isEmpty
    }

    public var current: Segment? { isFinished ? nil : plan.segments[index] }

    public var segmentProgress: Double {
        guard let c = current, c.seconds > 0 else { return 1 }
        return 1 - Double(remaining) / Double(c.seconds)
    }

    public var overallProgress: Double {
        let total = plan.totalSeconds
        guard total > 0 else { return 1 }
        let done = plan.segments.prefix(index).reduce(0) { $0 + $1.seconds } + ((current?.seconds ?? 0) - remaining)
        return isFinished ? 1 : Double(done) / Double(total)
    }

    /// El siguiente estiramiento distinto al actual, para mostrar "A continuación".
    public var upNext: Segment? {
        guard let c = current else { return nil }
        return plan.segments[(index + 1)...].first { $0.stepIndex != c.stepIndex && $0.kind == .hold }
    }

    public mutating func setPaused(_ paused: Bool) { if !isFinished { isPaused = paused } }

    /// Avanza un segundo.
    @discardableResult
    public mutating func tick() -> [Event] {
        guard !isPaused, !isFinished else { return [] }
        elapsed += 1
        remaining -= 1
        if remaining <= 0 { return advance(to: index + 1) }
        return remaining <= 3 ? [.countdown(remaining)] : []
    }

    @discardableResult
    public mutating func skip() -> [Event] {
        guard !isFinished else { return [] }
        // Saltar el estiramiento entero (ambos lados y su preparación).
        let step = plan.segments[index].stepIndex
        let next = plan.segments.indices.first { $0 > index && plan.segments[$0].stepIndex != step } ?? plan.segments.count
        return advance(to: next)
    }

    @discardableResult
    public mutating func back() -> [Event] {
        guard !isFinished else { return [] }
        let step = plan.segments[index].stepIndex
        let first = plan.segments.indices.first { plan.segments[$0].stepIndex == step }!
        // Si ya empezó, reinicia el estiramiento; si no, vuelve al anterior.
        if index > first || remaining < plan.segments[index].seconds { return advance(to: first) }
        let prevStart = plan.segments.indices.first { plan.segments[$0].stepIndex == step - 1 } ?? first
        return advance(to: prevStart)
    }

    private mutating func advance(to newIndex: Int) -> [Event] {
        if newIndex >= plan.segments.count {
            isFinished = true
            remaining = 0
            return [.finished]
        }
        index = newIndex
        remaining = plan.segments[newIndex].seconds
        // Un tramo de 3 s o menos empieza ya en la cuenta atrás.
        return remaining <= 3 ? [.segmentStarted(newIndex), .countdown(remaining)] : [.segmentStarted(newIndex)]
    }
}
