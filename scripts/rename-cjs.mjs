import fs from 'node:fs';
import path from 'node:path';

const distDir = path.resolve('dist-electron');
for (const file of fs.readdirSync(distDir)) {
  if (file.endsWith('.js')) {
    const src = path.join(distDir, file);
    const dst = path.join(distDir, file.replace(/\.js$/, '.cjs'));
    fs.renameSync(src, dst);
  }
}
