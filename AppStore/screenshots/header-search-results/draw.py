import math, subprocess, sys
D=sys.argv[1]
# sky top, sky bottom, far hill, mid hill, near hill
T={'dawn':('#8E9BD6','#FFC9B5','#A58DBE','#7A6BA6','#51498A'),
   'day':('#2E8FE8','#BFE6FA','#7CC3B0','#43A372','#23764F'),
   'sunset':('#F0644B','#FFD27A','#D9705A','#A9474F','#6B2D45'),
   'night':('#101B45','#3D4F92','#34437F','#232F63','#141C42')}
# Header: overlays cover y<790 on iPhone and x>3765 on iPhone Duo, so the three main
# tiles and the tagline stay inside x 1544-3700, y 800-1746.
SEQ={-4:'sunset',4:'sunset',-3:'night',-2:'dawn',-1:'day',0:'sunset',1:'night',2:'dawn',3:'day'}
def hill(base,a1,l1,p1,a2,l2,p2,W,B):
    pts=[]
    for x in range(-40,W+60,20):
        pts.append(f"{x},{base+a1*math.sin(x/l1+p1)+a2*math.sin(x/l2+p2):.1f}")
    return f"M{pts[0]} L{' '.join(pts[1:])} L{W+40},{B} L-40,{B}Z"
def make(name,W,H,cx,top,tw,th,gap,ks,text):
    u=tw/860; B=top+th
    far=hill(top+th*.60,70*u,310*u,.6,30*u,130*u,1,W,B)
    mid=hill(top+th*.74,75*u,420*u,2.2,22*u,170*u,0,W,B)
    near=hill(top+th*.88,60*u,520*u,4.4,18*u,210*u,2,W,B)
    o=[]
    for k in ks:
        t=SEQ[k];c=T[t];x=cx-tw/2+k*(tw+gap);r=70*u
        X=lambda f:x+tw*f
        Y=lambda f:top+th*f
        s=f'<linearGradient id="g{k}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c[0]}"/><stop offset=".75" stop-color="{c[1]}"/></linearGradient><clipPath id="c{k}"><rect x="{x}" y="{top}" width="{tw}" height="{th}" rx="{r}"/></clipPath><g clip-path="url(#c{k})"><rect x="{x}" y="{top}" width="{tw}" height="{th}" fill="url(#g{k})"/>'
        if t=='sunset': s+=f'<circle cx="{X(.5)}" cy="{Y(.53)}" r="{165*u}" fill="#FFF1C4"/>'
        if t=='dawn': s+=f'<circle cx="{X(.4)}" cy="{Y(.56)}" r="{120*u}" fill="#FFF3E6"/>'
        if t=='night':
            for i in range(17):
                fx=(i*.618+.07)%1; fy=.05+(i*.377)%.5
                if not(.07<fx<.93) or fy>.47 or math.hypot((fx-.62)*tw,(fy-.36)*th)<190*u: continue
                s+=f'<circle cx="{X((i*.618+.07)%1)}" cy="{Y(.05+(i*.377)%.5)}" r="{(5+i%3*3)*u}" fill="#fff" opacity=".85"/>'
            s+=f'<mask id="m{k}"><rect width="{W}" height="{H}" fill="#fff"/><circle cx="{X(.69)}" cy="{Y(.33)}" r="{92*u}" fill="#000"/></mask><circle cx="{X(.62)}" cy="{Y(.36)}" r="{105*u}" fill="#FFF3CF" mask="url(#m{k})"/>'
        if t=='day':
            def cloud(a,b,q): return f'<g fill="#fff" opacity=".92" transform="translate({X(a)} {Y(b)}) scale({q*u})"><rect x="-130" y="-30" width="260" height="70" rx="35"/><circle cx="-35" cy="-35" r="62"/><circle cx="45" cy="-22" r="46"/></g>'
            s+=cloud(.24,.45,.8)+cloud(.8,.2,.62)
            s+=f'<g transform="translate({X(.55)} {Y(.36)}) scale({u})"><path d="M-34 118 L-20 168 M34 118 L20 168" stroke="#5b3a29" stroke-width="6"/><path d="M0-130C-78-130-122-74-122-12C-122 50-66 92-36 122H36C66 92 122 50 122-12C122-74 78-130 0-130Z" fill="#FF8A3D"/><path d="M0-130C-34-130-54-74-54-12C-54 50-30 92-16 122H16C30 92 54 50 54-12C54-74 34-130 0-130Z" fill="#FFE3B0"/><rect x="-26" y="164" width="52" height="42" rx="9" fill="#7A4B2E"/></g>'
        s+=f'<path d="{far}" fill="{c[2]}"/><path d="{mid}" fill="{c[3]}"/><path d="{near}" fill="{c[4]}"/></g>'
        o.append(s)
    for line,y,size in text:
        o.append(f'<text x="{cx}" y="{y}" font-size="{size}" text-anchor="middle" font-family="-apple-system,Helvetica Neue" font-weight="600" letter-spacing="-2" fill="#2B2623">{line}</text>')
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><rect width="{W}" height="{H}" fill="#FAF7F2"/>{"".join(o)}</svg>'
    open(f'{D}/{name}.html','w').write(f'<style>*{{margin:0}}svg{{display:block}}</style>{svg}')
    subprocess.run(['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome','--headless=new',f'--user-data-dir={D}/prof','--hide-scrollbars','--force-device-scale-factor=1',f'--window-size={W},{H}',f'--screenshot={D}/{name}.png',f'file://{D}/{name}.html'],stderr=subprocess.DEVNULL,timeout=90)
make('header',5244,2950,2622,800,640,620,80,range(-4,5),[('A safe, read-only photo viewer for everyone',1592,104)])
make('search-results',3840,2560,1920,360,1060,1220,90,range(-2,3),[('A safe, read-only',1930,230),('photo viewer for everyone',2200,230)])
from PIL import Image
h=Image.open(f'{D}/header.png').convert('RGB');s=Image.open(f'{D}/search-results.png').convert('RGB');print(h.size,s.size)
h.save(f'{D}/header.png');s.save(f'{D}/search-results.png')
from PIL import ImageDraw
d=h.copy();q=ImageDraw.Draw(d);K=12.1
def ov(x0,y0,x1,y1,cx=862.5,ty=134.5): q.rounded_rectangle([2622+(x0-cx)*K,(y0-ty)*K,2622+(x1-cx)*K,(y1-ty)*K],170,fill='#ddd')
a=h.copy();q=ImageDraw.Draw(a);ov(755,169,784,198);ov(941,169,970,198)
u=h.copy();q=ImageDraw.Draw(u);ov(957,199,988,275,ty=150);ov(957,285,988,314,ty=150)
o=Image.new('RGB',(1500,960),'#777')
o.paste(a.crop((1218,390,4026,1857)).resize((720,376)),(10,10))
o.paste(u.crop((958,410,4286,1857)).resize((750,326)),(740,10))
o.paste(h.crop((0,330,5244,1783)).resize((1480,410)),(10,410))
o.save(f'{D}/sheet.png')
