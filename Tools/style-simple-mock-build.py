"""Builds Tools/style-lab/out/style-simple-mock.html (git-ignored: it holds game art): the simpler Style page.
The art is Tools/style-one-page-mock-build.py's. python -I -X utf8 Tools/style-simple-mock-build.py, from the repo root."""
import re, json
OUT = 'Tools/style-lab/out/'
font = re.search(r'@font-face\{font-family:MarcellusHere;src:url\([^)]*\)\}', open(OUT + 'action-bars-one-page-mock.html', encoding='utf8').read())[0]
art = json.dumps(json.load(open(OUT + 'style-one-page/art.json'))).replace('</', '<\\/')
page = open('Tools/style-simple-mock.src.html', encoding='utf8').read().replace('/*FONT*/', font).replace('/*DATA*/', art)
open(OUT + 'style-simple-mock.html', 'w', encoding='utf8').write(page)
print(len(page))
