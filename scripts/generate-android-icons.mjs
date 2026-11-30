import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

// Generates crisp Android launcher icons, adaptive foregrounds & dark splash screens
// from the same procedural Liquid Glass FlipClock artwork (zero external dependencies).

function clamp(v, min = 0, max = 255) {
  return Math.max(min, Math.min(max, Math.round(v)));
}

function roundedRectSDF(x, y, cx, cy, hw, hh, r) {
  const dx = Math.abs(x - cx) - hw + r;
  const dy = Math.abs(y - cy) - hh + r;
  return Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - r;
}

function sampleIconPixel(u, v, opts = {}) {
  // u, v in [0, 256] artwork coordinate space
  const { roundMask = false, transparentOutside = true } = opts;

  let dOuter;
  if (roundMask) {
    dOuter = Math.hypot(u - 128, v - 128) - 116;
  } else {
    dOuter = roundedRectSDF(u, v, 128, 128, 112, 112, 54);
  }

  if (dOuter > 1.5) {
    if (transparentOutside) return [0, 0, 0, 0];
    return [13, 16, 24, 255];
  }

  const aa = dOuter < -0.5 ? 1 : Math.max(0, 1 - (dOuter + 0.5) / 2);

  const nx = u / 256;
  const ny = v / 256;
  let r = 18 + nx * 24 + (1 - ny) * 28;
  let g = 22 + nx * 36 + (1 - ny) * 40;
  let b = 36 + nx * 58 + (1 - ny) * 62;

  if (dOuter > -5.5) {
    const rim = Math.max(0, 1 - Math.abs(dOuter + 2.5) / 3.5);
    const topBias = Math.max(0.25, 1.15 - ny * 1.1);
    r += 155 * rim * topBias;
    g += 170 * rim * topBias;
    b += 195 * rim * topBias;
  }

  const dLeft = roundedRectSDF(u, v, 80, 128, 38, 52, 14);
  const dRight = roundedRectSDF(u, v, 176, 128, 38, 52, 14);
  const dTile = Math.min(dLeft, dRight);

  if (dTile < 0) {
    const isTopHalf = v < 126;
    const isHinge = Math.abs(v - 128) <= 2;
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

    const inLeftDigit =
      (u >= 62 && u <= 98 && v >= 94 && v <= 104) ||
      (u >= 87 && u <= 98 && v >= 94 && v <= 125) ||
      (u >= 62 && u <= 98 && v >= 122 && v <= 132) ||
      (u >= 62 && u <= 73 && v >= 128 && v <= 162) ||
      (u >= 62 && u <= 98 && v >= 152 && v <= 162);

    const inRightDigit =
      (u >= 158 && u <= 194 && v >= 94 && v <= 104) ||
      (u >= 158 && u <= 169 && v >= 94 && v <= 125) ||
      (u >= 158 && u <= 194 && v >= 122 && v <= 132) ||
      (u >= 183 && u <= 194 && v >= 128 && v <= 162) ||
      (u >= 158 && u <= 194 && v >= 152 && v <= 162);

    if ((inLeftDigit || inRightDigit) && !isHinge) {
      r = 244;
      g = 247;
      b = 255;
    }
  }

  const dot1 = Math.hypot(u - 128, v - 114);
  const dot2 = Math.hypot(u - 128, v - 142);
  if (dot1 < 5 || dot2 < 5) {
    r = 215;
    g = 232;
    b = 255;
  }

  return [clamp(r), clamp(g), clamp(b), clamp(aa * 255)];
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

function encodePng(width, height, raw) {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  const idat = zlib.deflateSync(raw, { level: 9 });
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ihdr),
    chunk('IDAT', idat),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

function renderIconPng(size, { scale = 1, roundMask = false, bg = null } = {}) {
  const raw = Buffer.alloc(size * (size * 4 + 1));
  const half = size / 2;

  for (let y = 0; y < size; y++) {
    const rowStart = y * (size * 4 + 1);
    raw[rowStart] = 0;
    for (let x = 0; x < size; x++) {
      const idx = rowStart + 1 + x * 4;
      const u = 128 + ((x + 0.5 - half) / (size * scale)) * 256;
      const v = 128 + ((y + 0.5 - half) / (size * scale)) * 256;

      let [r, g, b, a] =
        u >= 0 && u <= 256 && v >= 0 && v <= 256
          ? sampleIconPixel(u, v, { roundMask, transparentOutside: true })
          : [0, 0, 0, 0];

      if (bg) {
        const alpha = a / 255;
        r = clamp(r * alpha + bg[0] * (1 - alpha));
        g = clamp(g * alpha + bg[1] * (1 - alpha));
        b = clamp(b * alpha + bg[2] * (1 - alpha));
        a = 255;
      }

      raw[idx] = r;
      raw[idx + 1] = g;
      raw[idx + 2] = b;
      raw[idx + 3] = a;
    }
  }

  return encodePng(size, size, raw);
}

function renderSplashPng(width, height) {
  const raw = Buffer.alloc(height * (width * 4 + 1));
  const iconSize = Math.min(width, height) * 0.34;
  const cx = width / 2;
  const cy = height / 2;

  for (let y = 0; y < height; y++) {
    const rowStart = y * (width * 4 + 1);
    raw[rowStart] = 0;
    const ny = y / height;
    for (let x = 0; x < width; x++) {
      const idx = rowStart + 1 + x * 4;
      const nx = x / width;
      // Subtle obsidian radial vignette matching #0d1018
      const dist = Math.hypot(nx - 0.5, ny - 0.45);
      const lift = Math.max(0, 1 - dist * 1.35) * 14;
      let r = 11 + lift * 0.7;
      let g = 14 + lift * 0.9;
      let b = 22 + lift * 1.4;

      const u = 128 + ((x + 0.5 - cx) / iconSize) * 256;
      const v = 128 + ((y + 0.5 - cy) / iconSize) * 256;
      if (u >= 0 && u <= 256 && v >= 0 && v <= 256) {
        const [ir, ig, ib, ia] = sampleIconPixel(u, v, { transparentOutside: true });
        if (ia > 0) {
          const alpha = ia / 255;
          r = ir * alpha + r * (1 - alpha);
          g = ig * alpha + g * (1 - alpha);
          b = ib * alpha + b * (1 - alpha);
        }
      }

      raw[idx] = clamp(r);
      raw[idx + 1] = clamp(g);
      raw[idx + 2] = clamp(b);
      raw[idx + 3] = 255;
    }
  }

  return encodePng(width, height, raw);
}

const resRoot = path.resolve('android/app/src/main/res');

const mipmaps = [
  { dir: 'mipmap-mdpi', launcher: 48, fg: 108 },
  { dir: 'mipmap-hdpi', launcher: 72, fg: 162 },
  { dir: 'mipmap-xhdpi', launcher: 96, fg: 216 },
  { dir: 'mipmap-xxhdpi', launcher: 144, fg: 324 },
  { dir: 'mipmap-xxxhdpi', launcher: 192, fg: 432 },
];

for (const m of mipmaps) {
  const dirPath = path.join(resRoot, m.dir);
  fs.mkdirSync(dirPath, { recursive: true });
  fs.writeFileSync(path.join(dirPath, 'ic_launcher.png'), renderIconPng(m.launcher));
  fs.writeFileSync(
    path.join(dirPath, 'ic_launcher_round.png'),
    renderIconPng(m.launcher, { roundMask: true })
  );
  // Adaptive foreground stays comfortably inside the 66% safe zone
  fs.writeFileSync(
    path.join(dirPath, 'ic_launcher_foreground.png'),
    renderIconPng(m.fg, { scale: 0.64 })
  );
}

const splashes = [
  { dir: 'drawable', w: 480, h: 320 },
  { dir: 'drawable-port-mdpi', w: 320, h: 480 },
  { dir: 'drawable-port-hdpi', w: 480, h: 800 },
  { dir: 'drawable-port-xhdpi', w: 720, h: 1280 },
  { dir: 'drawable-port-xxhdpi', w: 960, h: 1600 },
  { dir: 'drawable-port-xxxhdpi', w: 1280, h: 1920 },
  { dir: 'drawable-land-mdpi', w: 480, h: 320 },
  { dir: 'drawable-land-hdpi', w: 800, h: 480 },
  { dir: 'drawable-land-xhdpi', w: 1280, h: 720 },
  { dir: 'drawable-land-xxhdpi', w: 1600, h: 960 },
  { dir: 'drawable-land-xxxhdpi', w: 1920, h: 1280 },
];

for (const s of splashes) {
  const dirPath = path.join(resRoot, s.dir);
  fs.mkdirSync(dirPath, { recursive: true });
  fs.writeFileSync(path.join(dirPath, 'splash.png'), renderSplashPng(s.w, s.h));
}

console.log('Generated Android launcher icons & dark splash screens in', resRoot);
