"""FLEX's own icons, on a grid of 48. A body in one color, and a dot (or the handle of the dumbbell) in lime.
Run: icons.py <folder> writes the catalog that both apps use. icons.py <picture.png> draws an overview. Needs pillow."""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont
WHITE,LIME,GREY,BG,CARD=(245,245,245),(200,238,92),(154,154,162),(11,11,13),(31,30,36)
S=20 # drawing pixels for one grid step
class Icon:
    def __init__(s): s.m=Image.new('L',(48*S,48*S)); s.d=ImageDraw.Draw(s.m); s.l=Image.new('L',(48*S,48*S)); s.e=ImageDraw.Draw(s.l)
    def cap(s,a,b,ra,rb=None,v=255):
        rb=ra if rb is None else rb; n=60
        for i in range(n+1):
            t=i/n; x=a[0]+(b[0]-a[0])*t; y=a[1]+(b[1]-a[1])*t; r=ra+(rb-ra)*t
            s.d.ellipse([(x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S],fill=v)
    def limb(s,pts,rs,gap=0):
        if gap:
            for i in range(len(pts)-1): s.cap(pts[i],pts[i+1],rs[i]+gap,rs[i+1]+gap,0)
        for i in range(len(pts)-1): s.cap(pts[i],pts[i+1],rs[i],rs[i+1])
    def line(s,pts,w=3.4,v=255): # square ends, square corners
        q=[(x*S,y*S) for x,y in pts]
        for a,b in zip(q,q[1:]):
            L=math.dist(a,b); nx,ny=-(b[1]-a[1])/L*w*S/2,(b[0]-a[0])/L*w*S/2
            s.d.polygon([(a[0]+nx,a[1]+ny),(b[0]+nx,b[1]+ny),(b[0]-nx,b[1]-ny),(a[0]-nx,a[1]-ny)],fill=v)
        for x,y in q[1:-1]: r=w*S/2; s.d.ellipse([x-r,y-r,x+r,y+r],fill=v)
    def ring(s,c,r,w=3.4,a=0,b=360): s.d.arc([(c[0]-r-w/2)*S,(c[1]-r-w/2)*S,(c[0]+r+w/2)*S,(c[1]+r+w/2)*S],a,b,fill=255,width=int(w*S))
    def box(s,x,y,w,h,v=255): s.d.rectangle([x*S,y*S,(x+w)*S,(y+h)*S],fill=v)
    def dot(s,x,y,r=4.3,gap=1.2):
        s.d.ellipse([(x-r-gap)*S,(y-r-gap)*S,(x+r+gap)*S,(y+r+gap)*S],fill=0); s.e.ellipse([(x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S],fill=255)
    def turn(s,a,c=(24,24)): s.m=s.m.rotate(a,Image.BICUBIC,center=(c[0]*S,c[1]*S)); s.d=ImageDraw.Draw(s.m)
    def put(s,im,cx,cy,px):
        for m,c in((s.m,WHITE),(s.l,LIME)):
            q=m.resize((px,px),Image.LANCZOS); im.paste(c,(int(cx-px/2),int(cy-px/2)),q)
A=(2.0,1.7,1.35); L=(2.9,2.3,1.6); T=(3.7,3.0)
def lift():
    i=Icon(); i.limb([(4,8),(44,8)],(1,1)); 
    for x in(6.5,41.5): i.limb([(x,3.5),(x,12.5)],(1.7,1.7))
    i.limb([(20,20),(28,20)],(2.6,2.6)); i.limb([(24,21),(24,30)],(4.6,3.6))
    for k in(-1,1):
        i.limb([(24+k*4.5,19.5),(24+k*10,15.5),(24+k*9.5,8)],A); i.limb([(24+k*2,30.5),(24+k*6.5,36),(24+k*6,43.5)],L); i.limb([(24+k*6,43.7),(24+k*8.5,43.7)],(1.5,1.4))
    i.dot(24,12.3,4); return i
def run():
    i=Icon(); i.limb([(26.5,16),(18,16.5),(14,23.5)],A); i.limb([(21.5,27),(17,35),(7.5,37)],L)
    i.limb([(27,16.5),(22,27)],T); i.limb([(22.5,27.5),(31.5,31.5),(29,42)],L,.0); i.limb([(29,42.3),(32,42.3)],(1.5,1.3))
    i.limb([(28,16.5),(34,23),(40,19)],A); i.dot(32.3,8.3); return i
def stretch():
    i=Icon(); i.limb([(19.5,29),(12.5,38.5),(4,42.3)],L); i.limb([(22.5,18),(19.8,29)],T); i.limb([(20.5,29.5),(33,30.5),(32.5,42)],L); i.limb([(32.5,42.3),(37,42.3)],(1.6,1.3))
    i.limb([(23.5,17.5),(30.5,11.5),(33,3.5)],A); i.dot(22.8,9.3); return i
def pilates():
    i=Icon(); i.limb([(21,36),(31.5,25.5),(41.5,15)],L); i.limb([(13.8,22),(21,35)],T); i.limb([(14.5,21),(22,20.5),(29,18)],A); i.limb([(6,42.5),(42,42.5)],(1.1,1.1)); i.dot(10.3,12.7); return i
def yoga():
    i=Icon(); i.limb([(20.5,19),(27.5,19)],(2.7,2.7)); i.limb([(24,20),(24,32)],(4.4,3.9))
    for k in(-1,1): i.limb([(24+k*4.5,18.8),(24+k*11,26.5),(24+k*14.5,33)],A)
    i.limb([(24-2,34.5),(9,38.5),(23,42)],(3,2.4,1.7)); i.limb([(26,34.5),(39,38.5),(25,42)],(3,2.4,1.7)); i.dot(24,9.5); return i
def row():
    i=Icon(); i.limb([(4,42.5),(44,42.5)],(1.1,1.1)); i.ring((38.5,30),5.6,2.6); i.limb([(15.5,35.5),(25.5,27.5),(31,38)],L); i.limb([(12,21),(15,34.5)],T)
    i.limb([(12.5,20.5),(20.5,24.5),(28,21)],A); i.limb([(28,21),(37,25)],(.7,.7)); i.dot(12.5,11.8); return i
def bike():
    i=Icon()
    for x in(10,38): i.ring((x,35.5),6.7,2.4)
    i.limb([(10,35.5),(15.5,26),(33.5,26),(38,35.5)],(1,1,1,1)); i.limb([(33.5,26),(32.5,21.5),(36,21.5)],(1,1,1)); 
    i.limb([(17,21.5),(27,14.5)],(3.3,3.5)); i.limb([(17.5,22),(27,26.5),(23.5,37)],L,.9); i.limb([(23.5,37.3),(26.5,37.3)],(1.5,1.3)); i.limb([(27.5,15),(30,21),(35,21.3)],A); i.dot(33.5,8.2); return i
def wave(i,y):
    p=[(4+x*.25,y+1.5*math.sin(x*.25/40*2*math.pi*2.5)) for x in range(161)]
    for a,b in zip(p,p[1:]): i.cap(a,b,1.15)
def swim():
    i=Icon(); i.limb([(27,24.5),(15,28),(4.5,30)],(3.5,2.7,1.5)); i.limb([(26.5,23.5),(26,12.5),(37,11.5)],(2.3,1.9,1.4)); i.dot(34.5,23.5); wave(i,36.5); wave(i,42.5); return i
# objects: square ends, small openings, like cut paper. Only the dumbbell is round, as Dominic asked. The FLEX logo is the
# one with six sides, in app-icon.py.
def weights():
    """Four round plates and a lime handle."""
    i=Icon()
    for k in(-1,1):
        for near,far,half in((7.4,14,15.5),(15.8,20.2,10)): # from the middle, and half of the height
            x0,x1=sorted((24+k*near,24+k*far)); i.d.rounded_rectangle([x0*S,(24-half)*S,x1*S,(24+half)*S],(x1-x0)*S/2,fill=255)
    i.e.rounded_rectangle([18.4*S,20.6*S,29.6*S,27.4*S],1.1*S,fill=255); return i
def dumbbell():
    """The same in lines, in one color, for a tab that is not picked."""
    i=Icon(); w=2.6
    def ring(x0,y0,x1,y1,r): i.d.rounded_rectangle([(x0-w/2)*S,(y0-w/2)*S,(x1+w/2)*S,(y1+w/2)*S],(r+w/2)*S,outline=255,width=int(w*S))
    for k in(-1,1):
        x0,x1=sorted((24+k*13,24+k*20.6)); ring(x0,16,x1,32,2.2) # the small plate goes behind the large one
        x0,x1=sorted((24+k*8.6,24+k*16.2)); i.d.rounded_rectangle([x0*S,9.5*S,x1*S,38.5*S],3.2*S,fill=0); ring(x0,9.5,x1,38.5,3.2)
    for y in(21.2,26.8): i.box(16.6,y-w/2,14.8,w)
    return i
def kettle():
    i=Icon(); i.d.rounded_rectangle([12.5*S,4*S,35.5*S,30*S],7*S,fill=255); i.d.rounded_rectangle([17*S,8.5*S,31*S,30*S],3.5*S,fill=0)
    i.d.ellipse([10.5*S,17*S,37.5*S,44*S],fill=255); i.box(8,42,32,4,0); i.dot(24,30.5,4.2,1.3); return i
def watch():
    i=Icon(); i.ring((24,28),14.5,3.4,-35,285); i.box(18,4,12,3.4); i.box(22.3,7,3.4,5); i.box(22.3,17.5,3.4,8); i.dot(24,28,3.6,1); return i
def circuit():
    i=Icon(); i.ring((24,24),15.5,3.4,200,340); i.ring((24,24),15.5,3.4,20,160); 
    i.d.polygon([(x*S,y*S) for x,y in[(43.5,11),(43.5,23.5),(31.5,20)]],fill=255); i.d.polygon([(x*S,y*S) for x,y in[(4.5,37),(4.5,24.5),(16.5,28)]],fill=255); i.dot(24,24,3.8,0); return i
def court():
    i=Icon(); i.box(4,8,40,32); i.box(7.4,11.4,33.2,25.2,0); i.box(22.3,11,3.4,5.5); i.box(22.3,31.5,3.4,5.5)
    for x,o in((7,4),(33.6,36.600)): i.box(x,17,7.400,14); i.box(x if x<20 else x+3,20,4.400,8,0)
    i.dot(24,24,4,0); return i
def ell(i,rx,ry,w,cy=16):
    i.d.ellipse([(24-rx)*S,(cy-ry)*S,(24+rx)*S,(cy+ry)*S],fill=255); i.d.ellipse([(24-rx+w)*S,(cy-ry+w)*S,(24+rx-w)*S,(cy+ry-w)*S],fill=0)
def tennis():
    i=Icon()
    ell(i,10.5,13,3.2)
    m=Image.new('L',i.m.size); d=ImageDraw.Draw(m); d.ellipse([(24-9)*S,(16-11.5)*S,(24+9)*S,(16+11.5)*S],fill=255)
    g=Image.new('L',i.m.size); d=ImageDraw.Draw(g)
    for x in(20.2,24,27.8): d.rectangle([(x-.55)*S,2*S,(x+.55)*S,30*S],fill=255)
    for y in(9.5,13.8,18.1,22.4): d.rectangle([12*S,(y-.55)*S,36*S,(y+.55)*S],fill=255)
    i.m.paste(255,(0,0),Image.composite(g,Image.new('L',g.size),m)); i.line([(18.5,26.5),(24,33),(29.5,26.5)],2.6); i.box(22,32,4,14); i.turn(-38); i.dot(38.5,38.5,4); return i
def padel():
    i=Icon(); ell(i,11,12.5,3.4,15.5); i.line([(17.5,25.500),(22,34)],3); i.line([(30.5,25.500),(26,34)],3)
    for x,y in((20.5,12),(27.5,12),(24,16.500),(20.5,21),(27.5,21)): i.d.ellipse([(x-1.350)*S,(y-1.350)*S,(x+1.350)*S,(y+1.350)*S],fill=255)
    i.box(21.7,33,4.6,12); i.turn(-38); i.dot(38.5,38.5,4); return i
def pickle():
    i=Icon(); i.d.rounded_rectangle([13.5*S,2.5*S,34.5*S,29.5*S],7*S,fill=255); i.d.rounded_rectangle([16.9*S,5.9*S,31.1*S,26.1*S],4*S,fill=0); i.box(21.7,28,4.6,16); i.turn(-38); i.dot(38.5,38.5,4); return i
def sticker():
    """A face on a sticker whose corner comes loose. For a button, so in one color and as thin as Apple's symbols."""
    i=Icon(); w=1.6; lo,hi,r,cut=5.5,42.5,10.5,27.5
    arc=lambda x,y,r,a,b:[(x+r*math.cos(math.radians(a+(b-a)*k/40)),y+r*math.sin(math.radians(a+(b-a)*k/40))) for k in range(41)]
    edge=[(cut,hi)]+arc(lo+r,hi-r,r,90,180)+arc(lo+r,lo+r,r,180,270)+arc(hi-r,lo+r,r,270,360)+[(hi,cut)] # all but the loose corner
    for a,b in zip(edge,edge[1:]): i.cap(a,b,w)
    fold=[(hi,cut)]+arc(cut+6.5,cut+6.5,6.5,270,180)+[(cut,hi)]
    for a,b in zip(fold,fold[1:]): i.cap(a,b,w)
    i.cap((hi,cut),(cut,hi),w)
    for x in(17.5,30.5): i.cap((x,18.2),(x,19.4),2.1)
    smile=arc(24,21.5,9.6,150,72) # it ends before the fold
    for a,b in zip(smile,smile[1:]): i.cap(a,b,w)
    return i
F=[('Lift',lift),('Run',run),('Stretch',stretch),('Pilates',pilates),('Recovery',yoga),('Row',row),('Bike',bike),('Swim',swim)]
O=[('Weights',weights),('Hybrid',kettle),('HIIT',watch),('Circuit',circuit),('Sport',court),('Tennis',tennis),('Padel',padel),('Pickleball',pickle)]
# The ones that FLEX shows today. The rest wait for their sports.
USED={'weights':weights,'hybrid':kettle,'sport':court,'stretch':stretch,'pilates':pilates,'recovery':yoga,'hiit':watch,'run':run,'circuit':circuit,'row':row,'bike':bike,'sticker':sticker,'dumbbell':dumbbell}
def export(folder):
    info={'info':{'author':'xcode','version':1}}
    os.makedirs(folder,exist_ok=True); json.dump(info,open(f'{folder}/Contents.json','w'))
    for name,make in USED.items():
        i=make()
        for part,mask in(('',i.m),('-mark',i.l)):
            if not mask.getbbox(): continue # nothing in lime
            to=f'{folder}/icon-{name}{part}.imageset'; os.makedirs(to,exist_ok=True)
            m=mask.resize((144,144),Image.LANCZOS); p=Image.new('LA',(144,144),0); p.putalpha(m); p.save(f'{to}/icon.png',optimize=True)
            json.dump({'images':[{'filename':'icon.png','idiom':'universal'}],**info,'properties':{'template-rendering-intent':'template'}},open(f'{to}/Contents.json','w'),indent=2)
if __name__=='__main__' and not sys.argv[1].endswith('.png'): export(sys.argv[1])
elif __name__=='__main__':
    f=lambda n,i=0: ImageFont.truetype('/System/Library/Fonts/HelveticaNeue.ttc',n,index=i)
    W,H=1240,1500; im=Image.new('RGB',(W,H),BG); d=ImageDraw.Draw(im)
    d.text((40,34),'FLEX icons',font=f(42,10),fill=WHITE); d.text((40,92),'Large, then at the size of a list and of the Watch’s week.',font=f(23),fill=GREY)
    y=150
    for title,group in(('Body motion',F),('Things',O)):
        d.text((40,y),title,font=f(28,10),fill=LIME); y+=50
        for n,(name,make) in enumerate(group):
            x=40+n%4*292; yy=y+n//4*296; d.rounded_rectangle([x,yy,x+276,yy+280],26,fill=CARD); i=make(); i.put(im,x+100,yy+102,156); i.put(im,x+228,yy+72,48); i.put(im,x+228,yy+138,30)
            d.text((x+138,yy+232),name,font=f(26,10),fill=WHITE,anchor='mm')
        y+=2*296+20
    im.save(sys.argv[1])
