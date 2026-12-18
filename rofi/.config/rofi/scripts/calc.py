#!/usr/bin/env python3
"""Anya Forger Rofi calculator.

Rofi script-mode contract:
  ROFI_RETV=0  -> main menu
  ROFI_RETV=1  -> entry selected; ROFI_INFO picks the action
  ROFI_RETV=2  -> the typed text is an expression: evaluate it

Expressions are parsed with the `ast` module; only whitelisted
functions, constants and operators can run (no arbitrary Python).

Terminal use:
  calc.py --eval "sin(45) + sqrt(16)"

Conventions:
  * Trigonometry uses degrees (sinr/cosr/tanr take radians). Inside
    calculus functions (deriv, integrate, sumseq, prodseq) trig is
    radians, because that is what d/dx means.
  * log(x) is the natural logarithm, like Python; use log10/log2/logb
    for other bases.
  * Lists work as arguments: mean([2, 4, 6]), matmul([[1, 2], [3, 4]],
    [[5, 6], [7, 8]]), roots([1, -3, 2]).
  * Bitwise: 6 & 3, 6 | 3, ~5, 1 << 4 and xor(6, 3); `^` means power.
  * `50%` means 50/100, `n!` is factorial, `ans` is the previous result.
  * History and `ans` live in ~/.cache/rofi/calc.
"""

from __future__ import annotations

import ast
import cmath
import math
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

STATE_DIR = Path.home() / ".cache" / "rofi" / "calc"
HISTORY_FILE = STATE_DIR / "history"
ANSWER_FILE = STATE_DIR / "ans"
HISTORY_LIMIT = 25

SUMSEQ_LIMIT = 1_000_000
PRODSEQ_LIMIT = 10_000
FACTOR_LIMIT = 10**13
FIB_LIMIT = 100_000
IDENTITY_LIMIT = 12

SAFE_GLOBALS = {"__builtins__": {}}
DEVNULL = subprocess.DEVNULL


class CalcError(Exception):
    """A user-visible evaluation error."""


def clean(value: str) -> str:
    """Keep one Rofi row option on one line."""
    return (
        value.replace("\x00", " ")
        .replace("\x1f", " ")
        .replace("\t", " ")
        .replace("\n", " ")
        .strip()
    )


# --------------------------------------------------------------------------
# Input helpers
# --------------------------------------------------------------------------


def _vec(value) -> list:
    """Accept only non-empty lists of numbers."""
    if not isinstance(value, (list, tuple)):
        raise CalcError("expected a list, e.g. mean([2, 4, 6])")
    items = list(value)
    if not items:
        raise CalcError("list is empty")
    for item in items:
        if isinstance(item, bool) or not isinstance(item, (int, float, complex)):
            raise CalcError("lists may contain only numbers")
    return items


def _real_vec(value) -> list[float]:
    items = _vec(value)
    for item in items:
        if isinstance(item, complex):
            raise CalcError("statistics expect real numbers")
    return items


def _pairs(a, b) -> tuple[list[float], list[float]]:
    x, y = _real_vec(a), _real_vec(b)
    if len(x) != len(y):
        raise CalcError("both lists must have the same length")
    return x, y


def _mat(value) -> list[list]:
    """Accept only rectangular matrices of numbers."""
    if not isinstance(value, (list, tuple)) or not value:
        raise CalcError("expected a matrix, e.g. [[1, 2], [3, 4]]")
    rows = [_vec(row) for row in value]
    width = len(rows[0])
    if any(len(row) != width for row in rows):
        raise CalcError("matrix rows must all have the same length")
    return rows


def _int(value, what: str = "value") -> int:
    if isinstance(value, bool):
        raise CalcError(f"{what} must be an integer")
    if isinstance(value, int):
        return value
    if isinstance(value, float) and value.is_integer():
        return int(value)
    raise CalcError(f"{what} must be an integer")


# --------------------------------------------------------------------------
# Math function implementations
# --------------------------------------------------------------------------


def _degrees(function):
    """Wrap a radians-based math function so it takes degrees."""
    return lambda x: function(math.radians(x))


def _from_degrees(function):
    """Wrap an inverse trig function so it returns degrees."""
    return lambda x: math.degrees(function(x))


def _sqrt(x):
    """Square root that continues into complex numbers for x < 0."""
    return cmath.sqrt(x) if x < 0 else math.sqrt(x)


def _nthroot(x, n):
    """Real n-th root; keeps the sign for odd roots of negatives."""
    if x < 0 and float(n).is_integer() and int(n) % 2 == 1:
        return -((-x) ** (1.0 / n))
    return x ** (1.0 / n)


def _factorial(x):
    """Factorial for integers, gamma(x + 1) for fractional x."""
    if isinstance(x, float) and x.is_integer():
        x = int(x)
    if isinstance(x, int):
        return math.factorial(x)
    return math.gamma(x + 1)


# Statistics -------------------------------------------------------------


def _mean(values):
    items = _real_vec(values)
    return sum(items) / len(items)


def _median(values):
    items = sorted(_real_vec(values))
    mid = len(items) // 2
    if len(items) % 2:
        return items[mid]
    return (items[mid - 1] + items[mid]) / 2


def _mode(values):
    items = _real_vec(values)
    counts: dict[float, int] = {}
    for item in items:
        counts[item] = counts.get(item, 0) + 1
    best = max(counts.values())
    if best == 1:
        raise CalcError("no value repeats, so there is no mode")
    return min(k for k, c in counts.items() if c == best)


def _variance(values, sample: bool):
    items = _real_vec(values)
    if sample and len(items) < 2:
        raise CalcError("sample variance needs at least 2 values")
    m = sum(items) / len(items)
    total = sum((x - m) ** 2 for x in items)
    return total / (len(items) - 1 if sample else len(items))


