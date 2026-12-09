import Foundation

/// Row-major 4×4 matrix acting on column vectors. Translation uses the mesh's units.
/// No implicit scaling, axis flips or coordinate normalization is permitted.
public struct RigidTransform: Codable, Sendable {
    public let rows: [[Double]]

    public init(rows: [[Double]]) throws {
        guard rows.count == 4,
              rows.allSatisfy({ $0.count == 4 && $0.allSatisfy(\.isFinite) }) else {
            throw ContractError.invalidTransform
        }
        let last = [0.0, 0.0, 0.0, 1.0]
        guard zip(rows[3], last).allSatisfy({ abs($0 - $1) < 1e-6 }) else {
            throw ContractError.invalidTransform
        }
        for i in 0..<3 {
            for j in 0..<3 {
                let dot = (0..<3).reduce(0.0) { $0 + rows[i][$1] * rows[j][$1] }
                guard abs(dot - (i == j ? 1.0 : 0.0)) < 1e-5 else {
                    throw ContractError.invalidTransform
                }
            }
        }
        let r = rows
        let determinant = r[0][0] * (r[1][1] * r[2][2] - r[1][2] * r[2][1])
            - r[0][1] * (r[1][0] * r[2][2] - r[1][2] * r[2][0])
            + r[0][2] * (r[1][0] * r[2][1] - r[1][1] * r[2][0])
        guard abs(determinant - 1) < 1e-5 else { throw ContractError.invalidTransform }
        self.rows = rows
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(rows: container.decode([[Double]].self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rows)
    }
}
