import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

// Generates a crisp 256x256 Liquid Glass FlipClock PNG icon without native dependencies
const SIZE = 256;
const raw = Buffer.alloc(SIZE * (SIZE * 4 + 1));

function clamp(v, min = 0, max = 255) {
  return Math.max(min, Math.min(max, Math.round(v)));
}

function roundedRectSDF(x, y, cx, cy, hw, hh, r) {
  const dx = Math.abs(x - cx) - hw + r;
  const dy = Math.abs(y - cy) - hh + r;
  return Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - r;
}

for (let y = 0; y < SIZE; y++) {
  const rowStart = y * (SIZE * 4 + 1);
  raw[rowStart] = 0; // filter none
  for (let x = 0; x < SIZE; x++) {
    const idx = rowStart + 1 + x * 4;
    const dOuter = roundedRectSDF(x, y, 128, 128, 112, 112, 54);

    if (dOuter > 1.5) {
      raw[idx] = 0;
      raw[idx + 1] = 0;
      raw[idx + 2] = 0;
      raw[idx + 3] = 0;
      continue;
    }

    const aa = dOuter < -0.5 ? 1 : Math.max(0, 1 - (dOuter + 0.5) / 2);

    // Liquid glass gradient backdrop (deep slate -> indigo -> soft cyan rim)
    const nx = x / SIZE;
    const ny = y / SIZE;
    let r = 18 + nx * 24 + (1 - ny) * 28;
    let g = 22 + nx * 36 + (1 - ny) * 40;
    let b = 36 + nx * 58 + (1 - ny) * 62;

    // Specular rim highlight
    if (dOuter > -5.5) {
      const rim = Math.max(0, 1 - Math.abs(dOuter + 2.5) / 3.5);
      const topBias = Math.max(0.25, 1.15 - ny * 1.1);
      r += 155 * rim * topBias;
      g += 170 * rim * topBias;
      b += 195 * rim * topBias;
    }

    // Two flip tiles inside
    const dLeft = roundedRectSDF(x, y, 80, 128, 38, 52, 14);
    const dRight = roundedRectSDF(x, y, 176, 128, 38, 52, 14);
    const dTile = Math.min(dLeft, dRight);

    if (dTile < 0) {
      const isTopHalf = y < 126;
      const isHinge = Math.abs(y - 128) <= 2;
      if (isHinge) {
        r = 10;
        g = 12;
        b = 18;
      } else {
        const glassLift = isTopHalf ? 22 : 8;
        r = 36 + glassLift + (1 - ny) * 14;
        g = 42 + glassLift + (1 - ny) * 18;
        b = 58 + glassLift + (1 - ny) * 24;
        if (dTile > -2.5) {
          r += 55;
          g += 64;
          b += 80;
        }
      }

      // Stylized bright flip digit bars on left ('2') & right ('5')
      const inLeftDigit =
        (x >= 62 && x <= 98 && y >= 94 && y <= 104) ||
        (x >= 87 && x <= 98 && y >= 94 && y <= 125) ||
        (x >= 62 && x <= 98 && y >= 122 && y <= 132) ||
        (x >= 62 && x <= 73 && y >= 128 && y <= 162) ||
        (x >= 62 && x <= 98 && y >= 152 && y <= 162);

      const inRightDigit =
        (x >= 158 && x <= 194 && y >= 94 && y <= 104) ||
        (x >= 158 && x <= 169 && y >= 94 && y <= 125) ||
        (x >= 158 && x <= 194 && y >= 122 && y <= 132) ||
        (x >= 183 && x <= 194 && y >= 128 && y <= 162) ||
        (x >= 158 && x <= 194 && y >= 152 && y <= 162);

      if ((inLeftDigit || inRightDigit) && !isHinge) {
        r = 244;
        g = 247;
        b = 255;
      }
    }

    // Center colon dots
    const dot1 = Math.hypot(x - 128, y - 114);
    const dot2 = Math.hypot(x - 128, y - 142);
    if (dot1 < 5 || dot2 < 5) {
      r = 215;
      g = 232;
      b = 255;
    }

    raw[idx] = clamp(r);
    raw[idx + 1] = clamp(g);
    raw[idx + 2] = clamp(b);
    raw[idx + 3] = clamp(aa * 255);
  }
}

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    c ^= buf[i];
    for (let k = 0; k < 8; k++) {
      c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    }
  }
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, 'ascii');
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crcBuf]);
}

const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(SIZE, 0);
ihdr.writeUInt32BE(SIZE, 4);
ihdr[8] = 8; // bit depth
ihdr[9] = 6; // RGBA
ihdr[10] = 0;
ihdr[11] = 0;
ihdr[12] = 0;

const idat = zlib.deflateSync(raw, { level: 9 });
const png = Buffer.concat([
  Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
  chunk('IHDR', ihdr),
  chunk('IDAT', idat),
  chunk('IEND', Buffer.alloc(0)),
]);

const outPath = path.resolve('assets/icon.png');
fs.mkdirSync(path.dirname(outPath), { recursive: true });
fs.writeFileSync(outPath, png);
console.log('Generated', outPath);
