import ctypes, struct

libzstd = ctypes.CDLL("libzstd.so.1")
libzstd.ZSTD_decompress.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t]
libzstd.ZSTD_decompress.restype = ctypes.c_size_t

TOKENS = [
    "EMPTY", "ANNOTATION", "IDENTIFIER", "LITERAL",
    "LESS", "LESS_EQUAL", "GREATER", "GREATER_EQUAL", "EQUAL_EQUAL", "BANG_EQUAL",
    "AND", "OR", "NOT", "AMPERSAND_AMPERSAND", "PIPE_PIPE", "BANG",
    "AMPERSAND", "PIPE", "CARET", "TILDE", "LESS_LESS", "GREATER_GREATER",
    "PLUS", "MINUS", "STAR", "STAR_STAR", "SLASH", "PERCENT",
    "ASSIGN", "PLUS_ASSIGN", "MINUS_ASSIGN", "STAR_ASSIGN", "STAR_STAR_ASSIGN",
    "SLASH_ASSIGN", "PERCENT_ASSIGN", "LESS_LESS_ASSIGN", "GREATER_GREATER_ASSIGN",
    "AMPERSAND_ASSIGN", "PIPE_ASSIGN", "CARET_ASSIGN",
    "IF", "ELIF", "ELSE", "FOR", "WHILE", "BREAK", "CONTINUE", "PASS", "RETURN", "MATCH", "WHEN",
    "AS", "ASSERT", "AWAIT", "BREAKPOINT", "CLASS", "CLASS_NAME", "CONST", "ENUM", "EXTENDS",
    "FUNC", "IN", "IS", "NAMESPACE", "PRELOAD", "SELF", "SIGNAL", "STATIC", "SUPER", "TRAIT",
    "VAR", "VOID", "YIELD",
    "BRACKET_OPEN", "BRACKET_CLOSE", "BRACE_OPEN", "BRACE_CLOSE", "PARENTHESIS_OPEN", "PARENTHESIS_CLOSE",
    "COMMA", "SEMICOLON", "PERIOD", "PERIOD_PERIOD", "PERIOD_PERIOD_PERIOD", "COLON", "DOLLAR",
    "FORWARD_ARROW", "UNDERSCORE",
    "Contextual88", "Contextual89", "Contextual90",
    "CONST_PI", "CONST_TAU", "CONST_INF", "CONST_NAN",
    "VCS_CONFLICT_MARKER", "BACKTICK", "QUESTION_MARK",
    "ERROR", "EOF", "NEWLINE", "INDENT", "DEDENT"
]

TOKEN_STR = {
    "LESS": "<", "LESS_EQUAL": "<=", "GREATER": ">", "GREATER_EQUAL": ">=",
    "EQUAL_EQUAL": "==", "BANG_EQUAL": "!=", "AND": "and", "OR": "or", "NOT": "not",
    "AMPERSAND_AMPERSAND": "&&", "PIPE_PIPE": "||", "BANG": "!",
    "AMPERSAND": "&", "PIPE": "|", "CARET": "^", "TILDE": "~",
    "LESS_LESS": "<<", "GREATER_GREATER": ">>",
    "PLUS": "+", "MINUS": "-", "STAR": "*", "STAR_STAR": "**", "SLASH": "/", "PERCENT": "%",
    "ASSIGN": "=", "PLUS_ASSIGN": "+=", "MINUS_ASSIGN": "-=", "STAR_ASSIGN": "*=",
    "STAR_STAR_ASSIGN": "**=", "SLASH_ASSIGN": "/=", "PERCENT_ASSIGN": "%=",
    "LESS_LESS_ASSIGN": "<<=", "GREATER_GREATER_ASSIGN": ">>=",
    "AMPERSAND_ASSIGN": "&=", "PIPE_ASSIGN": "|=", "CARET_ASSIGN": "^=",
    "IF": "if", "ELIF": "elif", "ELSE": "else", "FOR": "for", "WHILE": "while",
    "BREAK": "break", "CONTINUE": "continue", "PASS": "pass", "RETURN": "return",
    "MATCH": "match", "WHEN": "when", "AS": "as", "ASSERT": "assert", "AWAIT": "await",
    "BREAKPOINT": "breakpoint", "CLASS": "class", "CLASS_NAME": "class_name",
    "CONST": "const", "ENUM": "enum", "EXTENDS": "extends", "FUNC": "func",
    "IN": "in", "IS": "is", "NAMESPACE": "namespace", "PRELOAD": "preload",
    "SELF": "self", "SIGNAL": "signal", "STATIC": "static", "SUPER": "super",
    "TRAIT": "trait", "VAR": "var", "VOID": "void", "YIELD": "yield",
    "BRACKET_OPEN": "[", "BRACKET_CLOSE": "]", "BRACE_OPEN": "{", "BRACE_CLOSE": "}",
    "PARENTHESIS_OPEN": "(", "PARENTHESIS_CLOSE": ")", "COMMA": ",", "SEMICOLON": ";",
    "PERIOD": ".", "PERIOD_PERIOD": "..", "PERIOD_PERIOD_PERIOD": "...",
    "COLON": ":", "DOLLAR": "$", "FORWARD_ARROW": "->", "UNDERSCORE": "_",
    "CONST_PI": "PI", "CONST_TAU": "TAU", "CONST_INF": "INF", "CONST_NAN": "NAN",
    "QUESTION_MARK": "?",
}

def decode_variant(buf, pos):
    t = struct.unpack("<I", buf[pos:pos+4])[0]
    pos += 4
    vtype = t & 0xFF
    is_64 = bool(t & (1 << 16))
    if vtype == 0:
        return None, pos
    elif vtype == 1:
        v = struct.unpack("<I", buf[pos:pos+4])[0]
        return bool(v), pos + 4
    elif vtype == 2:
        if is_64:
            v = struct.unpack("<q", buf[pos:pos+8])[0]
            return v, pos + 8
        else:
            v = struct.unpack("<i", buf[pos:pos+4])[0]
            return v, pos + 4
    elif vtype == 3:
        if is_64:
            v = struct.unpack("<d", buf[pos:pos+8])[0]
            return v, pos + 8
        else:
            v = struct.unpack("<f", buf[pos:pos+4])[0]
            return round(v, 6), pos + 4
    elif vtype in (4, 21, 22):
        slen = struct.unpack("<I", buf[pos:pos+4])[0]
        pos += 4
        s = buf[pos:pos+slen].decode("utf-8")
        pad = (4 - (slen % 4)) % 4
        pos += slen + pad
        if vtype == 4:
            return s, pos
        return (vtype, s), pos
    else:
        raise ValueError(f"Unknown variant type {vtype}")

def decompile_gdc(path):
    with open(path, "rb") as f:
        raw = f.read()
    ver, decomp_size = struct.unpack("<II", raw[4:12])
    out = ctypes.create_string_buffer(decomp_size)
    res = libzstd.ZSTD_decompress(out, decomp_size, raw[12:], len(raw) - 12)
    body = out.raw[:res]
    id_count, const_count, lc, tc = struct.unpack("<4I", body[:16])
    pos = 16
    ids = []
    for _ in range(id_count):
        l = struct.unpack("<I", body[pos:pos+4])[0]
        pos += 4
        s = bytes(b ^ 0xB6 for b in body[pos:pos+l*4]).decode("utf-32-le").rstrip("\x00")
        pos += l*4
        ids.append(s)
    consts = []
    for _ in range(const_count):
        v, pos = decode_variant(body, pos)
        consts.append(v)
    rem = body[pos:]
    return ids, consts, lc, tc, rem
