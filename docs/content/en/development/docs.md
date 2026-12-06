---
title: "This site"
description: "How the documentation is built and published."
weight: 110
---

The site is Hugo, in `docs/`, with [hugo-docs-theme](https://github.com/YouSysAdmin/hugo-docs-theme)
as a Hugo module pinned in `docs/go.mod`. Hugo fetches it with the go command, so both are needed:

```sh
sudo pacman -S hugo go
cd docs && hugo server        # http://localhost:1313/arch-dotfiles/
hugo mod get -u               # move the theme forward
```

- Pages are `docs/content/en/<section>/<page>.md`, ordered by `weight`. The sidebar is built from
  the folders, so a new page shows up by itself. The top bar's links are `menu.main` in
  `docs/config/_default/hugo.toml`.
- Link to other pages by path (`/desktop/display/#hdr`) and to repo files by their GitHub URL.
  Root-relative links and images resolve against `baseURL`, so the site works under the
  `/arch-dotfiles/` subpath.
- Screenshots: WebP in `docs/assets/screenshots/`, linked as `/screenshots/<name>.webp`. They're
  published with a hash in the file name (`layouts/_default/_markup/render-image.html`), so a
  replaced screenshot never shows from a stale browser cache. Keep them small: every image stays
  in the git history. Hide private data (SSIDs, IPs, accounts, notes, calendar) before taking one.
- Shortcodes: `{{</* callout type="warning" title="..." */>}} ... {{</* /callout */>}}` (`note`, `info`,
  `tip`, `success`, `warning`, `danger`).

`.github/workflows/docs.yaml` builds and publishes the site to GitHub Pages on every push to
`master` that touches `docs/`, and by hand from the Actions tab. Pages must be set to "GitHub
Actions" in the repository's settings once.

When adding a command, panel, alias or user-facing setting, update the page for it. Internals go
under Development.
