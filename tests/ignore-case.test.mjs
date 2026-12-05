import { describe, it } from 'node:test';
import assert from 'node:assert';
import { normalizeLine, lineDiff } from '../app/diff.js';
import { gridDiff } from '../app/grid.js';

describe('Ignore letter case', () => {
  it('normalizes case', () => {
    assert.strictEqual(normalizeLine('Hello World', { case: true }), 'hello world');
    assert.strictEqual(normalizeLine('Hello World', {}), 'Hello World');
  });

  it('combines with the other options', () => {
    const opts = { case: true, quotes: true, trailing: true };
    assert.strictEqual(normalizeLine('V = "A"  ', opts), "v = 'a'");
  });

  it('treats lines differing only in case as the same', () => {
    const diff = lineDiff('SELECT * FROM t', 'select * from T', { case: true });
    assert.strictEqual(diff.length, 1);
    assert.strictEqual(diff[0].type, 'same');
    assert.strictEqual(diff[0].normalized, true);
    assert.deepStrictEqual(diff[0].normReason, ['case']);
  });

  it('reports a case difference when the option is off', () => {
    const diff = lineDiff('Hello', 'hello', {});
    assert.ok(diff.some((d) => d.type !== 'same'));
  });

  it('names every ignored kind of difference that applies', () => {
    const diff = lineDiff('S="A" ', "s='a'", { case: true, quotes: true, trailing: true });
    assert.strictEqual(diff[0].type, 'same');
    assert.deepStrictEqual([...diff[0].normReason].sort(), ['case', 'quotes', 'whitespace']);
  });

  it('names only the kinds that actually differ', () => {
    const diff = lineDiff('Hello ', 'hello ', { case: true, trailing: true });
    assert.deepStrictEqual(diff[0].normReason, ['case']);
  });

  it('does not highlight words that differ only in case', () => {
    const diff = lineDiff('Hello big World', 'hello small world', { case: true });
    const change = diff.find((d) => d.type === 'change');
    assert.ok(change, 'expected a changed line');
    assert.ok(!change.leftHtml.includes('<span class="del-word">Hello'));
    assert.ok(change.leftHtml.includes('<span class="del-word">big</span>'));
    assert.ok(change.rightHtml.includes('<span class="add-word">small</span>'));
  });

  it('applies to grid cells', () => {
    const diff = gridDiff('id,name\n1,Alice\n', 'id,name\n1,ALICE\n', { case: true });
    assert.strictEqual(diff.changes.length, 0);
    assert.strictEqual(diff.stats.normalized, 1);
  });
});