def _cov(a, b):
    x, y = _pairs(a, b)
    mx, my = sum(x) / len(x), sum(y) / len(y)
    return sum((p - mx) * (q - my) for p, q in zip(x, y)) / len(x)


def _corr(a, b):
    x, y = _pairs(a, b)
    mx, my = sum(x) / len(x), sum(y) / len(y)
    num = sum((p - mx) * (q - my) for p, q in zip(x, y))
    den = math.sqrt(sum((p - mx) ** 2 for p in x) * sum((q - my) ** 2 for q in y))
    if den == 0:
        raise CalcError("correlation needs variation in both lists")
    return num / den


# Linear algebra ---------------------------------------------------------


def _dot(a, b):
    x, y = _pairs(a, b)
    return sum(p * q for p, q in zip(x, y))


def _cross(a, b):
    x, y = _vec(a), _vec(b)
    if len(x) != 3 or len(y) != 3:
        raise CalcError("cross needs two 3D vectors, e.g. cross([1, 0, 0], [0, 1, 0])")
    return [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]


def _norm(values):
    items = _real_vec(values)
    return math.sqrt(sum(v * v for v in items))


def _matmul(A, B):
    a = _mat(A)
    cols = len(a[0])
    if isinstance(B, (list, tuple)) and B and not isinstance(B[0], (list, tuple)):
        b = [[v] for v in _vec(B)]  # flat list acts as a column vector
        as_vector = True
    else:
        b = _mat(B)
        as_vector = False
    if len(b) != cols:
        raise CalcError(f"shape mismatch: {len(a)}x{cols} times {len(b)}x{len(b[0])}")
    n = len(b[0])
    out = [
        [sum(a[i][k] * b[k][j] for k in range(cols)) for j in range(n)]
        for i in range(len(a))
    ]
    return [row[0] for row in out] if as_vector else out


def _transpose(A):
    return [list(row) for row in zip(*_mat(A))]


def _trace(A):
    m = _mat(A)
    if any(len(row) != len(m) for row in m):
        raise CalcError("trace needs a square matrix")
    return sum(m[i][i] for i in range(len(m)))


def _det(A):
    m = _mat(A)
    n = len(m)
    if any(len(row) != n for row in m):
        raise CalcError("determinant needs a square matrix")
    a = [[float(v) for v in row] for row in m]
    det = 1.0
    for i in range(n):
        pivot = max(range(i, n), key=lambda k: abs(a[k][i]))
        if abs(a[pivot][i]) < 1e-13:
            return 0.0
        if pivot != i:
            a[i], a[pivot] = a[pivot], a[i]
            det = -det
        det *= a[i][i]
        for k in range(i + 1, n):
            factor = a[k][i] / a[i][i]
            for j in range(i, n):
                a[k][j] -= factor * a[i][j]
    return det


def _inv(A):
    m = _mat(A)
    n = len(m)
    if any(len(row) != n for row in m):
        raise CalcError("inverse needs a square matrix")
    a = [
        [float(v) for v in row] + [1.0 if i == j else 0.0 for j in range(n)]
        for i, row in enumerate(m)
    ]
    for i in range(n):
        pivot = max(range(i, n), key=lambda k: abs(a[k][i]))
        if abs(a[pivot][i]) < 1e-13:
            raise CalcError("matrix is singular — it has no inverse")
        a[i], a[pivot] = a[pivot], a[i]
        scale = a[i][i]
        a[i] = [v / scale for v in a[i]]
        for k in range(n):
            if k != i and a[k][i] != 0.0:
                factor = a[k][i]
                a[k] = [kv - factor * iv for kv, iv in zip(a[k], a[i])]
    return [row[n:] for row in a]


def _identity(n):
    size = _int(n, "size")
    if not 1 <= size <= IDENTITY_LIMIT:
        raise CalcError(f"size must be between 1 and {IDENTITY_LIMIT}")
    return [[1.0 if i == j else 0.0 for j in range(size)] for i in range(size)]


# Number theory ----------------------------------------------------------


def _isprime(n):
    n = _int(n)
    if n < 2:
        return False
    for p in (2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37):
        if n % p == 0:
            return n == p
    # Miller–Rabin with these witnesses is exact for n < 3.3e24.
    d, r = n - 1, 0
    while d % 2 == 0:
        d //= 2
        r += 1
    for a in (2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37):
        x = pow(a, d, n)
        if x in (1, n - 1):
            continue
        for _ in range(r - 1):
            x = x * x % n
            if x == n - 1:
                break
        else:
            return False
    return True


def _prime_powers(n):
    powers: dict[int, int] = {}
    p = 2
    while p * p <= n:
        if n % p == 0:
            while n % p == 0:
                n //= p
                powers[p] = powers.get(p, 0) + 1
        p += 1 if p == 2 else 2
    if n > 1:
        powers[n] = powers.get(n, 0) + 1
    return powers


def _factor(n):
    n = _int(n)
    if n in (-1, 0, 1):
        return str(n)
    if abs(n) > FACTOR_LIMIT:
        raise CalcError("too large to factor — limit is 10^13")
    sign = "-" if n < 0 else ""
    parts = []
    for p, e in sorted(_prime_powers(abs(n)).items()):
        if e == 1:
            parts.append(str(p))
        elif e == 2:
            parts.append(f"{p}²")
        elif e == 3:
            parts.append(f"{p}³")
        else:
            parts.append(f"{p}^{e}")
    return sign + " × ".join(parts)


