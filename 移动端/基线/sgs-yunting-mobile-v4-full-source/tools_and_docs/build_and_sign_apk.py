import os, sys, struct, hashlib, base64, zipfile, datetime
from cryptography import x509
from cryptography.x509.oid import NameOID
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives.serialization import pkcs7

orig_apk = '/working_dir/c_587b768848bb77d2/user_uploaded_files/ttl=63d/user_uploaded/sgs-android-test.apk'
out_apk = '/working_dir/c_587b768848bb77d2/artifacts/file_generation/ttl=63d/output/sgs-android-mobile-optimized.apk'

def compute_apk_v2_digest(before_sig, cd_bytes, eocd_bytes):
    # Modify EOCD cd_offset (at eocd_bytes[16:20]) to point to len(before_sig)
    eocd_mod = bytearray(eocd_bytes)
    struct.pack_into('<I', eocd_mod, 16, len(before_sig))
    chunk_digests = []
    CHUNK_SIZE = 1024 * 1024
    for section in (before_sig, cd_bytes, bytes(eocd_mod)):
        pos = 0
        n = len(section)
        while pos < n:
            chunk = section[pos : min(pos + CHUNK_SIZE, n)]
            h = hashlib.sha256()
            h.update(b'\xa5')
            h.update(struct.pack('<I', len(chunk)))
            h.update(chunk)
            chunk_digests.append(h.digest())
            pos += CHUNK_SIZE
    top = hashlib.sha256()
    top.update(b'\x5a')
    top.update(struct.pack('<I', len(chunk_digests)))
    for d in chunk_digests:
        top.update(d)
    return top.digest()

# Step 0: Verify our compute_apk_v2_digest against original APK!
with open(orig_apk, 'rb') as f:
    orig_data = f.read()
eocd_pos = orig_data.rfind(b'PK\x05\x06')
cd_size, cd_offset = struct.unpack('<II', orig_data[eocd_pos+12:eocd_pos+20])
sig_block_size = struct.unpack('<Q', orig_data[cd_offset-24:cd_offset-16])[0]
sig_block_start = cd_offset - 8 - sig_block_size
test_digest = compute_apk_v2_digest(orig_data[:sig_block_start], orig_data[cd_offset:eocd_pos], orig_data[eocd_pos:])
print("Original APK Merkle digest:", test_digest.hex())
assert test_digest.hex() == '1be3d367517d2ce85d40e3d2908a7a32db58fc094df10b9545b980c3d1e48ecf', "Merkle digest mismatch!"
print("Verified 100% exact APK Signature Scheme v2/v3 Merkle digest algorithm!")

# Step 1: Generate RSA-2048 signing key and certificate matching Android Debug cert
priv_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
subject = issuer = x509.Name([
    x509.NameAttribute(NameOID.COUNTRY_NAME, "US"),
    x509.NameAttribute(NameOID.ORGANIZATION_NAME, "Android"),
    x509.NameAttribute(NameOID.COMMON_NAME, "Android Debug"),
])
cert = (
    x509.CertificateBuilder()
    .subject_name(subject)
    .issuer_name(issuer)
    .public_key(priv_key.public_key())
    .serial_number(1)
    .not_valid_before(datetime.datetime(2024, 1, 1, tzinfo=datetime.timezone.utc))
    .not_valid_after(datetime.datetime(2054, 1, 1, tzinfo=datetime.timezone.utc))
    .sign(priv_key, hashes.SHA256())
)
cert_der = cert.public_bytes(serialization.Encoding.DER)
spki_der = priv_key.public_key().public_bytes(
    serialization.Encoding.DER,
    serialization.PublicFormat.SubjectPublicKeyInfo
)

# Step 2: Read original APK entry order and compression modes, and build v1 META-INF files
with zipfile.ZipFile(orig_apk, 'r') as zin:
    orig_infos = zin.infolist()

def wrap_70(header_line):
    b = header_line.encode('utf-8')
    if len(b) <= 70:
        return b + b'\r\n'
    out = b[:70] + b'\r\n'
    pos = 70
    while pos < len(b):
        out += b' ' + b[pos:pos+69] + b'\r\n'
        pos += 69
    return out

manifest_chunks = [b'Manifest-Version: 1.0\r\n\r\n']
sf_entries = []

