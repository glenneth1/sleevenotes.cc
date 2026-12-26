# Sleevenotes.cc

A music blog and review site built with Common Lisp, [Fluxion](https://github.com/parenworks/Fluxion)
and an in-memory [Kairos](https://github.com/parenworks/kairos) catalogue.
The editorial source is Markdown. No database service or browser session is required.

## Community and support

[Join the conversation](https://web.libera.chat/#paren.works) in **#paren.works on Libera.Chat**.
Ask about the Common Lisp behind Sleevenotes, independent publishing or
something you're building. No installation required. Report website bugs
on [GitHub Issues](https://github.com/glenneth1/sleevenotes.cc/issues).

## Running locally

From the project root with SBCL and Quicklisp, use sibling checkouts
`../Fluxion/` and `../kairos/` (tested with `a615ea9` and `c5346fd`).
To select other checkouts set `FLUXION_ROOT` and `KAIROS_ROOT` to absolute
directory paths including the trailing slash.

```bash
sbcl --non-interactive --load build.lisp
PORT=6001 ./sleevenotes
```

The executable listens on loopback at http://127.0.0.1:6001 by default.
For a reverse proxy on a container bridge, set `SLEEVENOTES_ADDRESS` to
the host's bridge address and `PORT` to the proxy's upstream port.
Set `SLEEVENOTES_BUILD` at build time for a different output path.
Always run the binary from the directory containing `content/` and `static/`.
The server uses Fluxion's Hunchentoot transport, router, static file handler
and HTML renderer. Normal links work with JavaScript disabled and support
browser history and independent tabs. The catalogue filter is local to the page.

With Chromium installed, check the running preview:

```bash
uv run --no-project --with playwright python tools/check.py http://127.0.0.1:6001
```

## Deploying to a VPS with systemd

1. Copy the project directory and the built binary to the VPS.
2. Copy the systemd service file:

```bash
sudo cp sleevenotes.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable sleevenotes
sudo systemctl start sleevenotes
```

3. Check status:

```bash
sudo systemctl status sleevenotes
```

## Content

Markdown files in `content/` are loaded at startup. Each file has YAML-like frontmatter:

```
title: Page Title
author: Glenn Thompson
date: 2024-11-04 12:00
tags: tag1, tag2
---
# Markdown content here...
```

The homepage features the most recent dated review. `/index` still serves the
original introduction. For a new album, add `[Artist - Title](slug) - Summary`
to `content/albums.md` and a matching `content/slug.md` with an ISO review
date. Restart to rebuild the catalogue. Each review becomes one Kairos
transaction in editorial date order. `/albums/2024` uses the basis at the
last review that year and includes earlier reviews. These cuts reconstruct
which reviews were listed by date, not past revisions of the prose.
The SN numbers are positions in that chronology, not record label identifiers.

The jackets are original Sleevenotes illustrations, not the records' official
artwork. To add one, extend the list in `tools/press.py` and run the command
in its docstring. Records without an illustration use the house label.
The locally served fonts carry their licences in `static/fonts/`.

## Structure

- `src/package.lisp` — Package definition
- `src/content.lisp` — Markdown loader and frontmatter parser
- `src/catalogue.lisp` - Kairos album index and year-end views
- `src/layout.lisp` — Site layout, navigation, page rendering
- `src/routes.lisp` — URL routes
- `src/main.lisp` — Start/stop entry points
- `content/` — Markdown pages
- `static/` — CSS, favicon, and other static assets
- `build.lisp` — Binary build script
- `sleevenotes.service` — systemd service file
