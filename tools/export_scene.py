# Dumps the web version's models into data/scene.json (needs Playwright + the web build in web/index.html).
import json,os,sys,re
from playwright.sync_api import sync_playwright
ROOT=os.path.join(os.path.dirname(__file__),'..')
html=open(os.path.join(ROOT,'web','index.html')).read()
three=sys.argv[1] if len(sys.argv)>1 else None
if three:html=html.replace('https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js','file://'+three)
js=open(os.path.join(ROOT,'tools','export_scene.js')).read()
# the game's code lives in one block, so the exporter is spliced into the end of it
i=html.rindex('requestAnimationFrame(frame);\n}\n}')+len('requestAnimationFrame(frame);\n')
html=html[:i]+'window.__export=()=>'+js.strip().rstrip(';')+';\n'+html[i:]
tmp='/tmp/_dte_export.html';open(tmp,'w').write(html)
with sync_playwright() as pw:
    b=pw.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
    p=b.new_page(viewport={'width':800,'height':600});errs=[]
    p.on('pageerror',lambda e:errs.append(str(e)))
    p.goto('file://'+tmp);p.evaluate('localStorage.clear()');p.reload();p.wait_for_timeout(3000)
    s=p.evaluate('window.__export()')
    if errs:print('\n'.join(errs))
    b.close()
open(os.path.join(ROOT,'data','scene.json'),'w').write(s)
print('scene.json',len(s)//1024,'KB')
