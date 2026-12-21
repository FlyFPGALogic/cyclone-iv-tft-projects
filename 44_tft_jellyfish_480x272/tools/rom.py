from math import cos,sin,pi
from pathlib import Path

def rom(name,n,func):
    with (Path(__file__).resolve().parents[1]/'quartus_prj'/name).open('w') as f:
        for i in range(n):
            f.write(f'{func(i):x}\n')

def pair(i):
    k=8*cos(i*pi/2048)
    return ((round(k*1024)&32767)<<14)|(round(sin(k)*4096)&16383)

# Turbo RGB samples at equal intervals, interpolated into RGB666.
anchors="30123b 4040a2 466be3 4193fe 28bceb 18decd 32f298 70fd5f a4fc3c c8ef34 e1dd37 f7c932 fea732 f7811e e9580b d63506 b51b01 900d00 7a0403".split()
def color(i):
    x=i*(len(anchors)-1)/255
    j=min(int(x),len(anchors)-2)
    a,b=map(bytes.fromhex,anchors[j:j+2])
    r,g,b=[round((v+(w-v)*(x-j))*63/255) for v,w in zip(a,b)]
    return r*4096+g*64+b

rom('pair.hexdata',2048,pair)
rom('sin.hexdata',1024,lambda i:round(4096*sin(i*pi/512))&16383)
rom('inv.hexdata',1024,lambda i:round(16384/(1+i/128)))
rom('color.hexdata',256,color)