# Collect all non-META-INF files in alphabetical order for MANIFEST.MF (matching original)
non_meta_names = sorted([info.filename for info in orig_infos if not info.filename.startswith('META-INF/')])
for name in non_meta_names:
    disk_file = os.path.join('/tmp/apk', name)
    with open(disk_file, 'rb') as f:
        content = f.read()
    digest_b64 = base64.b64encode(hashlib.sha256(content).digest()).decode('ascii')
    entry_bytes = wrap_70(f"Name: {name}") + f"SHA-256-Digest: {digest_b64}\r\n\r\n".encode('utf-8')
    manifest_chunks.append(entry_bytes)
    sf_digest_b64 = base64.b64encode(hashlib.sha256(entry_bytes).digest()).decode('ascii')
    sf_entry_bytes = wrap_70(f"Name: {name}") + f"SHA-256-Digest: {sf_digest_b64}\r\n\r\n".encode('utf-8')
    sf_entries.append(sf_entry_bytes)

manifest_bytes = b''.join(manifest_chunks)
manifest_digest_b64 = base64.b64encode(hashlib.sha256(manifest_bytes).digest()).decode('ascii')
sf_header = (
    b"Signature-Version: 1.0\r\n"
    b"Created-By: 1.0 (Android)\r\n"
    + f"SHA-256-Digest-Manifest: {manifest_digest_b64}\r\n".encode('utf-8')
    + b"X-Android-APK-Signed: 2, 3\r\n\r\n"
)
sf_bytes = sf_header + b''.join(sf_entries)

rsa_bytes = (
    pkcs7.PKCS7SignatureBuilder()
    .set_data(sf_bytes)
    .add_signer(cert, priv_key, hashes.SHA256())
    .sign(serialization.Encoding.DER, [pkcs7.PKCS7Options.DetachedSignature, pkcs7.PKCS7Options.Binary])
)

os.makedirs('/tmp/apk/META-INF', exist_ok=True)
with open('/tmp/apk/META-INF/MANIFEST.MF', 'wb') as f:
    f.write(manifest_bytes)
with open('/tmp/apk/META-INF/ANDROIDD.SF', 'wb') as f:
    f.write(sf_bytes)
with open('/tmp/apk/META-INF/ANDROIDD.RSA', 'wb') as f:
    f.write(rsa_bytes)

# Step 3: Write ZIP with proper alignment (4096-byte alignment for uncompressed .so, 4-byte alignment for other uncompressed entries)
import zlib

local_Part = bytearray()
cd_Part = bytearray()
num_entries = 0

for info in orig_infos:
    name = info.filename
    name_bytes = name.encode('utf-8')
    disk_file = os.path.join('/tmp/apk', name)
    with open(disk_file, 'rb') as f:
        raw_data = f.read()
    crc = zlib.crc32(raw_data) & 0xffffffff
    uncomp_size = len(raw_data)
    ctype = info.compress_type

    if ctype == zipfile.ZIP_STORED:
        comp_data = raw_data
        comp_size = uncomp_size
        # Calculate alignment padding in extra field so data starts at aligned offset
        align = 4096 if name.endswith('.so') else 4
        header_end = len(local_Part) + 30 + len(name_bytes)
        pad_len = (align - (header_end % align)) % align
        extra = b'\x00' * pad_len
    else:
        comp_obj = zlib.compressobj(6, zlib.DEFLATED, -15)
        comp_data = comp_obj.compress(raw_data) + comp_obj.flush()
        comp_size = len(comp_data)
        extra = b''

    local_header_offset = len(local_Part)
    # Local file header (PK\x03\x04)
    version_needed = 20 if ctype == zipfile.ZIP_DEFLATED else 10
    flags = 0
    dos_time = 0x62c0
    dos_date = 0x5d57
    local_header = struct.pack(
        '<4sHHHHHIIIHH',
        b'PK\x03\x04',
        version_needed,
        flags,
        ctype,
        dos_time,
        dos_date,
        crc,
        comp_size,
        uncomp_size,
        len(name_bytes),
        len(extra)
    )
    local_Part += local_header + name_bytes + extra + comp_data

    # Central directory header (PK\x01\x02)
    cd_header = struct.pack(
        '<4sHHHHHHIIIHHHHHII',
        b'PK\x01\x02',
        20,
        version_needed,
        flags,
        ctype,
        dos_time,
        dos_date,
        crc,
        comp_size,
        uncomp_size,
        len(name_bytes),
        0, # cd extra len
        0, # comment len
        0, # disk start
        0, # internal attr
        0, # external attr
        local_header_offset
    )
    cd_Part += cd_header + name_bytes
    num_entries += 1

