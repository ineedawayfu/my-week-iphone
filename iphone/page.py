"""Makes the iPhone app's page from ../index.html: python3 page.py <out>"""
import os, re, sys
here = os.path.dirname(os.path.abspath(__file__))
rd = lambda f: open(os.path.join(here, f), encoding='utf-8').read()
s, n = re.subn(r'<link rel="stylesheet" href="https://fonts[^>]*>\n', '', rd('../index.html')); assert n == 1   # iPhones have their own font
def swap(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
swap('content="width=device-width,initial-scale=1"', 'content="width=device-width,initial-scale=1,viewport-fit=cover"')
swap('</head><body>', '''<style>:root{--st:env(safe-area-inset-top,0px);--sb:env(safe-area-inset-bottom,0px)}</style></head><body>
<script>
''' + rd('shim.js') + '</script>')
open(sys.argv[1], 'w', encoding='utf-8').write(s)
