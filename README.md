# yath

Small static personal site for yath (Yanni Eleuther).

## Add a page

Create `content/your-slug.md` with a lowercase slug (letters, digits, and
hyphens). Start with `title` and `summary` YAML front matter, both single-line
plain text. Write the body below it without a top-level title; the build adds
that from `title`. Link to `/your-slug` from another page. The build adds the
page to `llms.txt` and the text navigation automatically. `index.md` is `/`.

## Build and test

- `nix build` builds the site; `result/` is the generated tree.
- `./build.sh` with Pandoc on `PATH` recreates `public/` from scratch.
- `nix flake check` builds the site and tests it through a loopback Caddy server.

## Caddy

Use `import Caddyfile.site` inside a site block. The snippet serves `public/`
relative to Caddy's working directory. It chooses a representation in this
order:

1. Explicit `.md`, `.txt`, or `.html` suffix: serve that file.
2. `Accept` lists `text/markdown`: serve Markdown.
3. `User-Agent` starts with `curl/`, `Wget/`, or `HTTPie/`: serve text.
4. `User-Agent` matches an agent listed in the snippet: serve Markdown.
5. Otherwise: serve HTML.

This is a media-type match, not `Accept` quality ranking. Pages and 404s
send `Vary: Accept, User-Agent` and a UTF-8 content type. CSS and the optional
deferred `enhance.js` are served directly.
