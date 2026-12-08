"""Builds the IRIS website in its nine languages.

    python src/build.py

Reads src/page_*.html (the pages, with {{key}} slots), src/text/<lang>.json (each language's
texts) and src/site.json (contact, business details, country, date: filled in once for all
languages). Writes index.html, terms.html and privacy.html in English at the top and in a folder
per language (it/, es/, ...). A value of site.json still in [brackets] is shown highlighted, so
nothing unfinished goes unnoticed. Do not edit the generated pages: edit the sources and build.
"""
import html
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / 'src'
LANGS = ['en', 'it', 'es', 'fr', 'de', 'pt', 'ro', 'nl', 'pl']
NAMES = {'en': 'English', 'it': 'Italiano', 'es': 'Español', 'fr': 'Français', 'de': 'Deutsch',
         'pt': 'Português', 'ro': 'Română', 'nl': 'Nederlands', 'pl': 'Polski'}
PAGES = ['index', 'terms', 'privacy']
# only these have videos; the others show the English ones first
VIDEO_LANGS = {'en', 'it'}


def folder(lang):
    return '' if lang == 'en' else lang + '/'


def link(from_lang, to_lang, page):
    """Relative link from a page in from_lang to the same page in to_lang."""
    up = '' if from_lang == 'en' else '../'
    # full file names: they also work when the pages are opened from the disk
    return up + folder(to_lang) + page + '.html'


def site_values():
    site = json.loads((SRC / 'site.json').read_text(encoding='utf-8'))
    out = {}
    for k, v in site.items():
        if k.startswith('_'):
            continue
        text = html.escape(v)
        out[k] = '<span class="fill">%s</span>' % text if v.startswith('[') else text
    return out


def fill(template, values):
    def sub(m):
        key = m.group(1)
        if key not in values:
            raise KeyError('missing text: ' + key)
        return values[key]
    # twice: texts may hold {{contact}} and the like
    return re.sub(r'\{\{(\w+)\}\}', sub, re.sub(r'\{\{(\w+)\}\}', sub, template))


def lang_menu(lang, page, label):
    options = ''.join('<option value="%s"%s>%s</option>' % (
        link(lang, l, page), ' selected' if l == lang else '', l.upper() + ' · ' + NAMES[l]) for l in LANGS)
    return ('      <select class="lang-menu" aria-label="%s" '
            'onchange="try{localStorage.setItem(\'irisLang\',this.options[this.selectedIndex].text)}catch(e){};'
            'location.href=this.value">%s</select>') % (html.escape(label), options)


AUTOLANG = """  <script>
    // First visit: the visitor's own language, when the site has it (a choice in the menu wins).
    (function () {
      try {
        if (localStorage.getItem('irisLang')) return;
        var l = (navigator.language || 'en').slice(0, 2).toLowerCase();
        if (%s.indexOf(l) >= 0) location.replace(l + '/index.html');
      } catch (e) {}
    })();
  </script>""" % json.dumps([l for l in LANGS if l != 'en'])


def main():
    site = site_values()
    english = json.loads((SRC / 'text' / 'en.json').read_text(encoding='utf-8'))
    for lang in LANGS:
        texts = json.loads((SRC / 'text' / (lang + '.json')).read_text(encoding='utf-8'))
        missing = sorted(set(english) - set(texts))
        if missing:
            raise SystemExit('%s.json lacks %s' % (lang, ', '.join(missing)))
        out_dir = ROOT / folder(lang)
        out_dir.mkdir(exist_ok=True)
        for page in PAGES:
            values = dict(texts)
            values.update(site)
            values['lang'] = lang
            values['root'] = '' if lang == 'en' else '../'
            values['langmenu'] = lang_menu(lang, page, texts['language'])
            values['langscript'] = ''
            values['autolang'] = AUTOLANG if lang == 'en' and page == 'index' else ''
            values['alternates'] = '\n'.join(
                '  <link rel="alternate" hreflang="%s" href="%s">' % (l, link(lang, l, page)) for l in LANGS)
            values['prevail'] = '' if lang == 'en' else '    <p class="meta"><em>%s</em></p>' % texts['translation_note']
            vid = lang if lang in VIDEO_LANGS else 'en'
            values['vid_lang'] = vid
            values['vid_en_on'] = ' class="on"' if vid == 'en' else ''
            values['vid_it_on'] = ' class="on"' if vid == 'it' else ''
            page_html = fill((SRC / ('page_%s.html' % page)).read_text(encoding='utf-8'), values)
            (out_dir / ('%s.html' % page)).write_text(page_html, encoding='utf-8', newline='\n')
    print('built %d pages in %d languages' % (len(PAGES) * len(LANGS), len(LANGS)))


if __name__ == '__main__':
    main()
