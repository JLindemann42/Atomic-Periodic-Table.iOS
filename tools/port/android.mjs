// Reads files from a commit of the Android repository, never from its working copy, so that running
// a generator twice gives the same output whatever is being edited over there.
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
export const root = resolve(here, '../..');
export const android = resolve(process.env.ATOMIC_ANDROID ?? join(root, '../Atomic-Periodic-Table.Android'));

const refFile = join(here, 'android-ref');
const git = (...args) => execFileSync('git', ['-C', android, ...args], { maxBuffer: 1 << 28 });

/** `--sync` moves android-ref to the Android repository's HEAD; otherwise the recorded commit is used. */
export const ref = process.argv.includes('--sync')
  ? git('rev-parse', 'HEAD').toString().trim()
  : readFileSync(refFile, 'utf8').trim();
if (process.argv.includes('--sync')) writeFileSync(refFile, ref + '\n');

/** Several files at once, through one git process: starting one per file takes seconds on Windows. */
export function readMany(paths) {
  const out = execFileSync('git', ['-C', android, 'cat-file', '--batch'],
    { input: paths.map((p) => `${ref}:${p}\n`).join(''), maxBuffer: 1 << 28 });
  let at = 0;
  return paths.map((path) => {
    const end = out.indexOf(10, at);
    const header = out.toString('utf8', at, end);
    const size = Number(/ blob (\d+)$/.exec(header)?.[1] ?? NaN);
    if (Number.isNaN(size)) throw new Error(`${path}: ${header}`);
    at = end + 1 + size + 1;
    return out.subarray(end + 1, end + 1 + size);
  });
}

export const text = (bytes) => bytes.toString('utf8').replace(/\r\n/g, '\n');
export const list = (path) => git('ls-tree', '--name-only', `${ref}:${path}`).toString().trim().split('\n');