def _divisors(n):
    n = _int(n)
    if n <= 0:
        raise CalcError("divisors need a positive integer")
    if n > FACTOR_LIMIT:
        raise CalcError("too large — limit is 10^13")
    divs = [1]
    for p, e in sorted(_prime_powers(n).items()):
        divs = [d * p**k for d in divs for k in range(e + 1)]
    divs = sorted(set(divs))
    if len(divs) > 500:
        raise CalcError("too many divisors to display")
    return divs


def _fib(n):
    n = _int(n)
    if n < 0:
        raise CalcError("n must be ≥ 0")
    if n > FIB_LIMIT:
        raise CalcError(f"limit is fib({FIB_LIMIT})")

    def doubling(k):  # returns (F(k), F(k + 1)) via fast doubling
        if k == 0:
            return (0, 1)
        a, b = doubling(k >> 1)
        c = a * (2 * b - a)
        d = a * a + b * b
        return (d, c + d) if k & 1 else (c, d)

    return doubling(n)[0]


def _modpow(base, exponent, modulus):
    b, e, m = _int(base), _int(exponent), _int(modulus, "modulus")
    if m <= 0:
        raise CalcError("modulus must be positive")
    try:
        return pow(b, e, m)
    except ValueError as error:
        raise CalcError("a negative exponent needs a base invertible mod m") from error


def _modinv(a, m):
    av, mv = _int(a), _int(m, "modulus")
    if mv <= 0:
        raise CalcError("modulus must be positive")
    try:
        return pow(av, -1, mv)
    except ValueError as error:
        raise CalcError(f"{av} has no inverse mod {mv}") from error


def _xor(a, b):
    return _int(a) ^ _int(b)


# Machine learning -------------------------------------------------------


def _sigmoid(x):
    if x >= 0:
        return 1.0 / (1.0 + math.exp(-x))
    e = math.exp(x)
    return e / (1.0 + e)


def _relu(x):
    if isinstance(x, complex):
        raise CalcError("relu needs a real number")
    return x if x > 0 else 0


def _softmax(values):
    items = _real_vec(values)
    top = max(items)
    exps = [math.exp(v - top) for v in items]
    total = sum(exps)
    return [e / total for e in exps]


# Calculus ---------------------------------------------------------------


def _polyval(c, x):
    total = c[0]
    for coefficient in c[1:]:
        total = total * x + coefficient
    return total


def _deriv(expr, x):
    code, namespace = _compile_sub(expr)

    def f(v):
        namespace["x"] = namespace["n"] = v
        return eval(code, SAFE_GLOBALS, namespace)

    h = 1e-6 if isinstance(x, complex) else 1e-6 * (1.0 + abs(x))
    return (f(x + h) - f(x - h)) / (2.0 * h)


def _integrate(expr, a, b):
    if isinstance(a, complex) or isinstance(b, complex):
        raise CalcError("integration bounds must be real numbers")
    code, namespace = _compile_sub(expr)

    def f(v):
        namespace["x"] = namespace["n"] = v
        value = eval(code, SAFE_GLOBALS, namespace)
        if isinstance(value, complex):
            raise CalcError("the integrand returned a complex value")
        return value

    steps = 2000
    h = (b - a) / steps
    if h == 0:
        return 0.0
    total = f(a) + f(b)
    for i in range(1, steps):
        total += f(a + i * h) * (4.0 if i % 2 else 2.0)
    return total * h / 3.0


def _sumseq(expr, start, end):
    code, namespace = _compile_sub(expr)
    lo, hi = _int(start, "start"), _int(end, "end")
    if hi < lo:
        raise CalcError("end must be ≥ start")
    if hi - lo + 1 > SUMSEQ_LIMIT:
        raise CalcError(f"too many terms — limit is {SUMSEQ_LIMIT:,}")
    total = 0
    for k in range(lo, hi + 1):
        namespace["x"] = namespace["n"] = k
        total += eval(code, SAFE_GLOBALS, namespace)
    return total


def _prodseq(expr, start, end):
    code, namespace = _compile_sub(expr)
    lo, hi = _int(start, "start"), _int(end, "end")
    if hi < lo:
        raise CalcError("end must be ≥ start")
    if hi - lo + 1 > PRODSEQ_LIMIT:
        raise CalcError(f"too many terms — limit is {PRODSEQ_LIMIT:,}")
    total = 1
    for k in range(lo, hi + 1):
        namespace["x"] = namespace["n"] = k
        total *= eval(code, SAFE_GLOBALS, namespace)
    return total


def _roots(coeffs):
    """Roots of a polynomial given highest-degree-first coefficients."""
    c = [complex(v) for v in _vec(coeffs)]
    while len(c) > 1 and c[0] == 0:
        c.pop(0)
    if len(c) < 2:
        raise CalcError("need at least 2 coefficients, e.g. roots([1, -3, 2])")
    lead = c[0]
    c = [v / lead for v in c]
    n = len(c) - 1
    if n == 1:
        out = [-c[1]]
    elif n == 2:
        root = cmath.sqrt(c[1] * c[1] - 4.0 * c[2])
        out = [(-c[1] + root) / 2.0, (-c[1] - root) / 2.0]
    else:
        # Durand–Kerner iteration for any degree.
        out = [(0.4 + 0.9j) ** k for k in range(n)]
        for _ in range(500):
            moved = 0.0
            for i in range(n):
                numerator = _polyval(c, out[i])
                denominator = 1.0 + 0.0j
                for j in range(n):
                    if j != i:
                        denominator *= out[i] - out[j]
                if denominator == 0:
                    denominator = 1e-30
                delta = numerator / denominator
                out[i] -= delta
                moved = max(moved, abs(delta))
            if moved < 1e-14:
                break
    tidied = [z.real if abs(z.imag) < 1e-9 * (1.0 + abs(z.real)) else z for z in out]

    def sort_key(z):
        return (1, z.real, z.imag) if isinstance(z, complex) else (0, z, 0.0)

    tidied.sort(key=sort_key)
    return tidied


