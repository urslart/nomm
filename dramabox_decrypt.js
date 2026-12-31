const fs = require('fs');
const crypto = require('crypto');

const [, , inPath, outPath, url] = process.argv;
if (!inPath || !outPath || !url) {
  console.error('usage: node dramabox_decrypt.js <input> <output> <url>');
  process.exit(2);
}
const MASTERS = {
  'dramaboxdb.com': '6eba09062155dcd2',
  'storeel.app': 'd240c6a9a2d68888',
};
function hostmaster(u) {
  try {
    const h = new URL(u).hostname.toLowerCase();
    for (const d of Object.keys(MASTERS)) {
      if (h === d || h.endsWith('.' + d)) return Buffer.from(MASTERS[d], 'utf8');
    }
  } catch (e) {}
  return null;
}
function alg(key) { return key.length === 16 ? 'aes-128-cbc' : 'aes-256-cbc'; }
function decPadded(key, data, iv) {
  const d = crypto.createDecipheriv(alg(key), key, iv);
  return Buffer.concat([d.update(data), d.final()]);
}
function rawDec(key, data, iv) {
  const d = crypto.createDecipheriv(alg(key), key, iv);
  d.setAutoPadding(false);
  return Buffer.concat([d.update(data), d.final()]);
}
function rawEnc(key, data, iv) {
  const c = crypto.createCipheriv(alg(key), key, iv);
  c.setAutoPadding(false);
  return Buffer.concat([c.update(data), c.final()]);
}
function deriveKey(uri, master) {
  const blob = JSON.parse(decPadded(master, Buffer.from(uri, 'base64'), master).toString('utf8'));
  const cr = String(blob.ClientRand || '');
  const sr = String(blob.ServerRand || '');
  const pt = String(blob.PlainText || '');
  const c = Buffer.from(crypto.createHash('md5').update(cr).digest('hex').slice(8, 24), 'ascii');
  const s = decPadded(c, Buffer.from(sr, 'base64'), c).toString('utf8');
  const f = Buffer.from(crypto.createHash('md5').update(cr + s).digest('hex').slice(8, 24), 'ascii');
  const d = decPadded(f, Buffer.from(pt, 'base64'), c).toString('utf8');
  return Buffer.from(d, 'base64');
}
function decryptBlocks(key, data) {
  const nblocks = Math.floor(data.length / 16);
  if (nblocks <= 0) return Buffer.alloc(0);
  const t = data.subarray(0, nblocks * 16);
  const last = t.subarray((nblocks - 1) * 16, nblocks * 16);
  const padLast = Buffer.alloc(16);
  for (let i = 0; i < 16; i++) padLast[i] = last[i] ^ 16;
  const extra = rawEnc(key, padLast, Buffer.alloc(16));
  const c = Buffer.concat([t, extra]);
  const u = rawDec(key, c, Buffer.alloc(16));
  const out = Buffer.alloc(nblocks * 16);
  for (let e = 0; e < nblocks; e++) {
    const prev = e === 0 ? Buffer.alloc(16) : t.subarray((e - 1) * 16, e * 16);
    for (let j = 0; j < 16; j++) out[e * 16 + j] = u[e * 16 + j] ^ prev[j];
  }
  return out;
}
function u32(buf, pos) { return buf.readUInt32BE(pos); }
function findBox(buf, start, end, kind) {
  let pos = start;
  while (pos + 8 <= end) {
    const size = u32(buf, pos);
    if (size < 8) break;
    const typ = buf.subarray(pos + 4, pos + 8);
    const bend = Math.min(pos + size, end);
    if (typ.equals(kind)) return { s: pos, e: bend, d: pos + 8 };
    pos += size;
  }
  return null;
}
function privateKeyUri(moov) {
  let pos = moov.indexOf(Buffer.from('keys'));
  if (pos < 4) return null;
  const size = u32(moov, pos - 4);
  if (!(size > 20 && size < 10000)) return null;
  const a = pos - 4;
  const count = u32(moov, a + 12);
  const keys = [];
  let c = a + 16;
  for (let i = 0; i < count; i++) {
    const ksize = u32(moov, c);
    if (ksize < 8) break;
    keys.push(moov.subarray(c + 8, c + ksize).toString('utf8'));
    c += ksize;
  }
  let s = moov.indexOf(Buffer.from('ilst'), a);
  if (s < 0) return null;
  let u = s - 4;
  let f = u32(moov, u);
  let d = u + 8;
  const mend = u + f;
  while (d + 8 < mend) {
    const atomSize = u32(moov, d);
    if (atomSize < 8) break;
    const keyIndex = u32(moov, d + 4);
    const dataSize = u32(moov, d + 8);
    if (moov.subarray(d + 12, d + 16).toString('ascii') === 'data' && dataSize > 16 &&
        keyIndex > 0 && keyIndex <= keys.length && (keys[keyIndex - 1] || '').includes('PrivateKeyUri')) {
      return moov.subarray(d + 24, d + 8 + dataSize).toString('utf8').trim();
    }
    d += atomSize;
  }
  return null;
}
function sampleRanges(data, moovS, moovE) {
  const ranges = [];
  let pos = moovS + 8;
  while (true) {
    const box = findBox(data, pos, moovE, Buffer.from('trak'));
    if (!box) break;
    const mdia = findBox(data, box.d, box.e, Buffer.from('mdia'));
    if (mdia) {
      const minf = findBox(data, mdia.d, mdia.e, Buffer.from('minf'));
      if (minf) {
        const stbl = findBox(data, minf.d, minf.e, Buffer.from('stbl'));
        if (stbl) {
          const stsz = findBox(data, stbl.d, stbl.e, Buffer.from('stsz'));
          const stco = findBox(data, stbl.d, stbl.e, Buffer.from('stco'));
          const stsc = findBox(data, stbl.d, stbl.e, Buffer.from('stsc'));
          if (stsz && stco && stsc) {
            const sampleSize = u32(data, stsz.d + 4);
            const sampleCount = u32(data, stsz.d + 8);
            const sizes = [];
            for (let t = 0; t < sampleCount; t++) sizes.push(sampleSize || u32(data, stsz.d + 12 + 4 * t));
            const chunkCount = u32(data, stco.d + 4);
            const offsets = [];
            for (let t = 0; t < chunkCount; t++) offsets.push(u32(data, stco.d + 8 + 4 * t));
            const entryCount = u32(data, stsc.d + 4);
            const entries = [];
            for (let t = 0; t < entryCount; t++) {
              entries.push([u32(data, stsc.d + 8 + 12 * t), u32(data, stsc.d + 12 + 12 * t)]);
            }
            let sampleIdx = 0;
            for (let ci = 0; ci < offsets.length; ci++) {
              let per = 1;
              for (let r = entries.length - 1; r >= 0; r--) {
                if (ci + 1 >= entries[r][0]) { per = entries[r][1]; break; }
              }
              let cur = offsets[ci];
              for (let k = 0; k < per && sampleIdx < sizes.length; k++) {
                ranges.push([cur, sizes[sampleIdx]]);
                cur += sizes[sampleIdx];
                sampleIdx++;
              }
            }
          }
        }
      }
    }
    pos = box.e;
  }
  return ranges;
}
const master = hostmaster(url);
if (!master) process.exit(0);
const data = fs.readFileSync(inPath);
const moov = findBox(data, 0, data.length, Buffer.from('moov'));
if (!moov) { fs.writeFileSync(outPath, data); process.exit(0); }
const uri = privateKeyUri(data.subarray(moov.s, moov.e));
if (!uri) { fs.writeFileSync(outPath, data); process.exit(0); }
const key = deriveKey(uri, master);
const ranges = sampleRanges(data, moov.s, moov.e)
  .map(([o, sz]) => [o, (sz >> 4) << 4])
  .filter(([, sz]) => sz > 0);
if (!ranges.length) { fs.writeFileSync(outPath, data); process.exit(0); }
let clear = Buffer.alloc(ranges.reduce((a, [, sz]) => a + sz, 0));
let off = 0;
for (const [o, sz] of ranges) { data.copy(clear, off, o, o + sz); off += sz; }
const dec = decryptBlocks(key, clear);
const out = Buffer.from(data);
off = 0;
for (const [o, sz] of ranges) { dec.copy(out, o, off, off + sz); off += sz; }
fs.writeFileSync(outPath, out);
