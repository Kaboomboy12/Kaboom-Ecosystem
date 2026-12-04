import math, random, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
F='/tmp/cf/x/package/files/'
S=2200
def font(n,size): return ImageFont.truetype(F+n+'-normal.woff',size)

def lerp(a,b,t): return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(len(a)))
def gradient(stops, size, vertical=True):
    w,h=size; g=Image.new('RGB',(1,h) if vertical else (w,1))
    px=g.load(); n=h if vertical else w
    for i in range(n):
        t=i/(n-1)
        for j in range(len(stops)-1):
            if stops[j][0]<=t<=stops[j+1][0]:
                u=(t-stops[j][0])/(stops[j+1][0]-stops[j][0]); c=lerp(stops[j][1],stops[j+1][1],u); break
        if vertical: px[0,i]=c
        else: px[i,0]=c
    return g.resize((w,h))
GOLD=[(0,(255,246,190)),(0.28,(246,200,74)),(0.52,(176,112,22)),(0.66,(214,150,40)),(0.82,(255,214,110)),(1,(120,70,14))]

def gold_layer(mask, top, bottom, outline=16):
    w,h=mask.size
    grad=Image.new('RGB',(w,h),(0,0,0))
    g=gradient(GOLD,(w,max(2,bottom-top)))
    grad.paste(g,(0,top))
    # bevel: Licht von oben links
    b=mask.filter(ImageFilter.GaussianBlur(10))
    hi=ImageChops.subtract(b, ImageChops.offset(b,7,7))
    lo=ImageChops.subtract(ImageChops.offset(b,7,7), b)
    grad=ImageChops.add(grad, Image.merge('RGB',[hi.point(lambda v:v*1.4)]*3))
    grad=ImageChops.subtract(grad, Image.merge('RGB',[lo.point(lambda v:v*0.9)]*3))
    out=Image.new('RGBA',(w,h),(0,0,0,0))
    # Schatten
    sh=mask.filter(ImageFilter.MaxFilter(outline+1 if outline%2==0 else outline)).filter(ImageFilter.GaussianBlur(14))
    sh=ImageChops.offset(sh,10,14)
    out.paste((0,0,0,150),(0,0),sh)
    # dunkle Kontur
    ol=mask.filter(ImageFilter.MaxFilter(outline+1 if outline%2==0 else outline))
    out.paste((52,26,6,255),(0,0),ol)
    out.paste(grad,(0,0),mask)
    return out

def bezier(p0,p1,p2,p3,n=400):
    pts=[]
    for i in range(n+1):
        t=i/n; m=1-t
        x=m**3*p0[0]+3*m*m*t*p1[0]+3*m*t*t*p2[0]+t**3*p3[0]
        y=m**3*p0[1]+3*m*m*t*p1[1]+3*m*t*t*p2[1]+t**3*p3[1]
        pts.append((x,y))
    return pts

def fuse(img, pts, w0=24, w1=18):
    d=ImageDraw.Draw(img)
    n=len(pts)
    # Schatten
    sh=Image.new('L',img.size,0); sd=ImageDraw.Draw(sh)
    for i in range(n-1):
        ww=w0+(w1-w0)*i/n
        sd.line([(pts[i][0]+8,pts[i][1]+10),(pts[i+1][0]+8,pts[i+1][1]+10)],fill=140,width=int(ww))
    sh=sh.filter(ImageFilter.GaussianBlur(8))
    img.paste((0,0,0,255),(0,0),sh)
    for i in range(n-1):
        ww=w0+(w1-w0)*i/n
        d.line([pts[i],pts[i+1]],fill=(40,22,8,255),width=int(ww+8))
    for i in range(n-1):
        ww=w0+(w1-w0)*i/n
        d.line([pts[i],pts[i+1]],fill=(150,98,48,255),width=int(ww))
    # gedrehte Schnur: schräge Striche
    L=0; step=ww*0.9; nxt=0
    for i in range(n-1):
        x0,y0=pts[i]; x1,y1=pts[i+1]
        seg=math.hypot(x1-x0,y1-y0); L+=seg
        if L>=nxt:
            nxt+=step
            ww=w0+(w1-w0)*i/n
            dx,dy=(x1-x0)/(seg or 1),(y1-y0)/(seg or 1)
            nx,ny=-dy,dx
            a=(x0+nx*ww*0.45-dx*ww*0.25, y0+ny*ww*0.45-dy*ww*0.25)
            b=(x0-nx*ww*0.45+dx*ww*0.25, y0-ny*ww*0.45+dy*ww*0.25)
            d.line([a,b],fill=(88,52,22,255),width=max(3,int(ww*0.18)))
            a2=(a[0]+dx*ww*0.18-nx*2,a[1]+dy*ww*0.18-ny*2); b2=(b[0]+dx*ww*0.18,b[1]+dy*ww*0.18)
            d.line([a2,b2],fill=(214,170,110,255),width=max(2,int(ww*0.1)))
    # verkohlte Spitze
    for i in range(int(n*0.94),n-1):
        d.line([pts[i],pts[i+1]],fill=(30,20,14,255),width=int(w1))