# --------------------------------------------------------------------------
# Registry
# --------------------------------------------------------------------------

FUNCTIONS = {
    # Trigonometry — degrees
    "sin": _degrees(math.sin),
    "cos": _degrees(math.cos),
    "tan": _degrees(math.tan),
    "asin": _from_degrees(math.asin),
    "acos": _from_degrees(math.acos),
    "atan": _from_degrees(math.atan),
    "atan2": lambda y, x: math.degrees(math.atan2(y, x)),
    "deg": math.degrees,
    "rad": math.radians,
    # Trigonometry — radians
    "sinr": math.sin,
    "cosr": math.cos,
    "tanr": math.tan,
    "asinr": math.asin,
    "acosr": math.acos,
    "atanr": math.atan,
    "atan2r": math.atan2,
    # Hyperbolic
    "sinh": math.sinh,
    "cosh": math.cosh,
    "tanh": math.tanh,
    "asinh": math.asinh,
    "acosh": math.acosh,
    "atanh": math.atanh,
    # Powers and roots
    "sqrt": _sqrt,
    "cbrt": math.cbrt,
    "nthroot": _nthroot,
    "pow": lambda x, y: x**y,
    "exp": math.exp,
    "abs": abs,
    # Logarithms — log is natural, like Python
    "ln": math.log,
    "log": math.log,
    "log10": math.log10,
    "log2": math.log2,
    "logb": lambda x, base: math.log(x, base),
    # Combinatorics
    "factorial": _factorial,
    "perm": math.perm,
    "npr": math.perm,
    "comb": math.comb,
    "ncr": math.comb,
    # Rounding and misc
    "floor": math.floor,
    "ceil": math.ceil,
    "trunc": math.trunc,
    "round": lambda x, digits=0: round(x, int(digits)),
    "mod": lambda a, b: a % b,
    "min": min,
    "max": max,
    "hypot": math.hypot,
    # Statistics
    "sum": lambda values: sum(_real_vec(values)),
    "prod": lambda values: math.prod(_real_vec(values)),
    "mean": _mean,
    "median": _median,
    "mode": _mode,
    "variance": lambda v: _variance(v, sample=False),
    "stdev": lambda v: math.sqrt(_variance(v, sample=False)),
    "variance_s": lambda v: _variance(v, sample=True),
    "stdev_s": lambda v: math.sqrt(_variance(v, sample=True)),
    "cov": _cov,
    "corr": _corr,
    # Linear algebra
    "dot": _dot,
    "cross": _cross,
    "norm": _norm,
    "matmul": _matmul,
    "transpose": _transpose,
    "trace": _trace,
    "det": _det,
    "inv": _inv,
    "identity": _identity,
    # Number theory — DSA
    "gcd": math.gcd,
    "lcm": math.lcm,
    "isprime": _isprime,
    "factor": _factor,
    "divisors": _divisors,
    "fib": _fib,
    "modpow": _modpow,
    "modinv": _modinv,
    "popcount": lambda n: bin(abs(_int(n))).count("1"),
    "bitlen": lambda n: abs(_int(n)).bit_length(),
    "digitsum": lambda n: sum(int(d) for d in str(abs(_int(n)))),
    "xor": _xor,
    # Machine learning
    "sigmoid": _sigmoid,
    "relu": _relu,
    "softmax": _softmax,
    # Calculus
    "deriv": _deriv,
    "integrate": _integrate,
    "sumseq": _sumseq,
    "prodseq": _prodseq,
    "roots": _roots,
    # Base conversion
    "hex": lambda x: hex(_int(x)),
    "bin": lambda x: bin(_int(x)),
    "oct": lambda x: oct(_int(x)),
}

CONSTANTS = {
    "pi": math.pi,
    "e": math.e,
    "tau": math.tau,
    "phi": (1 + math.sqrt(5)) / 2,
}

ALL_NAMES = set(FUNCTIONS) | set(CONSTANTS) | {"ans"}
EXPR_FUNCS = {"deriv", "integrate", "sumseq", "prodseq"}


# --------------------------------------------------------------------------
# Expression preprocessing
# --------------------------------------------------------------------------

UNICODE_REPLACEMENTS = {
    "×": "*",
    "÷": "/",
    "−": "-",
    "–": "-",
    "π": "pi",
    "τ": "tau",
    "φ": "phi",
}

# `<digits>%` -> percent of one; spaced `%` stays Python modulo.
PERCENT_RE = re.compile(r"(?<![\d.])(\d+(?:\.\d+)?)%")
# `n!` and `(...)!` -> factorial(); loop so nested forms expand too.
FACTORIAL_PAREN_RE = re.compile(r"\(([^()]*)\)!")
FACTORIAL_NUMBER_RE = re.compile(r"(?<![\d.e])(\d+(?:\.\d+)?)!")


def preprocess(raw: str) -> str:
    """Rewrite calculator syntax into Python syntax."""
    expr = raw.strip().rstrip("=").strip()
    for token, replacement in UNICODE_REPLACEMENTS.items():
        expr = expr.replace(token, replacement)
    # Superscripts: 3² -> 3**2
    expr = re.sub(r"(?<=[\d)])²", "**2", expr)
    expr = re.sub(r"(?<=[\d)])³", "**3", expr)
    # Caret power: 2^10 -> 2**10
    expr = expr.replace("^", "**")
    # Square root symbol: √9 -> sqrt(9)
    expr = re.sub(r"√\s*\(", "sqrt(", expr)
    expr = re.sub(r"√\s*([\d.]+)", r"sqrt(\1)", expr)
    # Percent: 50% -> (50/100)
    expr = PERCENT_RE.sub(r"(\1/100)", expr)
    # Factorial postfix: 5! -> factorial(5), (2+3)! -> factorial(2+3)
    for _ in range(10):
        expanded = FACTORIAL_PAREN_RE.sub(r"factorial(\1)", expr)
        expanded = FACTORIAL_NUMBER_RE.sub(r"factorial(\1)", expanded)
        if expanded == expr:
            break
        expr = expanded
    return expr


