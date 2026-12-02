import { createHash } from 'node:crypto';
import { readFile, readdir, writeFile } from 'node:fs/promises';
import { join, relative, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const dist = fileURLToPath(new URL('../dist/', import.meta.url));
const files = (await readdir(dist, { recursive: true, withFileTypes: true }))
  .filter((entry) => entry.isFile())
  .map((entry) => relative(dist, join(entry.parentPath, entry.name)).split(sep).join('/'))
  .filter((name) => name !== 'precache.js')
  .sort();
const hash = createHash('sha256');
for (const file of files) {
  hash.update(file).update('\0').update(createHash('sha256').update(await readFile(join(dist, file))).digest());
}
const precache = {
  version: hash.digest('hex').slice(0, 16),
  files: files.filter((name) => name !== 'sw.js'),
};
await writeFile(join(dist, 'precache.js'), `const PRECACHE = ${JSON.stringify(precache)};\n`);