def spark(img, c, r=120, seed=3):
    random.seed(seed)
    w,h=img.size
    glow=Image.new('RGBA',(w,h),(0,0,0,0))
    gd=ImageDraw.Draw(glow)
    for rr,col in [(r*1.5,(255,90,0,90)),(r*1.0,(255,150,20,150)),(r*0.6,(255,210,80,220)),(r*0.32,(255,250,210,255))]:
        gd.ellipse([c[0]-rr,c[1]-rr,c[0]+rr,c[1]+rr],fill=col)
    glow=glow.filter(ImageFilter.GaussianBlur(r*0.18))
    img.alpha_composite(glow)
    d=ImageDraw.Draw(img)
    for k in range(14):
        a=random.uniform(0,2*math.pi); L=random.uniform(r*0.8,r*1.9)
        p=(c[0]+math.cos(a)*L, c[1]+math.sin(a)*L)
        d.line([c,p],fill=(255,236,150,255),width=random.choice([4,5,6]))
        d.line([c,(c[0]+math.cos(a)*L*0.55,c[1]+math.sin(a)*L*0.55)],fill=(255,255,240,255),width=3)
    for k in range(22):
        a=random.uniform(0,2*math.pi); L=random.uniform(r*1.1,r*2.6); s=random.uniform(4,10)
        p=(c[0]+math.cos(a)*L, c[1]+math.sin(a)*L)
        d.ellipse([p[0]-s,p[1]-s,p[0]+s,p[1]+s],fill=(255,random.randint(170,240),60,255))
    core=r*0.22
    d.ellipse([c[0]-core,c[1]-core,c[0]+core,c[1]+core],fill=(255,255,245,255))

def glyph(fontname, size, ch='K'):
    m=Image.new('L',(S,S),0); d=ImageDraw.Draw(m)
    ft=font(fontname,size)
    bb=d.textbbox((0,0),ch,font=ft)
    return m,d,ft,bb

def place(fontname,size,cx,cy,box=None):
    if box:
        m,d,ft,bb=glyph(fontname,size)
        mm=Image.new('L',(S*2,S*2),0); dd=ImageDraw.Draw(mm); dd.text((S/2,S/2),'K',font=ft,fill=255)
        g=mm.getbbox(); gw,gh=g[2]-g[0],g[3]-g[1]
        size=int(size*min(box[0]/gw,box[1]/gh))
    m,d,ft,bb=glyph(fontname,size)
    # an der echten Tinte ausrichten, nicht an der Schriftbox
    mm=Image.new('L',(S*2,S*2),0); dd=ImageDraw.Draw(mm); dd.text((S/2,S/2),'K',font=ft,fill=255)
    g=mm.getbbox(); bb=(g[0]-S/2,g[1]-S/2,g[2]-S/2,g[3]-S/2)
    x=cx-(bb[0]+bb[2])/2; y=cy-(bb[1]+bb[3])/2
    d.text((x,y),'K',font=ft,fill=255)
    return m, m.getbbox()

def tip(mask, side='right'):
    bb=mask.getbbox(); px=mask.load()
    for y in range(bb[1],bb[3]):
        xs=[x for x in range(bb[0],bb[2]) if px[x,y]>128]
        if xs: return (max(xs) if side=='right' else min(xs), y)

