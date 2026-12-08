# IRIS website

Static site for GitHub Pages in the nine languages of the apps: product page, videos, licence terms,
privacy policy, and the update file the apps read (`updates.json`, written by `release.ps1`).

- **Edit** the texts in `src/text/<lang>.json` and the page layout in `src/page_*.html`, never the
  generated `index.html`, `terms.html`, `privacy.html` (top level = English, `it/`, `es/`, ... = the
  other languages).
- **Your details** (contact e-mail, business details, address, country, date, payment provider) are in
  `src/site.json`, once for every language. A value still in `[brackets]` shows highlighted.
- **Build** after any change: `python src/build.py`
- **Publish a version** of the apps: `release.ps1` (see its help).
