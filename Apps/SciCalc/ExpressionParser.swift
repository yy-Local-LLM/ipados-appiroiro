import Foundation

enum CalcError: Error {
    case syntax
    case domain
    case unknownFunction(String)
}

enum AngleMode: String {
    case degrees = "DEG"
    case radians = "RAD"
}

/// 再帰下降パーサ。+ - × ÷ ^ ! % ( ) と関数・定数に対応。暗黙の掛け算 (2π, 3(4+1)) もOK。
struct ExpressionParser {
    enum Token: Equatable {
        case number(Double)
        case op(Character)
        case lparen
        case rparen
        case ident(String)
    }

    private var tokens: [Token]
    private var pos = 0
    private let angle: AngleMode
    private let ans: Double

    static func evaluate(_ text: String, angle: AngleMode, ans: Double = 0) throws -> Double {
        var parser = ExpressionParser(tokens: try tokenize(text), angle: angle, ans: ans)
        let value = try parser.parseExpression()
        guard parser.pos == parser.tokens.count else { throw CalcError.syntax }
        guard value.isFinite else { throw CalcError.domain }
        return value
    }

    private init(tokens: [Token], angle: AngleMode, ans: Double) {
        self.tokens = tokens
        self.angle = angle
        self.ans = ans
    }

    static func tokenize(_ input: String) throws -> [Token] {
        var result: [Token] = []
        let chars = Array(input)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isWhitespace {
                i += 1
                continue
            }
            if (c.isASCII && c.isNumber) || c == "." {
                var j = i
                while j < chars.count, (chars[j].isASCII && chars[j].isNumber) || chars[j] == "." { j += 1 }
                // 指数表記 1.2E5
                if j < chars.count, chars[j] == "E" {
                    var k = j + 1
                    if k < chars.count, chars[k] == "-" || chars[k] == "+" { k += 1 }
                    var hasDigit = false
                    while k < chars.count, chars[k].isASCII && chars[k].isNumber { k += 1; hasDigit = true }
                    if hasDigit { j = k }
                }
                guard let v = Double(String(chars[i..<j])) else { throw CalcError.syntax }
                result.append(.number(v))
                i = j
                continue
            }
            switch c {
            case "+", "-", "*", "/", "^", "!", "%":
                result.append(.op(c))
            case "×": result.append(.op("*"))
            case "÷": result.append(.op("/"))
            case "−": result.append(.op("-"))
            case "(": result.append(.lparen)
            case ")": result.append(.rparen)
            case "π": result.append(.ident("pi"))
            case "√": result.append(.ident("sqrt"))
            default:
                if c.isASCII && c.isLetter {
                    var j = i
                    while j < chars.count, chars[j].isASCII && chars[j].isLetter { j += 1 }
                    result.append(.ident(String(chars[i..<j]).lowercased()))
                    i = j
                    continue
                }
                throw CalcError.syntax
            }
            i += 1
        }
        return result
    }

    private var peek: Token? { pos < tokens.count ? tokens[pos] : nil }

    private mutating func next() -> Token? {
        defer { pos += 1 }
        return peek
    }

    mutating func parseExpression() throws -> Double {
        var value = try parseTerm()
        while let t = peek {
            if t == .op("+") { pos += 1; value += try parseTerm() }
            else if t == .op("-") { pos += 1; value -= try parseTerm() }
            else { break }
        }
        return value
    }

    private mutating func parseTerm() throws -> Double {
        var value = try parseFactor()
        while let t = peek {
            switch t {
            case .op("*"):
                pos += 1
                value *= try parseFactor()
            case .op("/"):
                pos += 1
                let d = try parseFactor()
                guard d != 0 else { throw CalcError.domain }
                value /= d
            case .lparen, .ident, .number:
                // 暗黙の掛け算
                value *= try parseFactor()
            default:
                return value
            }
        }
        return value
    }

    private mutating func parseFactor() throws -> Double {
        if peek == .op("-") {
            pos += 1
            return -(try parseFactor())
        }
        if peek == .op("+") {
            pos += 1
            return try parseFactor()
        }
        let base = try parsePostfix()
        if peek == .op("^") {
            pos += 1
            let exponent = try parseFactor()
            return pow(base, exponent)
        }
        return base
    }

    private mutating func parsePostfix() throws -> Double {
        var value = try parsePrimary()
        while let t = peek {
            if t == .op("!") {
                pos += 1
                guard value >= 0, value <= 170 else { throw CalcError.domain }
                value = tgamma(value + 1)
            } else if t == .op("%") {
                pos += 1
                value /= 100
            } else {
                break
            }
        }
        return value
    }

    private mutating func parsePrimary() throws -> Double {
        guard let t = next() else { throw CalcError.syntax }
        switch t {
        case .number(let v):
            return v
        case .lparen:
            let v = try parseExpression()
            if peek == .rparen { pos += 1 } // 閉じ括弧の省略を許容
            return v
        case .ident(let name):
            switch name {
            case "pi": return .pi
            case "e": return M_E
            case "ans": return ans
            default:
                // sin(30)^2 は (sin 30)^2 として扱う
                let arg: Double
                if peek == .lparen {
                    arg = try parsePrimary()
                } else {
                    arg = try parseFactor()
                }
                return try apply(name, arg)
            }
        default:
            throw CalcError.syntax
        }
    }

    private func toRadians(_ x: Double) -> Double { angle == .degrees ? x * .pi / 180 : x }
    private func fromRadians(_ x: Double) -> Double { angle == .degrees ? x * 180 / .pi : x }

    private func apply(_ name: String, _ x: Double) throws -> Double {
        switch name {
        case "sin": return roundTiny(sin(toRadians(x)))
        case "cos": return roundTiny(cos(toRadians(x)))
        case "tan":
            let c = cos(toRadians(x))
            guard abs(c) > 1e-12 else { throw CalcError.domain }
            return roundTiny(tan(toRadians(x)))
        case "asin":
            guard (-1...1).contains(x) else { throw CalcError.domain }
            return fromRadians(asin(x))
        case "acos":
            guard (-1...1).contains(x) else { throw CalcError.domain }
            return fromRadians(acos(x))
        case "atan": return fromRadians(atan(x))
        case "ln":
            guard x > 0 else { throw CalcError.domain }
            return log(x)
        case "log":
            guard x > 0 else { throw CalcError.domain }
            return log10(x)
        case "sqrt":
            guard x >= 0 else { throw CalcError.domain }
            return x.squareRoot()
        case "abs": return abs(x)
        case "exp": return exp(x)
        default: throw CalcError.unknownFunction(name)
        }
    }

    private func roundTiny(_ x: Double) -> Double { abs(x) < 1e-12 ? 0 : x }
}

extension Double {
    var calcString: String {
        if self == self.rounded(), abs(self) < 1e15 {
            return String(format: "%.0f", self)
        }
        return String(format: "%.12g", self).replacingOccurrences(of: "e", with: "E")
    }
}
