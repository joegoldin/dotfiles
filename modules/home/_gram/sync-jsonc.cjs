// Apply changes since the last Nix activation, leaving other UI edits alone.
const fs = require('node:fs');
const path = require('node:path');
const { isDeepStrictEqual: equal } = require('node:util');
const [parser, source, target, baseline] = process.argv.slice(2);
const { parse, modify, applyEdits } = require(parser);
const read = file => fs.readFileSync(file, 'utf8');
const pretty = value => `${JSON.stringify(value, null, 2)}\n`;
const object = value => value !== null && typeof value === 'object' && !Array.isArray(value);
function write(file, contents) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const tmp = fs.mkdtempSync(path.join(path.dirname(file), '.gram-sync-'));
  try {
    fs.writeFileSync(path.join(tmp, 'new'), contents, { mode: 0o600 });
    fs.renameSync(path.join(tmp, 'new'), file);
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}
function merge(original, keys, prev, current, desired) {
  let text = original;
  if (equal(prev, desired) || equal(current, desired)) return text;
  if (object(current) && object(desired) && (object(prev) || prev === undefined)) {
    for (const key of new Set([...Object.keys(prev ?? {}), ...Object.keys(desired)])) {
      text = merge(text, [...keys, key], prev?.[key], current[key], desired[key]);
    }
  } else if (object(prev) && object(current) && desired === undefined) {
    for (const key of Object.keys(prev)) {
      text = merge(text, [...keys, key], prev[key], current[key], undefined);
    }
    // Drop the container only if removing managed leaves left it empty.
    if (Object.keys(keys.reduce((value, key) => value[key], parse(text))).length) return text;
    text = applyEdits(text, modify(text, keys, undefined, {}));
  } else {
    // Arrays are ordered (especially keymap contexts); never combine by index.
    text = keys.length ? applyEdits(text, modify(text, keys, desired, {
      formattingOptions: { insertSpaces: true, tabSize: 2 },
    })) : pretty(desired);
  }
  return text;
}
const next = JSON.parse(read(source));
const stat = fs.lstatSync(target, { throwIfNoEntry: false });
if (stat?.isSymbolicLink() && !fs.realpathSync(target).startsWith('/nix/store/')) {
  throw new Error(`Not replacing a personal symlink: ${target}`);
}
if (!stat || stat.isSymbolicLink()) {
  write(target, pretty(next));
} else {
  const original = read(target);
  const errors = [];
  const live = parse(original, errors, { allowTrailingComma: true });
  if (errors.length || Array.isArray(live) !== Array.isArray(next) || (!object(live) && !Array.isArray(live))) {
    throw new Error(`Invalid Gram JSONC; leaving ${target} untouched`);
  }
  const old = fs.existsSync(baseline) ? JSON.parse(read(baseline)) : undefined;
  const text = merge(original, [], old, live, next);
  if (text !== original) write(target, text);
}
if (!fs.existsSync(baseline) || read(baseline) !== pretty(next)) write(baseline, pretty(next));