def finish(img,name):
    a=img.getchannel('A').point(lambda v:255 if v>10 else 0)
    bb=a.getbbox(); img=img.crop(bb)
    side=int(max(img.size)*1.06)
    sq=Image.new('RGBA',(side,side),(0,0,0,0))
    sq.alpha_composite(img,((side-img.size[0])//2,(side-img.size[1])//2))
    img=sq.resize((400,400),Image.LANCZOS)
    img.save(name)

# Variante 1: Great Vibes, Lunte aus dem oberen Schwung
def v1():
    m,bb=place('great-vibes-latin-400',1250,720,900,(1200,1150))
    img=Image.new('RGBA',(S,S),(0,0,0,0))
    t=tip(m)
    p=bezier(t,(t[0]+120,t[1]-150),(t[0]+330,t[1]-30),(t[0]+300,t[1]+140)) if False else None
    p=bezier((t[0]-10,t[1]+12),(t[0]+120,t[1]-170),(t[0]+330,t[1]-120),(t[0]+300,t[1]+60))
    fuse(img,p,30,26)
    img.alpha_composite(gold_layer(m,bb[1],bb[3]))
    spark(img,p[-1],95,5)
    return img

# Variante 2: Pinyon Script
def v2():
    m,bb=place('pinyon-script-latin-400',1300,720,900,(1200,1150))
    img=Image.new('RGBA',(S,S),(0,0,0,0))
    t=tip(m)
    p=bezier((t[0]-8,t[1]+10),(t[0]+60,t[1]-220),(t[0]+330,t[1]-260),(t[0]+360,t[1]-60))
    fuse(img,p,30,26)
    img.alpha_composite(gold_layer(m,bb[1],bb[3]))
    spark(img,p[-1],95,9)
    return img

# Variante 3: Bombe mit Initiale
def v3():
    img=Image.new('RGBA',(S,S),(0,0,0,0))
    cx,cy,R=720,920,520
    sh=Image.new('L',(S,S),0); ImageDraw.Draw(sh).ellipse([cx-R+20,cy-R+40,cx+R+20,cy+R+40],fill=170)
    img.paste((0,0,0,255),(0,0),sh.filter(ImageFilter.GaussianBlur(30)))
    # Kugel: radialer Verlauf
    ball=Image.new('RGBA',(S,S),(0,0,0,0)); bp=ball.load()
    hx,hy=cx-R*0.38,cy-R*0.42
    for y in range(cy-R,cy+R):
        for x in range(cx-R,cx+R):
            if (x-cx)**2+(y-cy)**2<=R*R:
                t=min(1,math.hypot(x-hx,y-hy)/(R*1.45))
                c=lerp((96,104,122),(14,15,22),t**0.8)
                bp[x,y]=c+(255,)
    img.alpha_composite(ball)
    d=ImageDraw.Draw(img)
    # Goldring
    ring=Image.new('L',(S,S),0); rd=ImageDraw.Draw(ring)
    rd.ellipse([cx-R,cy-R,cx+R,cy+R],outline=255,width=34)
    img.alpha_composite(gold_layer(ring,cy-R,cy+R,outline=10))
    # Hals oben rechts
    ang=math.radians(-50); nx,ny=cx+math.cos(ang)*R*0.93, cy+math.sin(ang)*R*0.93
    neck=Image.new('L',(S,S),0); nd=ImageDraw.Draw(neck)
    nw,nh=170,120
    poly=[(-nw/2,-nh/2),(nw/2,-nh/2),(nw/2,nh/2),(-nw/2,nh/2)]
    rot=ang+math.pi/2
    poly=[(nx+px_*math.cos(rot)-py*math.sin(rot)+math.cos(ang)*40, ny+px_*math.sin(rot)+py*math.cos(rot)+math.sin(ang)*40) for px_,py in poly]
    nd.polygon(poly,fill=255)
    img.alpha_composite(gold_layer(neck,int(ny-120),int(ny+120),outline=10))
    top=(nx+math.cos(ang)*110, ny+math.sin(ang)*110)
    p=bezier(top,(top[0]+60,top[1]-170),(top[0]+260,top[1]-120),(top[0]+260,top[1]+20))
    fuse(img,p,30,26)
    spark(img,p[-1],100,7)
    # Initiale
    m,bb=place('great-vibes-latin-400',980,cx-10,cy+30,(R*1.55,R*1.45))
    img.alpha_composite(gold_layer(m,bb[1],bb[3]))
    return img

for i,f in []:
    finish(f(),f'/tmp/cf/logo/kaboom-k-{i}.png')

def v4(scale=1.55, seed=7):
    img=Image.new('RGBA',(S,S),(0,0,0,0))
    cx,cy,R=1000,1150,520
    sh=Image.new('L',(S,S),0); ImageDraw.Draw(sh).ellipse([cx-R+20,cy-R+40,cx+R+20,cy+R+40],fill=170)
    img.paste((0,0,0,255),(0,0),sh.filter(ImageFilter.GaussianBlur(30)))
    ball=Image.new('RGBA',(S,S),(0,0,0,0)); bp=ball.load()
    hx,hy=cx-R*0.38,cy-R*0.42
    for y in range(cy-R,cy+R):
        for x in range(cx-R,cx+R):
            if (x-cx)**2+(y-cy)**2<=R*R:
                t=min(1,math.hypot(x-hx,y-hy)/(R*1.45))
                bp[x,y]=lerp((96,104,122),(14,15,22),t**0.8)+(255,)
    img.alpha_composite(ball)
    ring=Image.new('L',(S,S),0)
    ImageDraw.Draw(ring).ellipse([cx-R,cy-R,cx+R,cy+R],outline=255,width=34)
    img.alpha_composite(gold_layer(ring,cy-R,cy+R,outline=10))
    m,bb=place('great-vibes-latin-400',980,cx-10,cy+30,(R*scale,R*scale*0.94))
    t=tip(m)
    # Lunte wächst aus dem oberen Schwung des K
    p=bezier((t[0]-14,t[1]+16),(t[0]+90,t[1]-160),(t[0]+300,t[1]-200),(t[0]+330,t[1]-30))
    fuse(img,p,30,26)
    img.alpha_composite(gold_layer(m,bb[1],bb[3]))
    spark(img,p[-1],100,seed)
    return img
finish(v4(1.55),'/tmp/cf/logo/kaboom-k-3a.png')
finish(v4(2.05,11),'/tmp/cf/logo/kaboom-k-3b.png')
