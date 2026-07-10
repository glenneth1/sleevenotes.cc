# Sleevenotes.cc

A music blog and review site built with Common Lisp and the [Fluxion](https://github.com/parenworks/Fluxion) web framework.

## Running locally

```bash
sbcl --eval '(ql:quickload :sleevenotes)' \
     --eval '(sleevenotes:start-site :port 6001)'
```

Then visit http://localhost:6001

## Building a standalone binary

```bash
sbcl --load build.lisp
```

This produces a `sleevenotes` executable in the project root. Run it with:

```bash
./sleevenotes
```

It serves on port 6001 by default.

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

## Structure

- `src/package.lisp` — Package definition
- `src/content.lisp` — Markdown loader and frontmatter parser
- `src/layout.lisp` — Site layout, navigation, page rendering
- `src/routes.lisp` — URL routes
- `src/main.lisp` — Start/stop entry points
- `content/` — Markdown pages
- `static/` — CSS, favicon, and other static assets
- `build.lisp` — Binary build script
- `sleevenotes.service` — systemd service file
