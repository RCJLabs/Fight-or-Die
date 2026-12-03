#!/usr/bin/env node
/**
 * Builds dist/fight-or-die.html: the whole game in one self-contained file
 * that opens straight from disk (file://), e.g. from a OneDrive or Dropbox
 * folder. Browsers refuse to load ES modules from file://, so the modules are
 * bundled into one classic script and the CSS is inlined.
 *
 *   npm run build:single
 *
 * The bundler is deliberately tiny and zero-dependency. It supports exactly
 * the module syntax this codebase uses and fails loudly on anything else:
 *   import { a, b as c } from './x.js'     import * as X from './x.js'
 *   export const NAME = …                  export function NAME(…) {…}
 * Each module becomes a function scope that returns its exports, evaluated in
 * dependency order. Exports are captured once, after the module runs, which is
 * fine here because no module reassigns an exported binding (`export let`
 * is rejected).
 */
import { execSync } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const OUT = join(ROOT, 'dist', 'fight-or-die.html');

const IMPORT_RE = /^import\s+(\{[^}]*\}|\*\s+as\s+[A-Za-z_$][\w$]*)\s+from\s+(['"])([^'"]+)\2;?[ \t]*$/gm;
const EXPORT_DECL_RE = /^export\s+(?:async\s+)?(const|var|function\*?|class)\s+([A-Za-z_$][\w$]*)/gm;

const rel = (file) => relative(ROOT, file).split('\\').join('/');

/**
 * Bundle `entry` and its imports into one expression that evaluates to the
 * entry module's exports.
 */
export function bundle(entry) {
  const order = [];
  const state = new Map(); // file → 'visiting' | 'done'
  const sources = new Map();

  const visit = (file, chain) => {
    if (state.get(file) === 'done') return;
    if (state.get(file) === 'visiting') {
      throw new Error(`Circular import: ${[...chain, file].map(rel).join(' → ')}`);
    }
    state.set(file, 'visiting');
    const src = readFileSync(file, 'utf8');
    sources.set(file, src);
    for (const m of src.matchAll(IMPORT_RE)) visit(resolve(dirname(file), m[3]), [...chain, file]);
    state.set(file, 'done');
    order.push(file);
  };
  const entryFile = resolve(entry);
  visit(entryFile, []);

  const modules = order.map((file) => wrapModule(file, sources.get(file)));
  return [
    '(() => {',
    "'use strict';",
    'const __mods = Object.create(null);',
    ...modules,
    `return __mods[${JSON.stringify(rel(entryFile))}];`,
    '})()',
  ].join('\n');
}

function wrapModule(file, src) {
  const key = (from) => JSON.stringify(rel(resolve(dirname(file), from)));
  let body = src.replace(IMPORT_RE, (_, spec, _q, from) => {
    if (spec.startsWith('*')) return `const ${spec.split(/\s+/).pop()} = __mods[${key(from)}];`;
    const names = spec
      .slice(1, -1)
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean)
      .map((s) => s.replace(/\s+as\s+/, ': '));
    return `const { ${names.join(', ')} } = __mods[${key(from)}];`;
  });

  const exported = [];
  body = body.replace(EXPORT_DECL_RE, (match, _kind, name) => {
    exported.push(name);
    return match.replace(/^export\s+/, '');
  });
  for (const [re, what] of [
    [/^export\b/m, 'export'],
    [/^import\b/m, 'import'],
    [/\bimport\s*\(/, 'dynamic import()'],
    [/\bimport\.meta\b/, 'import.meta'],
  ]) {
    if (re.test(body)) throw new Error(`${rel(file)}: unsupported ${what} form; extend tools/build-single.js`);
  }
  return [
    `// ── ${rel(file)}`,
    `__mods[${JSON.stringify(rel(file))}] = (() => {`,
    body,
    `return { ${exported.join(', ')} };`,
    '})();',
  ].join('\n');
}

function buildStamp() {
  const date = new Date().toISOString().slice(0, 10);
  try {
    const hash = execSync('git rev-parse --short HEAD', { cwd: ROOT, encoding: 'utf8' }).trim();
    const dirty = execSync('git status --porcelain', { cwd: ROOT, encoding: 'utf8' }).trim() ? '+changes' : '';
    return `${hash}${dirty} · ${date}`;
  } catch {
    return date;
  }
}

/** Replace exactly one occurrence, without `$` patterns in `to` being interpreted. */
function replaceOnce(text, from, to) {
  const i = text.indexOf(from);
  if (i < 0 || text.indexOf(from, i + 1) >= 0) throw new Error(`Expected exactly one occurrence of: ${from}`);
  return text.slice(0, i) + to + text.slice(i + from.length);
}

export function buildSingleHtml() {
  const stamp = buildStamp();
  const css = readFileSync(join(ROOT, 'src/ui/style.css'), 'utf8').replace(/<\/style/gi, '<\\/style');
  const js = bundle(join(ROOT, 'src/ui/app.js')).replace(/<\/script/gi, '<\\/script').replace(/<!--/g, '<\\!--');

  let html = readFileSync(join(ROOT, 'index.html'), 'utf8');
  html = replaceOnce(html, '<link rel="stylesheet" href="src/ui/style.css" />', `<meta name="build" content="${stamp}" />\n    <style>\n${css}\n    </style>`);
  html = replaceOnce(
    html,
    '<script type="module" src="src/ui/app.js"></script>',
    `<footer class="build muted small">Build ${stamp}</footer>\n    <script>\n${js};\n    </script>`,
  );
  return { html, stamp };
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { html, stamp } = buildSingleHtml();
  mkdirSync(dirname(OUT), { recursive: true });
  writeFileSync(OUT, html);
  console.log(`Wrote ${rel(OUT)} (${(html.length / 1024).toFixed(0)} KB, build ${stamp})`);
}
