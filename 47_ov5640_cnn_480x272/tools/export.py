"""Export ROMs and compare quantized predictions against MNIST test labels."""
from train import load, conv, np, Path

def save(name, data, width):
    with open(name, 'w') as f:
        for value in data.ravel():
            print(f'{int(value) % (16**width):0{width}x}',file=f)

def infer(x, params):
    # Float32 represents every integer accumulator in this network exactly.
    a = x.astype('f')[:,:,:,None]
    for i,k in enumerate([3,4]):
        a,_ = conv(a,*params[2*i:2*i+2],k)
        shift = [512,128][i]
        a = ((a+shift//2)//shift).clip(0,255)
    return (a.reshape(len(x),300) @ params[4]+params[5]).astype('i')

def read_rom():
    p = []
    w = np.loadtxt('quartus_prj/weights.hex',converters=lambda s:int(s,16),dtype='i')
    b = np.loadtxt('quartus_prj/bias.hex',converters=lambda s:int(s,16),dtype='i')
    w = (w+128)%256-128
    b = (b+8388608)%16777216-8388608
    for n,c in [(9,6),(96,12),(300,10)]:
        p.extend([w[:n*c].reshape(c,n).T.astype('f'),b[:c].astype('f')])
        w,b = w[n*c:],b[c:]
    return p

if __name__ == '__main__':
    import sys
    if '--check' not in sys.argv:
        net = np.load('.cache/net.npz')
        weights,bias = [],[]
        scale = 255.
        for i,(gain,shift) in enumerate([(64,512),(64,128),(96,1)]):
            scale *= gain
            weights.append(np.rint(net[f'arr_{2*i}'].T*gain).clip(-127,127).ravel())
            bias.append(np.rint(net[f'arr_{2*i+1}']*scale))
            scale /= shift
        save('quartus_prj/weights.hex',np.concatenate(weights),2)
        save('quartus_prj/bias.hex',np.pad(np.concatenate(bias),(0,4)),6)
    ds = load()
    x,y = ds['x_test'],ds['y_test']
    p = read_rom()
    z = np.vstack([infer(a,p) for a in np.split(x,100)])
    print('MNIST top-1:',(z.argmax(1)==y).sum(),'/',len(y))
    ids = [np.where(y==i)[0][0] for i in range(10)]
    save('sim/digits.hex',x[ids],2)
    save('sim/scores.hex',z[ids],6)
    print('first of each class:',z[ids].argmax(1))
    print('median margin:',np.median(np.diff(np.sort(z)[:,-2:],axis=1)))

