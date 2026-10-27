import ctypes, struct, ast
from decompile_gdc import TOKENS, TOKEN_STR

libzstd = ctypes.CDLL("libzstd.so.1")
libzstd.ZSTD_compress.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int]
libzstd.ZSTD_compress.restype = ctypes.c_size_t
libzstd.ZSTD_compressBound.argtypes = [ctypes.c_size_t]
libzstd.ZSTD_compressBound.restype = ctypes.c_size_t

STR_TO_TOK = {v: TOKENS.index(k) for k, v in TOKEN_STR.items()}

def encode_variant(val):
    if val is None:
        return struct.pack("<I", 0)
    elif isinstance(val, bool):
        return struct.pack("<II", 1, 1 if val else 0)
    elif isinstance(val, int):
        if -2147483648 <= val <= 2147483647:
            return struct.pack("<Ii", 2, val)
        else:
            return struct.pack("<Iq", 2 | (1 << 16), val)
    elif isinstance(val, float):
        # Check if float32 is exact enough, otherwise float64
        f32 = struct.unpack("<f", struct.pack("<f", val))[0]
        if f32 == val:
            return struct.pack("<If", 3, val)
        else:
            return struct.pack("<Id", 3 | (1 << 16), val)
    elif isinstance(val, tuple) and len(val) == 2 and val[0] in (21, 22):
        vtype, s = val
        b = s.encode("utf-8")
        pad = (4 - (len(b) % 4)) % 4
        return struct.pack("<II", vtype, len(b)) + b + (b"\x00" * pad)
    elif isinstance(val, str):
        b = val.encode("utf-8")
        pad = (4 - (len(b) % 4)) % 4
        return struct.pack("<II", 4, len(b)) + b + (b"\x00" * pad)
    else:
        raise ValueError(f"Unsupported variant: {val!r}")

def tokenize_line(line_str):
    # Our decompiled format has space-separated tokens, except string literals which may contain spaces!
    tokens = []
    i = 0
    n = len(line_str)
    while i < n:
        while i < n and line_str[i] == " ":
            i += 1
        if i >= n:
            break
        ch = line_str[i]
        if ch in ("'", '"') or (ch in ("&", "^") and i + 1 < n and line_str[i+1] in ("'", '"')):
            prefix = ""
            if ch in ("&", "^"):
                prefix = ch
                i += 1
            quote = line_str[i]
            start = i
            i += 1
            while i < n:
                if line_str[i] == "\\":
                    i += 2
                elif line_str[i] == quote:
                    i += 1
                    break
                else:
                    i += 1
            lit_str = line_str[start:i]
            s_val = ast.literal_eval(lit_str)
            if prefix == "&":
                tokens.append(("LITERAL", (21, s_val)))
            elif prefix == "^":
                tokens.append(("LITERAL", (22, s_val)))
            else:
                tokens.append(("LITERAL", s_val))
        else:
            start = i
            while i < n and line_str[i] != " ":
                i += 1
            word = line_str[start:i]
            if word == "None":
                tokens.append(("LITERAL", None))
            elif word == "True":
                tokens.append(("LITERAL", True))
            elif word == "False":
                tokens.append(("LITERAL", False))
            elif word.startswith("@"):
                tokens.append(("ANNOTATION", word))
            elif word in STR_TO_TOK:
                tokens.append(("TOKEN", STR_TO_TOK[word]))
            else:
                # Check if number literal
                is_num = False
                if word[0].isdigit() or (word[0] == "-" and len(word) > 1 and word[1].isdigit()):
                    try:
                        if "." in word or "e" in word or "E" in word:
                            tokens.append(("LITERAL", float(word)))
                        elif word.startswith("0x") or word.startswith("0X"):
                            tokens.append(("LITERAL", int(word, 16)))
                        else:
                            tokens.append(("LITERAL", int(word)))
                        is_num = True
                    except ValueError:
                        pass
                if not is_num:
                    tokens.append(("IDENTIFIER", word))
    return tokens

def compile_gd_to_gdc(gd_source):
    ids = []
    id_map = {}
    consts = []
    const_map = {}
    line_map = []
    col_map = []
    tok_stream = []

    def get_id(name):
        if name not in id_map:
            id_map[name] = len(ids)
            ids.append(name)
        return id_map[name]

    def get_const(val):
        key = (type(val), val)
        if key not in const_map:
            const_map[key] = len(consts)
            consts.append(val)
        return const_map[key]

    lines = gd_source.splitlines()
    line_num = 0
    for raw_line in lines:
        if not raw_line.strip():
            continue
        line_num += 1
        indent = 0
        while indent < len(raw_line) and raw_line[indent] == "\t":
            indent += 1
        content = raw_line[indent:]
        ltoks = tokenize_line(content)
        if not ltoks:
            continue
        first_tok_idx = len(tok_stream)
        if first_tok_idx > 0 or line_num > 1:
            line_map.append((first_tok_idx, line_num))
            col_map.append((first_tok_idx, indent + 1))
        for kind, val in ltoks:
            if kind == "IDENTIFIER":
                idx = get_id(val)
                w0 = 2 | 0x80 | (idx << 8)
            elif kind == "ANNOTATION":
                idx = get_id(val)
                w0 = 1 | 0x80 | (idx << 8)
            elif kind == "LITERAL":
                idx = get_const(val)
                w0 = 3 | 0x80 | (idx << 8)
            elif kind == "TOKEN":
                w0 = val | 0x80
            tok_stream.append((w0, line_num))

    body = bytearray()
    body += struct.pack("<4I", len(ids), len(consts), len(line_map), len(tok_stream))
    for s in ids:
        u32 = s.encode("utf-32-le")
        xored = bytes(b ^ 0xB6 for b in u32)
        body += struct.pack("<I", len(u32) // 4) + xored
    for c in consts:
        body += encode_variant(c)
    for tidx, lnum in line_map:
        body += struct.pack("<II", tidx, lnum)
    for tidx, cnum in col_map:
        body += struct.pack("<II", tidx, cnum)
    for w0, lnum in tok_stream:
        body += struct.pack("<II", w0, lnum)

    bound = libzstd.ZSTD_compressBound(len(body))
    cbuf = ctypes.create_string_buffer(bound)
    csize = libzstd.ZSTD_compress(cbuf, bound, bytes(body), len(body), 3)
    out = b"GDSC" + struct.pack("<II", 101, len(body)) + cbuf.raw[:csize]
    return out
