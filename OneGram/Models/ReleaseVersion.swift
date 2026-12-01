import Foundation

nonisolated struct ReleaseVersion: Comparable, Sendable {
    private let numbers: [Int]
    private let prerelease: [String]

    var isPrerelease: Bool { !prerelease.isEmpty }

    init?(_ tag: String) {
        guard tag.range(of: #"\A[A-Za-z0-9.+-]+\z"#, options: .regularExpression) != nil else {
            return nil
        }
        let version = tag.hasPrefix("v") ? tag.dropFirst() : tag[...]
        let buildParts = version.split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false)
        guard let withoutBuild = buildParts.first,
              buildParts.count == 1 || buildParts[1].range(of: #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*$"#, options: .regularExpression) != nil else {
            return nil
        }
        let parts = withoutBuild.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard let core = parts.first else { return nil }
        let fields = core.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = fields.compactMap { Int($0) }
        guard (1...3).contains(fields.count), numbers.count == fields.count,
              fields.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) else {
            return nil
        }
        self.numbers = numbers + Array(repeating: 0, count: 3 - numbers.count)

        if parts.count == 2 {
            let identifiers = parts[1].lowercased().components(separatedBy: ".")
            guard identifiers.allSatisfy({
                $0.range(of: #"^[a-z0-9-]+$"#, options: .regularExpression) != nil
                    && (!Self.isNumeric($0) || $0.count == 1 || !$0.hasPrefix("0"))
            }) else {
                return nil
            }
            prerelease = identifiers
        } else {
            prerelease = []
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.numbers != rhs.numbers {
            return lhs.numbers.lexicographicallyPrecedes(rhs.numbers)
        }
        if lhs.isPrerelease != rhs.isPrerelease {
            return lhs.isPrerelease
        }
        return lhs.prerelease.lexicographicallyPrecedes(rhs.prerelease) { left, right in
            let leftIsNumeric = Self.isNumeric(left)
            let rightIsNumeric = Self.isNumeric(right)
            if leftIsNumeric != rightIsNumeric {
                return leftIsNumeric
            }
            if leftIsNumeric, left.count != right.count {
                return left.count < right.count
            }
            return left < right
        }
    }

    private static func isNumeric(_ identifier: String) -> Bool {
        identifier.utf8.allSatisfy { (48...57).contains($0) }
    }
}