# --------------------------------------------------------------------------
# Safe evaluation
# --------------------------------------------------------------------------

ALLOWED_BINOPS = (
    ast.Add, ast.Sub, ast.Mult, ast.Div, ast.FloorDiv, ast.Mod, ast.Pow,
    ast.BitAnd, ast.BitOr, ast.BitXor, ast.LShift, ast.RShift,
)
ALLOWED_UNARY = (ast.USub, ast.UAdd, ast.Invert)


def validate(tree: ast.Expression, extra_names: set[str] = frozenset()) -> None:
    """Reject anything that is not plain arithmetic on whitelisted names."""
    allowed = ALL_NAMES | set(extra_names)

    def visit(node: ast.AST, string_ok: bool) -> None:
        if isinstance(node, ast.Constant):
            if isinstance(node.value, bool):
                raise CalcError("True/False are not numbers")
            if isinstance(node.value, (int, float, complex)):
                return
            if isinstance(node.value, str) and string_ok:
                return
            raise CalcError("only numbers are allowed")
        if isinstance(node, ast.Name):
            if node.id not in allowed:
                raise CalcError(f"unknown name: {node.id}")
            return
        if isinstance(node, (ast.List, ast.Tuple)):
            for element in node.elts:
                visit(element, False)
            return
        if isinstance(node, ast.BinOp):
            if not isinstance(node.op, ALLOWED_BINOPS):
                raise CalcError("operator not supported")
            visit(node.left, False)
            visit(node.right, False)
            return
        if isinstance(node, ast.UnaryOp):
            if not isinstance(node.op, ALLOWED_UNARY):
                raise CalcError("operator not supported")
            visit(node.operand, False)
            return
        if isinstance(node, ast.Call):
            if not isinstance(node.func, ast.Name) or node.func.id not in FUNCTIONS:
                raise CalcError("unknown function")
            if node.keywords:
                raise CalcError("keyword arguments are not supported")
            takes_expr = node.func.id in EXPR_FUNCS
            for index, arg in enumerate(node.args):
                visit(arg, string_ok=takes_expr and index == 0)
            return
        raise CalcError(f"syntax not supported: {type(node).__name__}")

    visit(tree.body, False)


def _compile_sub(expr: str):
    """Compile a string sub-expression for calculus functions.

    The variables `x` and `n` are bound to the same value when the
    compiled code runs. Trig is swapped to radians, because calculus
    with degrees is almost never what anyone wants.
    """
    source = preprocess(expr)
    source = re.sub(r"\b(sin|cos|tan)\(", r"\1r(", source)
    try:
        tree = ast.parse(source, mode="eval")
    except (SyntaxError, ValueError) as error:
        raise CalcError(f"could not parse “{clean(source)}”") from error
    validate(tree, extra_names={"x", "n"})
    namespace = dict(FUNCTIONS)
    namespace.update(CONSTANTS)
    namespace["ans"] = current_answer()
    return compile(tree, "<calc>", "eval"), namespace


def current_answer() -> int | float | complex:
    """The previous scalar result, kept across rofi invocations."""
    try:
        text = ANSWER_FILE.read_text(encoding="utf-8").strip()
    except OSError:
        return 0
    for cast in (int, float, complex):
        try:
            return cast(text)
        except ValueError:
            continue
    return 0


def evaluate(expr: str) -> object:
    """Turn calculator syntax into a value, safely."""
    source = preprocess(expr)
    if not source:
        raise CalcError("empty expression")
    try:
        tree = ast.parse(source, mode="eval")
    except (SyntaxError, ValueError) as error:
        raise CalcError(f"could not parse “{clean(source)}”") from error

    validate(tree)

    namespace = dict(FUNCTIONS)
    namespace.update(CONSTANTS)
    namespace["ans"] = current_answer()
    try:
        value = eval(  # noqa: S307 — AST-validated arithmetic only
            compile(tree, "<calc>", "eval"), SAFE_GLOBALS, namespace
        )
    except ZeroDivisionError as error:
        raise CalcError("division by zero") from error
    except OverflowError as error:
        raise CalcError("result too large") from error
    except ValueError as error:
        raise CalcError("math domain error — value outside a function's range") from error
    except TypeError as error:
        raise CalcError(
            "invalid arguments — check the usage in Scientific functions"
        ) from error
    if callable(value):
        raise CalcError("that is a function — give it a value, e.g. log(100)")
    return value


# --------------------------------------------------------------------------
# Result formatting
# --------------------------------------------------------------------------


def format_number(value: float) -> str:
    """Compact 12-significant-digit rendering of one float."""
    if float(value).is_integer() and abs(value) < 1e16:
        return str(int(value))
    return f"{value:.12g}"


def format_result(value: object) -> str:
    """Pretty, rofi-safe rendering of an evaluation result."""
    if isinstance(value, str):
        return value
    if isinstance(value, bool):
        return "True" if value else "False"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, float):
        if math.isnan(value):
            return "undefined"
        if math.isinf(value):
            return "∞" if value > 0 else "-∞"
        if abs(value) < 1e-15:  # sin(180), cos(90) … arrive as ~1e-16
            return "0"
        return format_number(value)
    if isinstance(value, complex):
        if value.imag == 0:
            return format_result(value.real)
        if value.real == 0:
            return f"{format_number(value.imag)}i"
        sign = "+" if value.imag > 0 else "-"
        return f"{format_number(value.real)} {sign} {format_number(abs(value.imag))}i"
    if isinstance(value, (list, tuple)):
        return "[" + ", ".join(format_result(v) for v in value) + "]"
    return str(value)