# Pad local_Part to 4096-byte multiple if needed before APK Sig Block?
# Wait: APK Sig Block itself is padded via 0x42726577 so that Central Directory starts at 4096-byte alignment!
eocd_Part = struct.pack(
    '<4sHHHHIIH',
    b'PK\x05\x06',
    0, 0,
    num_entries,
    num_entries,
    len(cd_Part),
    len(local_Part),
    0
)

# Step 4: Build APK Signature Scheme v2 (0x7109871a) and v3 (0xf05368c0) blocks!
merkle_digest = compute_apk_v2_digest(bytes(local_Part), bytes(cd_Part), bytes(eocd_Part))

def lp_bytes(b):
    return struct.pack('<I', len(b)) + b

# Digest entry for alg 0x0103 (RSASSA-PKCS1-v1_5 with SHA2-256)
digest_entry = lp_bytes(struct.pack('<I', 0x0103) + lp_bytes(merkle_digest))
digests_seq = lp_bytes(digest_entry)
certs_seq = lp_bytes(lp_bytes(cert_der))

# v2 signed_data:
# additional_attributes: STRIPLING_PROTECTION_ATTR_ID (0xbeef000d) = 3
v2_attr = lp_bytes(struct.pack('<II', 0xbeef000d, 3))
v2_attrs_seq = lp_bytes(v2_attr)
v2_signed_data = digests_seq + certs_seq + v2_attrs_seq + struct.pack('<I', 0)

v2_sig_bytes = priv_key.sign(v2_signed_data, padding.PKCS1v15(), hashes.SHA256())
v2_sig_entry = lp_bytes(struct.pack('<I', 0x0103) + lp_bytes(v2_sig_bytes))
v2_sigs_seq = lp_bytes(v2_sig_entry)
v2_signer = lp_bytes(v2_signed_data) + v2_sigs_seq + lp_bytes(spki_der)
v2_block_val = lp_bytes(lp_bytes(v2_signer))

# v3 signed_data:
v3_signed_data = digests_seq + certs_seq + struct.pack('<II', 24, 0x7fffffff) + struct.pack('<I', 0)
v3_sig_bytes = priv_key.sign(v3_signed_data, padding.PKCS1v15(), hashes.SHA256())
v3_sig_entry = lp_bytes(struct.pack('<I', 0x0103) + lp_bytes(v3_sig_bytes))
v3_sigs_seq = lp_bytes(v3_sig_entry)
v3_signer = lp_bytes(v3_signed_data) + struct.pack('<II', 24, 0x7fffffff) + v3_sigs_seq + lp_bytes(spki_der)
v3_block_val = lp_bytes(lp_bytes(v3_signer))

def make_pair(pair_id, val):
    return struct.pack('<QI', len(val) + 4, pair_id) + val

pairs = make_pair(0x7109871a, v2_block_val) + make_pair(0xf05368c0, v3_block_val)
# Add padding pair (0x42726577) so total sig_block length makes (len(local_Part) + len(sig_block)) % 4096 == 0
base_sig_len = 8 + len(pairs) + 12 + 8 + 16 # if we add a 0-byte 0x42726577 pair
rem = (len(local_Part) + base_sig_len) % 4096
pad_val_len = (4096 - rem) % 4096
pairs += make_pair(0x42726577, b'\x00' * pad_val_len)

sig_block_size_field = len(pairs) + 8 + 16
sig_block = struct.pack('<Q', sig_block_size_field) + pairs + struct.pack('<Q', sig_block_size_field) + b'APK Sig Block 42'

new_cd_offset = len(local_Part) + len(sig_block)
assert new_cd_offset % 4096 == 0, f"CD offset not 4096-aligned: {new_cd_offset}"

final_eocd = struct.pack(
    '<4sHHHHIIH',
    b'PK\x05\x06',
    0, 0,
    num_entries,
    num_entries,
    len(cd_Part),
    new_cd_offset,
    0
)

with open(out_apk, 'wb') as f:
    f.write(local_Part)
    f.write(sig_block)
    f.write(cd_Part)
    f.write(final_eocd)

print(f"Successfully built and signed {out_apk} ({os.path.getsize(out_apk)} bytes, {num_entries} entries)")
