import Foundation

enum SudokuEngine {
    static func candidates(_ g: [Int], _ i: Int) -> [Int] {
        let r = i / 9, c = i % 9
        var used = [Bool](repeating: false, count: 10)
        for k in 0..<9 {
            used[g[r * 9 + k]] = true
            used[g[k * 9 + c]] = true
        }
        let br = r / 3 * 3, bc = c / 3 * 3
        for dr in 0..<3 {
            for dc in 0..<3 {
                used[g[(br + dr) * 9 + bc + dc]] = true
            }
        }
        return (1...9).filter { !used[$0] }
    }

    /// ランダムに盤面を埋める (バックトラック)
    static func fill(_ g: inout [Int]) -> Bool {
        guard let i = g.firstIndex(of: 0) else { return true }
        for v in candidates(g, i).shuffled() {
            g[i] = v
            if fill(&g) { return true }
        }
        g[i] = 0
        return false
    }

    /// 解の個数を limit まで数える
    static func countSolutions(_ g: inout [Int], limit: Int) -> Int {
        var bestIndex = -1
        var bestCandidates: [Int] = []
        for i in 0..<81 where g[i] == 0 {
            let c = candidates(g, i)
            if bestIndex == -1 || c.count < bestCandidates.count {
                bestIndex = i
                bestCandidates = c
                if c.count <= 1 { break }
            }
        }
        if bestIndex == -1 { return 1 }
        var total = 0
        for v in bestCandidates {
            g[bestIndex] = v
            total += countSolutions(&g, limit: limit - total)
            if total >= limit { break }
        }
        g[bestIndex] = 0
        return total
    }

    static func generate(clues: Int) -> (puzzle: [Int], solution: [Int]) {
        var solution = [Int](repeating: 0, count: 81)
        _ = fill(&solution)
        var puzzle = solution
        var filled = 81
        for i in (0..<81).shuffled() {
            if filled <= clues { break }
            let backup = puzzle[i]
            puzzle[i] = 0
            var copy = puzzle
            if countSolutions(&copy, limit: 2) != 1 {
                puzzle[i] = backup
            } else {
                filled -= 1
            }
        }
        return (puzzle, solution)
    }
}

enum SudokuDifficulty: String, CaseIterable, Identifiable {
    case easy = "やさしい", normal = "ふつう", hard = "むずかしい", expert = "鬼"
    var id: String { rawValue }
    var clues: Int {
        switch self {
        case .easy: 40
        case .normal: 32
        case .hard: 27
        case .expert: 23
        }
    }
}