# --------------------------------------------------------------------------
# History and clipboard state
# --------------------------------------------------------------------------


def load_history() -> list[tuple[str, str]]:
    try:
        lines = HISTORY_FILE.read_text(encoding="utf-8").splitlines()
    except OSError:
        return []
    rows: list[tuple[str, str]] = []
    for line in lines:
        if "\x1f" not in line:
            continue
        expr, _, result = line.partition("\x1f")
        if expr and result:
            rows.append((expr, result))
    return rows


def save_history(expr: str, result: str) -> None:
    rows = [(e, r) for e, r in load_history() if e != expr]
    rows.insert(0, (expr, result))
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    HISTORY_FILE.write_text(
        "".join(f"{expr}\x1f{result}\n" for expr, result in rows[:HISTORY_LIMIT]),
        encoding="utf-8",
    )


def remember_answer(value: object) -> None:
    """`ans` keeps the last scalar result; lists and text are skipped."""
    if isinstance(value, bool) or not isinstance(value, (int, float, complex)):
        return
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    ANSWER_FILE.write_text(repr(value), encoding="utf-8")


def copy_to_clipboard(text: str) -> None:
    for command in (("wl-copy",), ("xclip", "-selection", "clipboard")):
        if shutil.which(command[0]):
            subprocess.run(
                command, input=text.encode(), stdout=DEVNULL, stderr=DEVNULL, check=False
            )
            return


# --------------------------------------------------------------------------
# Scientific reference data (label, function or None, description, example)
# Rows with function None are operators — selecting them runs the example.
# --------------------------------------------------------------------------

