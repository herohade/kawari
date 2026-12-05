import { describe, it } from 'node:test';
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

// The Content-Security-Policy exists twice: as a <meta> tag in app/index.html
// and as a response header in docker/nginx.conf. The header must carry the
// same policy plus frame-ancestors, which a <meta> tag cannot set.

const read = (path) => readFileSync(fileURLToPath(new URL(`../${path}`, import.meta.url)), 'utf8');

const directives = (policy) =>
  policy
    .split(';')
    .map((directive) => directive.trim().replace(/\s+/g, ' '))
    .filter(Boolean)
    .sort();

describe('Content-Security-Policy', () => {
  const meta = read('app/index.html').match(
    /<meta http-equiv="Content-Security-Policy" content="([^"]*)"/,
  );
  const header = read('docker/nginx.conf').match(
    /add_header Content-Security-Policy "([^"]*)"/,
  );

  it('is present in both places', () => {
    assert.ok(meta, 'app/index.html has no Content-Security-Policy <meta> tag');
    assert.ok(header, 'docker/nginx.conf sets no Content-Security-Policy header');
  });

  it('is the same in nginx.conf as in index.html, plus frame-ancestors', () => {
    assert.deepStrictEqual(
      directives(header[1]),
      directives(`${meta[1]}; frame-ancestors 'none'`),
      'the policy in docker/nginx.conf differs from the one in app/index.html',
    );
  });
});
