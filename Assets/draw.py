"""Original pixel tiles for the office. No external files or libraries."""
import struct,zlib,random,math,os
from functools import lru_cache
os.makedirs('.build/art',exist_ok=True)
random.seed(20)
def start(w,h):
 global W,H,p
 W,H=w,h
 p=[bytearray(w*4) for _ in range(h)]
@lru_cache(None)
def ink(color):return bytes.fromhex(color+('ff' if len(color)==6 else ''))
def r(x,y,w,h,c):
 a,b=max(0,x),min(W,x+w)
 if a>=b:return
 line=ink(c)*(b-a)
 for i in range(max(y,0),min(y+h,H)):p[i][4*a:4*b]=line
def disk(x,y,radius,c):
 for d in range(-radius,radius+1):
  w=int((radius*radius-d*d)**.5+.45)
  r(x-w,y+d,2*w+1,1,c)
def box(x,y,w,h,c,k=2):
 r(x+k,y,w-2*k,h,c);r(x,y+k,w,h-2*k,c);r(x+1,y+1,w-2,h-2,c)
def save(name,scale=1):
 n=lambda i:struct.pack('>I',i)
 def chunk(t,x):return n(len(x))+t+x+n(zlib.crc32(t+x))
 buf=b''.join((b'\0'+b''.join(row[j:j+4]*scale for j in range(0,len(row),4)))*scale for row in p)
 open('.build/art/'+name+'.png','wb').write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',n(W*scale)+n(H*scale)+bytes([8,6,0,0,0]))+chunk(b'IDAT',zlib.compress(buf,9))+chunk(b'IEND',b''))
navy='283653'; blue='415471'; pale='d4e5ef'; white='fffdf3'; gold='ffc357';green='388273';teal='59b68c';lime='9bda81';wood='c38251';peach='ffd592'
start(540,216)
r(0,0,540,80,'ffe5b9')
for y in range(0,70,7):r(0,y,540,1,'f7dcaf')
r(0,0,540,4,'daa47a');r(0,4,540,2,'efc394')
r(0,70,540,10,'bd8060');r(0,70,540,2,'ffce85');r(0,78,540,2,'9f6b55')
for i,y in enumerate(range(80,H,9)):
 r(0,y,W,9,'d99e6d')
 for x in range(-66+i*29%66,W,66):
  r(x,y,65,8,random.choice(['f7c687','efb87a','f6bf80','f9c88c']))
  r(x,y,65,1,'ffdaa0')
  for j in range(3):r(x+random.randrange(48),y+random.randint(2,7),random.randrange(3,17),1,'e8ac71')
