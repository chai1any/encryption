"""Independent structural check of driver.c transcripts: recompute the labeled DH KDF with Python HMAC,
and check that the trials are pairwise distinct (fresh keys every trial)."""
import hashlib, hmac, sys
sizes = {'fast': (160, 57, 0x51), 'conservative': (192, 95, 0x52)}
prime, files = sys.argv[1], sys.argv[2:]
p, s, suite = sizes[prime]
size = 3 * p + 2 * s + 160
prefix = b'HPKE-v1KEM' + bytes([255, suite])
seen_pk, seen_dh, n = set(), set(), 0
for f in files:
    data = open(f, 'rb').read()
    assert len(data) % size == 0, (f, len(data), size)
    for i in range(len(data) // size):
        r = data[i * size:(i + 1) * size]
        pk, epk = r[:p], r[p + s:2 * p + s]
        k = 2 * (p + s)
        dh = r[k:k + 32]
        prk = hmac.digest(bytes(64), prefix + b'eae_prk' + dh, 'sha512')
        key = hmac.digest(prk, b'\0\x40' + prefix + b'shared_secret' + epk + pk + b'\x01', 'sha512')
        assert key == r[k + 32:k + 96]
        seen_pk.update([pk, epk]); seen_dh.add(dh); n += 1
assert len(seen_pk) == 2 * n and len(seen_dh) == n
print(f"{prime} KDF recomputed with Python HMAC for {n} trials; {2*n} distinct public keys, {n} distinct shared secrets")
