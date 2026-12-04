import os, struct, hashlib, zipfile

orig_apk = "/working_dir/c_587b768848bb77d2/user_uploaded_files/ttl=63d/user_uploaded/sgs-android-test.apk"
pck_path = "/tmp/apk/assets/assets.sparsepck"

with zipfile.ZipFile(orig_apk, "r") as z:
    pck = z.read("assets/assets.sparsepck")

pos = 104
file_count = struct.unpack("<I", pck[pos:pos+4])[0]
pos += 4

entries = []
for _ in range(file_count):
    plen = struct.unpack("<I", pck[pos:pos+4])[0]
    pos += 4
    path_bytes = pck[pos:pos+plen]
    pos += plen
    ofs, size = struct.unpack("<QQ", pck[pos:pos+16])
    pos += 16
    md5 = pck[pos:pos+16]
    pos += 16
    eflags = struct.unpack("<I", pck[pos:pos+4])[0]
    pos += 4
    entries.append((path_bytes, ofs, size, md5, eflags))

assert pos == len(pck), f"pos {pos} != len(pck) {len(pck)}"

out = bytearray(pck[:108])
updated = 0
for path_bytes, ofs, size, md5, eflags in entries:
    rel_path = path_bytes.rstrip(b"\x00").decode("utf-8")
    if rel_path.startswith("res://"):
        rel_path = rel_path[6:]
    disk_path = os.path.join("/tmp/apk/assets", rel_path)
    if os.path.exists(disk_path):
        with open(disk_path, "rb") as df:
            dbytes = df.read()
        new_size = len(dbytes)
        new_md5 = hashlib.md5(dbytes).digest()
        if new_size != size or new_md5 != md5:
            print(f"  Updated sparsepck entry: {rel_path} (size {size} -> {new_size})")
            size = new_size
            md5 = new_md5
            updated += 1
    out += struct.pack("<I", len(path_bytes)) + path_bytes
    out += struct.pack("<QQ", ofs, size) + md5 + struct.pack("<I", eflags)

with open(pck_path, "wb") as f:
    f.write(out)
print(f"Rebuilt assets.sparsepck ({len(out)} bytes, {updated} entries updated)")
