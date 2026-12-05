<p align="center">
    <img src="./app/logo.png" width="120" alt="kawari logo: two overlapping documents, one green and one red, representing diff comparison">
</p>
<h1 align="center">kawari</h1>

<h3 align="center">Private diffs. Shareable URLs.</h3>

A privacy-focused diff tool. Paste two texts, see what changed. No accounts, no tracking, works offline.

This repository is a fork of [welpo/kawari](https://github.com/welpo/kawari).

## Features

- Everything runs in the browser and the server only delivers the files
- Share via URL: diffs are compressed and encoded in the URL
- Works offline as an installable PWA
- Spreadsheet grid comparison for TSV, CSV, and semicolon-separated data
- Minimap: visual overview for navigating large diffs
- Drag and drop files directly into the text areas
- Download patch files compatible with `git apply`
- Ignore options: whitespace, quote style (" vs '), letter case
- Keyboard shortcuts:
  - <kbd>Cmd/Ctrl</kbd>+<kbd>Enter</kbd>: compare texts
  - <kbd>j</kbd>/<kbd>n</kbd>: next change
  - <kbd>k</kbd>/<kbd>p</kbd>: previous change
  - <kbd>e</kbd>: edit (back to input)
  - <kbd>Shift</kbd>+click on collapsed section: expand/collapse all

## Hosting

The image is published at `ghcr.io/herohade/kawari`. It is nginx from the [`nginx-unprivileged`](https://github.com/nginx/docker-nginx-unprivileged) image serving the contents of [`app/`](./app/) over plain HTTP on port 8080.

Put a reverse proxy with HTTPS in front of it and start it with [`compose.yaml`](./compose.yaml):

```bash
docker compose up -d
```

| Variable | Default | Meaning |
|---|---|---|
| `KAWARI_PORT` | `38080` | Host port |
| `KAWARI_BIND` | `127.0.0.1` | Host address the port is published on |

Both variables are optional. By default only the host itself can reach the port. To let a reverse proxy on another machine reach it:

```bash
KAWARI_BIND=0.0.0.0 docker compose up -d
```

To build the image yourself:

```bash
docker build -t ghcr.io/herohade/kawari:latest --build-arg KAWARI_COMMIT=$(git rev-parse HEAD) .
```

### What is in the image

- nginx from `nginx-unprivileged`, which runs as a non-root user and serves nothing but the files in [`app/`](./app/).
- Strict security headers on every response, read-only requests only, and no request log ([`docker/nginx.conf`](./docker/nginx.conf)).
- `compose.yaml` runs it with a read-only filesystem, no Linux capabilities and no privilege escalation.

## Development

The tool uses vanilla JavaScript, HTML, and CSS. To run locally:

1. Clone the repository
2. Navigate to the app directory: `cd app`
3. Start a local server: `python3 -m http.server`
4. Visit `http://localhost:8000` in your browser

The important files are:

- `app.js`: UI logic and event handling
- `diff.js`: diff algorithms (Myers, Patience) and patch generation
- `grid.js`: TSV/CSV parsing, detection, and cell-level grid diffs
- `diff.worker.js`: Web Worker for off-main-thread diffing
- `styles.css`: styles
- `index.html`: structure

### Tests

Tests live in `tests/` and use Node's built-in test runner:

```bash
node --test tests/*.mjs
```

- `patch.test.mjs`: verifies generated patches can be applied with `git apply`. Each test case in `tests/cases/` has an `original.txt` and `modified.txt`.
- `normalization.test.mjs`: tests whitespace/quote normalization logic.
- `grid.test.mjs`: delimited parsing, detection confidence, and grid cell classification.
- `service-worker.test.mjs`: checks that every content hash matches its file.

To test the image:

```bash
docker build -t kawari:check .
sh docker/smoke-test.sh kawari:check
```

## License

kawari is free software: you can redistribute it and/or modify it under the terms of the [GNU Affero General Public License as published by the Free Software Foundation](./COPYING), either version 3 of the License, or (at your option) any later version.