for x in [57,327]:
 r(x-3,7,162,63,'dda67b');r(x-1,8,158,58,blue);r(x+2,11,152,52,'84cff9')
 for y,c in [(21,'93d9ff'),(31,'a6e2fc'),(39,'c4f1ff')]:r(x+2,y,152,63-y,c)
 for j in range(5):
  k=x+random.randint(11,134);y=random.randint(15,35)
  r(k-8,y,19,3,white);r(k-4,y-2,11,3,white);r(k,y-4,5,4,white)
 for j in range(2):
  for k in range(x+2,x+143,11):
   y=random.randint(30,53)+j*7
   r(k,y,10,63-y,['87bade','6294be'][j]);r(k+1,y-2,6,2,['87bade','6294be'][j])
   for v in range(y+2,61,4):
    for u in range(3):r(k+1+3*u,v,2,2,random.choice(['b4dcf0','7bacca','ffefba']))
 for k in range(x+6,x+152,8):
  y=random.randint(53,61)
  disk(k,y,6,teal);disk(k-2,y-2,4,lime);disk(k+3,y+4,6,green)
 for j in range(3):
  for k in range(30):
   r(x+20+49*j-k//2,13+k,5,1,'c7eeff');r(x+27+49*j-k//2,13+k,2,1,'c7eeff')
 for k in [x+50,x+102]:
  r(k,10,4,54,blue);r(k,10,1,54,white)
 r(x,24,156,3,blue);r(x,24,156,1,white)
 r(x-4,63,164,5,wood);r(x-4,63,164,2,white)
 for y in [8,11,14]:r(x-2,y,160,2,'efaf61');r(x-2,y,160,1,'ffd986')
 r(x+151,14,1,18,white);r(x+150,30,3,4,white)
# Framed landscape
r(230,13,64,46,'db9f70');r(228,11,64,46,'975946');r(230,13,60,42,white);r(233,16,54,36,'ffc57c')
disk(269,28,8,'ff7855');r(233,32,54,19,'ffad70')
for i in range(54):
 y=int(33+4*math.cos(i*.22));r(233+i,y,1,52-y,'a38091')
 y=int(39+4*math.sin(i*.15));r(233+i,y,1,52-y,'526482')
 y=int(44+4*math.sin(i*.12-2));r(233+i,y,1,52-y,'254f60')
for x in [236,241,247,282]:
 for h in range(14):r(x-h//4,35+h,1+2*(h//4),1,'254f60')
disk(309,26,10,blue);disk(309,26,8,white);r(309,21,1,6,navy);r(309,26,5,1,navy);disk(309,26,1,'f36c55')
def plant(x,y,s):
 for i in range(8):
  a=i*2.39
  u=int(s*math.sin(a)*.67);v=int(s*(1.3+math.cos(a)*.6))
  for j in range(v):r(x+int(u*j/v),y-j,2,1,green)
  disk(x+u,y-v,s//3+1,green);disk(x+u-1,y-v-1,s//4+1,[teal,lime][i%2])
 box(x-s//2-1,y,s+3,s,'ab5e46');r(x-s//2,y,s-1,s-2,'eb8250');r(x-s//2,y,2,s-2,'ffb668');r(x-s//2-2,y-1,s+5,3,'ff9b60')
def books(x,y,n):
 for i in range(n):
  h=random.randint(8,15)
  r(x+4*i,y-h,3,h,random.choice([blue,'dc7056',teal,white,'72a6df',gold]))
  r(x+4*i,y-h+2,3,1,peach)
for x in [6,490]:
 r(x+2,17,44,68,'aa6b52');r(x,16,44,66,'934f41');r(x+2,18,40,59,'733f3b')
 for y in [16,36,55,77]:
  r(x,y,44,3,'ce8254');r(x,y,44,1,'ffbe78')
 books(x+4,36,6);books(x+18,55,6)
 r(x+29,25,11,11,pale);r(x+32,28,5,2,blue)
 for k in range(2):
  r(x+2+k*20,59,19,17,'e59b5a');r(x+9+k*20,62,5,2,'975449')
 plant(x+9,49,5);plant(x+24,12,4)
for x in [92,387,180,462]:
 plant(x,56,7)
# Pendant lights
for x in [67,203,337,473]:
 r(x,0,2,25,navy);r(x-2,23,6,4,blue)
 disk(x,31,5,'ffe483');disk(x,30,4,'ffffe6')
 for j in range(7):r(x-3-j,25+j,8+j*2,1,blue if j<5 else navy)
 r(x-9,32,20,1,gold)
for x in [24,514]:
 box(x-21,116,43,9,'c88a5d');plant(x,100,20)
# Woven rugs under long shared tables
for y in [94,169]:
 box(55,y+4,430,36,'b97c5d')
 box(54,y+2,430,36,'598a99')
 box(56,y+4,426,32,'80b9bb')
 box(58,y+6,422,28,'659fa8')
 for x in range(61,477,6):
  for k in range(9,34,6):r(x,k+y,2,1,'77afb0')
 for x in [109,270,431]:
  box(x-34,y+19,68,6,'477389')
  for k in [x-42,x+37]:
   r(k,y,6,22,navy);r(k,y+2,2,19,blue)
  r(x-43,y+1,86,8,wood);r(x-43,y+2,86,4,'a35c49')
  r(x-48,y-5,96,7,'af634a');r(x-48,y-7,96,7,peach);r(x-48,y-1,96,2,'fff2b7')
  r(x-8,y-10,16,2,blue);r(x-2,y-16,4,7,navy)
  box(x-18,y-32,36,22,navy)
  r(x-16,y-30,32,17,'304875');r(x-16,y-30,32,1,'668bc2')
  for i in range(10):r(x-14+i,y-29,1,12-i,'3b588b')
  r(x+13,y-12,2,1,lime)
  r(x-13,y-6,26,4,blue)
  for k in range(11):r(x-11+2*k,y-5,1,2,pale)
  box(x+16,y-6,4,4,white,1)
  plant(x-35,y-16,8)
  r(x+34,y-12,5,5,wood);r(x+35,y-11,3,3,peach)
  box(x+27,y-14,9,8,'e36349',1);r(x+27,y-14,9,2,white);r(x+28,y-12,2,5,'ff9970')
  r(x-2,y+14,4,11,navy);r(x-12,y+23,24,3,navy)
  for q in [-12,10]:r(x+q,y+25,3,3,navy)
  box(x-15,y+9,30,10,navy);box(x-13,y+8,26,7,'556887')
  box(x-13,y-3,26,19,navy);box(x-11,y-1,22,14,'42597a');r(x-9,y,18,2,'607aa0')
# Lounge and water cooler
for x in [8,498]:
 box(x,153,34,38,'a85843');box(x+1,151,32,31,'ed9241');box(x+3,151,28,18,gold)
 box(x+6,155,15,14,white);r(x+9,158,9,8,'ef8057')
 box(x+5,169,24,10,'ffcf64')
 for k in [x-2,x+27]:box(k,166,9,19,'d16b40');box(k,165,9,14,'ffaf41')
 for k in [x+3,x+27]:r(k,191,4,4,navy)
for x in [190,350]:
 box(x-14,187,29,6,'b8805b')
 plant(x,170,17)
save('office')
save('preview',2)
for i,hair in enumerate(['55372f','ec9556','2c263b','874834','393447','a4643f']):
 start(42,48)
 skin=['ffd09d','ffcb99','bd774c','ecad79','ffdab7','d69264'][i]
 shirt=['4c88ff','e67b55','57bb9e','b384da','f2af42','64acd4'][i]
 box(6,23,30,18,shirt);r(15,19,12,8,skin);box(9,5,24,19,skin);box(7,13,28,7,skin)
 box(8,2,26,18,hair);r(11,0,17,4,hair)
 if i%2:box(8,10,26,17,hair);box(15,18,12,14,hair)
 if i in (0,3):box(13,0,22,8,hair);r(9,7,4,5,'75483c')
 if i in (2,4):box(5,9,4,10,blue);box(33,9,4,10,blue);r(9,6,24,2,blue)
 box(8,27,26,19,navy);box(10,29,22,14,'42597a');r(12,30,18,2,'607aa0')
 save('person'+str(i))
start(64,64)
for y in range(4,60):
 k=int(13-(169-max(0,17-y,y-46)**2)**.5)
 r(4+k,y,56-2*k,1,'%02x%02xff'%(79-y//2,140-y))
for x,y,w,h in [(16,23,32,21),(20,19,24,5),(24,15,16,4),(12,27,4,17),(48,27,4,17),(16,44,8,4),(40,44,8,4),(28,44,8,4)]:r(x,y,w,h,white)
for x in [22,36]:r(x,28,6,9,'173ea5')
save('mark',4)
save('icon',16)
