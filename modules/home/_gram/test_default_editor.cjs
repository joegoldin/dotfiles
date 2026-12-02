const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const source = fs.readFileSync(process.argv[2], 'utf8');
function activate({ registered = true, reject } = {}) {
  const lookups = [];
  const handlers = [];
  const $ = Object.assign(value => value, {
    NSWorkspace: {
      sharedWorkspace: {
        URLForApplicationWithBundleIdentifier(id) {
          assert.equal(id, 'app.liten.Gram');
          return { isNil: () => !registered };
        },
      },
    },
    kUTTagClassFilenameExtension: 'extension',
    kUTTypeData: 'public.data',
    UTTypeCreatePreferredIdentifierForTag(tag, extension, conformsTo) {
      assert.equal(tag, 'extension');
      assert.equal(conformsTo, 'public.data');
      lookups.push(extension);
      return ['md', 'markdown'].includes(extension) ? 'test.markdown' : `test.${extension}`;
    },
    LSSetDefaultRoleHandlerForContentType(type, roles, id) {
      assert.equal(roles, 0xffffffff);
      assert.equal(id, 'app.liten.Gram');
      handlers.push(type);
      return type === reject ? -1 : 0;
    },
  });
  vm.runInNewContext(source, { $, ObjC: { import() {}, unwrap: $, castRefToObject: $ } });
  return { lookups, handlers };
}

const { lookups, handlers } = activate();
for (const extension of ['md', 'markdown', 'jsonc', 'nix', 'toml']) {
  assert.ok(lookups.includes(extension), `did not resolve .${extension}`);
}
assert.equal(handlers.filter(type => type === 'test.markdown').length, 1);
assert.ok(handlers.includes('public.plain-text'));
assert.throws(() => activate({ registered: false }), /not registered/);
assert.throws(() => activate({ reject: 'test.markdown' }), /test\.markdown: -1/);
