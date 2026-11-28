.pragma library
// A small calculator for Spotlight-style search. Parses the expression
// itself (no eval) and returns a number, or null when the text isn't a
// calculation. Accepts a decimal comma, ×, ÷, ^, a trailing % for
// percent, √, and sqrt, sin, cos, tan, log (base 10), ln, abs, round,
// with pi and e.

var functions = {
    sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, tan: Math.tan,
    log: Math.log10 || function (x) { return Math.log(x) / Math.LN10 },
    ln: Math.log, abs: Math.abs, round: Math.round
}
var constants = { pi: Math.PI, "π": Math.PI, e: Math.E }

function tokenize(text) {
    var tokens = []
    var i = 0
    // With both separators present, "1.234,5" style grouping is ambiguous: refuse it.
    if (/\d[.,]\d{3}[.,]/.test(text))
        return null
    while (i < text.length) {
        var c = text[i]
        if (/\s/.test(c)) { i++; continue }
        var number = /^(\d+([.,]\d+)?|[.,]\d+)/.exec(text.slice(i))
        if (number) {
            tokens.push({ type: "num", value: parseFloat(number[0].replace(",", ".")) })
            i += number[0].length
            continue
        }
        var word = /^[a-zπ]+/i.exec(text.slice(i))
        if (word) {
            var name = word[0].toLowerCase()
            if (name === "x") tokens.push({ type: "op", value: "*" }) // 2x3
            else if (functions[name]) tokens.push({ type: "fn", value: name })
            else if (constants[name] !== undefined) tokens.push({ type: "num", value: constants[name], constant: true })
            else return null
            i += word[0].length
            continue
        }
        var op = { "+": "+", "-": "-", "−": "-", "*": "*", "×": "*", "x": "*", "/": "/", "÷": "/",
                   "^": "^", "%": "%", "(": "(", ")": ")", "√": "√" }[c]
        if (!op)
            return null
        tokens.push({ type: "op", value: op })
        i++
    }
    return tokens
}

function evaluate(text) {
    var tokens = tokenize(String(text).trim())
    if (!tokens || tokens.length === 0)
        return null
    var pos = 0
    var operators = 0

    function peek() { return tokens[pos] }
    function take(value) {
        var t = tokens[pos]
        if (t && t.type === "op" && t.value === value) { pos++; return true }
        return false
    }

    function expression() {
        var value = term()
        while (true) {
            if (take("+")) { operators++; value += term() }
            else if (take("-")) { operators++; value -= term() }
            else return value
        }
    }
    function term() {
        var value = power()
        while (true) {
            if (take("*")) { operators++; value *= power() }
            else if (take("/")) { operators++; value /= power() }
            else return value
        }
    }
    function power() {
        var base = unary()
        if (take("^")) { operators++; return Math.pow(base, power()) }
        return base
    }
    function unary() {
        if (take("-")) return -unary()
        if (take("+")) return unary()
        if (take("√")) { operators++; return Math.sqrt(unary()) }
        return postfix()
    }
    function postfix() {
        var value = primary()
        while (take("%")) { operators++; value /= 100 }
        return value
    }
    function primary() {
        var t = peek()
        if (!t) throw new Error("end")
        if (t.type === "num") {
            pos++
            if (t.constant) operators++
            return t.value
        }
        if (t.type === "fn") {
            pos++
            operators++
            if (!take("(")) throw new Error("(")
            var inner = expression()
            if (!take(")")) throw new Error(")")
            return functions[t.value](inner)
        }
        if (take("(")) {
            var value = expression()
            if (!take(")")) throw new Error(")")
            return value
        }
        throw new Error("token")
    }

    try {
        var result = expression()
        // A lone number is not a calculation.
        if (pos !== tokens.length || operators === 0 || !isFinite(result))
            return null
        return result
    } catch (error) {
        return null
    }
}