SCI_SECTIONS: list[tuple[str, list[tuple[str, str | None, str, str]]]] = [
    (
        "Logarithms",
        [
            ("log(x)", "log", "Natural log, like Python — same as ln", "log(e)"),
            ("ln(x)", "ln", "Natural logarithm (base e)", "ln(e)"),
            ("log10(x)", "log10", "Logarithm base 10", "log10(1000)"),
            ("log2(x)", "log2", "Logarithm base 2", "log2(256)"),
            ("logb(x, b)", "logb", "Logarithm in base b", "logb(8, 2)"),
        ],
    ),
    (
        "Statistics",
        [
            ("mean([x, …])", "mean", "Average of a list", "mean([2, 4, 6])"),
            ("median([x, …])", "median", "Middle value of the sorted list", "median([1, 3, 2])"),
            ("mode([x, …])", "mode", "Most frequent value", "mode([1, 2, 2, 3])"),
            ("variance([x])", "variance", "Population variance (NumPy-style)", "variance([2, 4, 6])"),
            ("stdev([x])", "stdev", "Population standard deviation", "stdev([2, 4, 6])"),
            ("variance_s([x])", "variance_s", "Sample variance, divides by n − 1", "variance_s([2, 4, 6])"),
            ("stdev_s([x])", "stdev_s", "Sample standard deviation", "stdev_s([2, 4, 6])"),
            ("cov([x], [y])", "cov", "Population covariance", "cov([1, 2, 3], [2, 4, 6])"),
            ("corr([x], [y])", "corr", "Pearson correlation coefficient", "corr([1, 2, 3], [2, 4, 6])"),
            ("sum([x, …])", "sum", "Sum of a list", "sum([1, 2, 3])"),
            ("prod([x, …])", "prod", "Product of a list", "prod([1, 2, 3, 4])"),
        ],
    ),
    (
        "Linear algebra",
        [
            ("dot([x], [y])", "dot", "Dot product of two vectors", "dot([1, 2], [3, 4])"),
            ("cross([x], [y])", "cross", "Cross product of 3D vectors", "cross([1, 0, 0], [0, 1, 0])"),
            ("norm([x, …])", "norm", "Length of a vector", "norm([3, 4])"),
            ("matmul(A, B)", "matmul", "Matrix product — B may be a plain vector", "matmul([[1, 2], [3, 4]], [[5, 6], [7, 8]])"),
            ("transpose(A)", "transpose", "Flip rows and columns", "transpose([[1, 2], [3, 4]])"),
            ("det(A)", "det", "Determinant of a square matrix", "det([[1, 2], [3, 4]])"),
            ("inv(A)", "inv", "Inverse of a square matrix", "inv([[2, 1], [1, 1]])"),
            ("trace(A)", "trace", "Sum of the diagonal", "trace([[1, 2], [3, 4]])"),
            ("identity(n)", "identity", "n × n identity matrix", "identity(3)"),
        ],
    ),
    (
        "Calculus",
        [
            ('deriv("f(x)", x)', "deriv", "Numerical derivative at x — trig in radians", 'deriv("x^2", 3)'),
            ('integrate("f(x)", a, b)', "integrate", "Definite integral (Simpson) — trig in radians", 'integrate("sin(x)", 0, pi)'),
            ("roots([a, …])", "roots", "Polynomial roots, highest degree first", "roots([1, -3, 2])"),
            ('sumseq("f(n)", a, b)', "sumseq", "Σ f(n) for n from a to b", 'sumseq("n^2", 1, 10)'),
            ('prodseq("f(n)", a, b)', "prodseq", "∏ f(n) for n from a to b", 'prodseq("n", 1, 5)'),
        ],
    ),
    (
        "Number theory — DSA",
        [
            ("isprime(n)", "isprime", "Primality test (Miller–Rabin)", "isprime(97)"),
            ("factor(n)", "factor", "Prime factorization", "factor(360)"),
            ("divisors(n)", "divisors", "All divisors of n", "divisors(12)"),
            ("fib(n)", "fib", "n-th Fibonacci number", "fib(10)"),
            ("modpow(b, e, m)", "modpow", "b^e mod m — modular exponentiation", "modpow(2, 100, 1000000007)"),
            ("modinv(a, m)", "modinv", "Modular inverse of a mod m", "modinv(3, 11)"),
            ("gcd(a, b)", "gcd", "Greatest common divisor", "gcd(84, 36)"),
            ("lcm(a, b)", "lcm", "Least common multiple", "lcm(4, 6)"),
        ],
    ),
    (
        "Bitwise and bases",
        [
            ("a & b", None, "Bitwise AND on integers", "6 & 3"),
            ("a | b", None, "Bitwise OR on integers", "6 | 3"),
            ("xor(a, b)", "xor", "Bitwise XOR — ^ means power here", "xor(6, 3)"),
            ("~a", None, "Bitwise NOT", "~5"),
            ("a << n, a >> n", None, "Bit shifts", "1 << 4"),
            ("popcount(n)", "popcount", "Number of 1 bits", "popcount(255)"),
            ("bitlen(n)", "bitlen", "Bits needed to hold |n|", "bitlen(255)"),
            ("digitsum(n)", "digitsum", "Sum of the decimal digits", "digitsum(1234)"),
            ("hex(n)", "hex", "Integer as hexadecimal", "hex(255)"),
            ("bin(n)", "bin", "Integer as binary", "bin(42)"),
            ("oct(n)", "oct", "Integer as octal", "oct(64)"),
        ],
    ),
    (
        "Machine learning",
        [
            ("sigmoid(x)", "sigmoid", "Logistic function 1/(1 + e⁻ˣ)", "sigmoid(0)"),
            ("relu(x)", "relu", "max(0, x) — ReLU activation", "relu(-2)"),
            ("softmax([x, …])", "softmax", "Probabilities that sum to 1", "softmax([2, 1])"),
            ("tanh(x)", "tanh", "Hyperbolic tangent activation", "tanh(1)"),
        ],
    ),
    (
        "Trigonometry — degrees",
        [
            ("sin(x)", "sin", "Sine of x degrees", "sin(45)"),
            ("cos(x)", "cos", "Cosine of x degrees", "cos(60)"),
            ("tan(x)", "tan", "Tangent of x degrees", "tan(45)"),
            ("asin(x)", "asin", "Inverse sine, result in degrees", "asin(0.5)"),
            ("acos(x)", "acos", "Inverse cosine, result in degrees", "acos(0.5)"),
            ("atan(x)", "atan", "Inverse tangent, result in degrees", "atan(1)"),
            ("atan2(y, x)", "atan2", "Angle of point (x, y) in degrees", "atan2(1, 1)"),
            ("deg(x)", "deg", "Radians to degrees", "deg(pi)"),
            ("rad(x)", "rad", "Degrees to radians", "rad(180)"),
        ],
    ),
    (
        "Trigonometry — radians",
        [
            ("sinr(x)", "sinr", "Sine of x radians", "sinr(pi/2)"),
            ("cosr(x)", "cosr", "Cosine of x radians", "cosr(pi)"),
            ("tanr(x)", "tanr", "Tangent of x radians", "tanr(pi/4)"),
        ],
    ),
    (
        "Hyperbolic",
        [
            ("sinh(x)", "sinh", "Hyperbolic sine", "sinh(1)"),
            ("cosh(x)", "cosh", "Hyperbolic cosine", "cosh(1)"),
            ("tanh(x)", "tanh", "Hyperbolic tangent", "tanh(1)"),
        ],
    ),
    (
        "Powers and roots",
        [
            ("sqrt(x)", "sqrt", "Square root — also √(x)", "sqrt(16)"),
            ("cbrt(x)", "cbrt", "Cube root", "cbrt(27)"),
            ("nthroot(x, n)", "nthroot", "n-th root of x", "nthroot(32, 5)"),
            ("pow(x, y)", "pow", "x to the power y — also x^y", "pow(2, 10)"),
            ("exp(x)", "exp", "e raised to x", "exp(2)"),
            ("abs(x)", "abs", "Absolute value", "abs(-7)"),
        ],
    ),
    (
        "Combinatorics",
        [
            ("factorial(n)", "factorial", "n factorial — also n!", "factorial(6)"),
            ("npr(n, k)", "npr", "Permutations nPk", "npr(10, 3)"),
            ("ncr(n, k)", "ncr", "Combinations nCk", "ncr(52, 5)"),
        ],
    ),
    (
        "Rounding and misc",
        [
            ("floor(x)", "floor", "Round down", "floor(2.7)"),
            ("ceil(x)", "ceil", "Round up", "ceil(2.1)"),
            ("round(x, n)", "round", "Round to n decimals", "round(pi, 2)"),
            ("trunc(x)", "trunc", "Drop the fraction", "trunc(2.9)"),
            ("mod(a, b)", "mod", "Remainder of a ÷ b — also a % b", "mod(17, 5)"),
            ("min(…)", "min", "Smallest of the arguments or a list", "min([3, 1, 2])"),
            ("max(…)", "max", "Largest of the arguments or a list", "max([3, 1, 2])"),
            ("hypot(a, b)", "hypot", "sqrt(a² + b²)", "hypot(3, 4)"),
        ],
    ),
]

