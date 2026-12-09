/// A bounded three-height capture plan. Completion still comes from the capture SDK.
public struct ScanPassGuide: Sendable {
    public enum Height: Int, Sendable { case normal = 1, high, low }
    public enum Action: Equatable, Sendable { case wait, nextHeight, finish }
    public private(set) var height: Height = .normal
    private var startingShots = 0

    public init() {}

    public func action(completed: Bool, shots: Int, limit: Int) -> Action {
        guard shots > 0 else { return .wait }
        if limit > 0 && shots >= limit { return .finish }
        guard completed, shots > startingShots else { return .wait }
        return height == .low ? .finish : .nextHeight
    }

    @discardableResult
    public mutating func advance(completed: Bool, shots: Int, limit: Int) -> Bool {
        guard action(completed: completed, shots: shots, limit: limit) == .nextHeight,
              let next = Height(rawValue: height.rawValue + 1) else { return false }
        height = next
        startingShots = shots
        return true
    }
}
