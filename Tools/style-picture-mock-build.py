"""Builds Tools/style-lab/out/style-picture-mock.html (git-ignored: it holds game art): the Style page with its choices in the picture.
The art is Tools/style-one-page-mock-build.py's. python -I -X utf8 Tools/style-picture-mock-build.py, from the repo root."""
import re, json
OUT = 'Tools/style-lab/out/'
font = re.search(r'@font-face\{font-family:MarcellusHere;src:url\([^)]*\)\}', open(OUT + 'action-bars-one-page-mock.html', encoding='utf8').read())[0]
art = json.dumps(json.load(open(OUT + 'style-one-page/art.json'))).replace('</', '<\\/')
page = open('Tools/style-picture-mock.src.html', encoding='utf8').read().replace('/*FONT*/', font).replace('/*DATA*/', art)
open(OUT + 'style-picture-mock.html', 'w', encoding='utf8').write(page)
print(len(page))
