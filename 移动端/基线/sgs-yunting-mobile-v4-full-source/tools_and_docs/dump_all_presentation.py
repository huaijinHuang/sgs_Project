import os, glob, struct
from decompile_gdc import decompile_gdc, TOKENS, TOKEN_STR

def format_literal(val):
    if val is None:
        return "None"
    if isinstance(val, bool):
        return "True" if val else "False"
    if isinstance(val, (int, float)):
        return repr(val)
    if isinstance(val, tuple) and len(val) == 2:
        vtype, s = val
        if vtype == 21:
            return f"&{repr(s)}"
        elif vtype == 22:
            return f"^{repr(s)}"
    if isinstance(val, str):
        return repr(val)
    raise ValueError(f"Unknown literal {val!r}")

def gdc_to_source(path):
    ids, consts, lc, tc, rem = decompile_gdc(path)
    line_map = dict(struct.unpack("<II", rem[i*8:i*8+8]) for i in range(lc))
    col_map = dict(struct.unpack("<II", rem[lc*8+i*8:lc*8+i*8+8]) for i in range(lc))
    tok_pos = lc * 16
    lines = []
    cur_tokens = []
    cur_indent = 0
    for i in range(tc):
        if i in col_map:
            if cur_tokens:
                lines.append("\t" * cur_indent + " ".join(cur_tokens))
                cur_tokens = []
            cur_indent = max(0, col_map[i] - 1)
        w0, line = struct.unpack("<II", rem[tok_pos + i*8 : tok_pos + i*8 + 8])
        t = w0 & 0x7F
        arg = w0 >> 8
        tname = TOKENS[t]
        if tname == "IDENTIFIER":
            cur_tokens.append(ids[arg])
        elif tname == "LITERAL":
            cur_tokens.append(format_literal(consts[arg]))
        elif tname == "ANNOTATION":
            cur_tokens.append(ids[arg])
        else:
            cur_tokens.append(TOKEN_STR[tname])
    if cur_tokens:
        lines.append("\t" * cur_indent + " ".join(cur_tokens))
    return "\n".join(lines) + "\n"

if __name__ == "__main__":
    os.makedirs("/tmp/decompiled_ui", exist_ok=True)
    base = "/tmp/apk/assets/src/presentation"
    for root, dirs, files in os.walk(base):
        for fn in sorted(files):
            if fn.endswith(".gdc"):
                full = os.path.join(root, fn)
                rel = os.path.relpath(full, base)
                out_gd = os.path.join("/tmp/decompiled_ui", rel[:-4] + ".gd")
                os.makedirs(os.path.dirname(out_gd), exist_ok=True)
                src = gdc_to_source(full)
                with open(out_gd, "w", encoding="utf-8") as f:
                    f.write(src)
                print(f"Decompiled {rel} -> {len(src.splitlines())} lines")