CONSTANT_ROWS: list[tuple[str, str]] = [
    ("pi", "Circle constant π"),
    ("e", "Euler's number"),
    ("tau", "τ = 2π"),
    ("phi", "Golden ratio (1 + √5)/2"),
]


# --------------------------------------------------------------------------
# Rofi output
# --------------------------------------------------------------------------


def emit(
    text: str,
    info: str | None = None,
    icon: str | None = None,
    active: bool = False,
    nonselectable: bool = False,
) -> None:
    """Print one rofi script-mode entry."""
    parts = [clean(text)]
    if icon:
        parts.append(f"icon\x1f{icon}")
    if active:
        parts.append("active\x1ftrue")
    if nonselectable:
        parts.append("nonselectable\x1ftrue")
    if info is not None:
        parts.append(f"info\x1f{clean(info)}")
    sys.stdout.write("\0".join(parts) + "\n")


def header(prompt: str, message: str) -> None:
    sys.stdout.write(f"\0prompt\x1f{clean(prompt)}\n")
    sys.stdout.write(f"\0message\x1f{clean(message)}\n")


def print_root() -> None:
    header(
        "Calculator",
        "Type an expression, press Enter · answer is copied to the clipboard · "
        "trig in degrees · log = ln · ans = last result",
    )
    emit("Scientific functions", info="sci", icon="accessories-calculator-symbolic")
    emit("Constants", info="const", icon="x-office-spreadsheet")
    emit("History", info="hist", icon="document-open-recent")


def print_result(expr: str, result: str) -> None:
    header("Calculator", f"{expr} = {result}  ·  copied to clipboard · Esc to close")
    emit("Copy result again", info=f"copy:{result}", icon="edit-copy")
    emit("Scientific functions", info="sci", icon="accessories-calculator-symbolic")
    emit("Constants", info="const", icon="x-office-spreadsheet")
    emit("History", info="hist", icon="document-open-recent")


def print_error(expr: str, error: str) -> None:
    header("Calculator", f"Could not evaluate “{expr}” — {error}")
    emit("Try again", info="back")
    emit("Scientific functions", info="sci", icon="accessories-calculator-symbolic")
    emit("History", info="hist", icon="document-open-recent")


def print_scientific(message: str | None = None) -> None:
    header(
        "Scientific",
        message
        or "Select a function for usage · type an expression to evaluate · lists like [1, 2, 3] work",
    )
    for section, rows in SCI_SECTIONS:
        emit(section, active=True, nonselectable=True)
        for label, name, description, example in rows:
            info = f"doc:{name}" if name else f"calc:{example}"
            emit(f"{label:<20}{description}", info=info)


def print_constants(message: str | None = None) -> None:
    header(
        "Constants",
        message
        or "Select to evaluate · type an expression to compute",
    )
    rows: list[tuple[str, str, str]] = [("ans", format_result(current_answer()), "Last result")]
    rows += [(name, format_result(CONSTANTS[name]), description) for name, description in CONSTANT_ROWS]
    for name, value, description in rows:
        emit(f"{name:<8}{value:<22}{description}", info=f"calc:{name}")


def print_history(message: str | None = None) -> None:
    rows = load_history()
    header(
        "History",
        message or "Select to recompute · type an expression to evaluate",
    )
    if not rows:
        emit("Nothing here yet — type an expression", active=True, nonselectable=True)
    for expr, result in rows:
        emit(f"{expr} = {result}", info=f"calc:{expr}")
    if rows:
        emit("Clear history", info="clear")


# --------------------------------------------------------------------------
# Actions
# --------------------------------------------------------------------------


def show_result(expr: str) -> None:
    """Evaluate an expression and print the result view."""
    if not expr.strip():
        print_root()
        return
    try:
        value = evaluate(expr)
    except CalcError as error:
        print_error(expr, str(error))
        return
    result = format_result(value)
    save_history(expr, result)
    remember_answer(value)
    # A calculator should leave the answer on the clipboard, not require a
    # second Enter on a "Copy" row.
    copy_to_clipboard(result)
    print_result(expr, result)


def show_function_doc(name: str) -> None:
    """Show usage and a live example for one scientific function."""
    for _section, rows in SCI_SECTIONS:
        for label, function, description, example in rows:
            if function != name:
                continue
            message = f"{label} — {description}"
            try:
                message += f" · example: {example} = {format_result(evaluate(example))}"
            except CalcError:
                pass
            print_scientific(message)
            return
    print_scientific()


def dispatch(info: str, _arg: str) -> None:
    """Handle a selected entry; ROFI_INFO carries the action."""
    if info.startswith("copy:"):
        copy_to_clipboard(info[len("copy:"):])
        return  # no output: rofi closes
    if info.startswith("calc:"):
        show_result(info[len("calc:"):])
        return
    if info.startswith("doc:"):
        show_function_doc(info[len("doc:"):])
        return
    if info == "sci":
        print_scientific()
    elif info == "const":
        print_constants()
    elif info == "hist":
        print_history()
    elif info == "clear":
        HISTORY_FILE.unlink(missing_ok=True)
        print_history("History cleared")
    else:
        print_root()


def main() -> None:
    args = sys.argv[1:]

    if args and args[0] == "--eval":
        expression = " ".join(args[1:]).strip()
        if not expression:
            sys.exit("usage: calc.py --eval EXPRESSION")
        try:
            print(format_result(evaluate(expression)))
        except CalcError as error:
            sys.exit(str(error))
        return

    retv = os.environ.get("ROFI_RETV", "0")
    arg = args[0] if args else ""

    if retv == "2":  # custom typed text
        show_result(arg)
    elif retv == "1":  # selected entry
        dispatch(os.environ.get("ROFI_INFO", ""), arg)
    else:
        print_root()


if __name__ == "__main__":
    main()
