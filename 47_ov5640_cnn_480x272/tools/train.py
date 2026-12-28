"""Train from Keras mnist.npz, no framework dependency. Run from project root."""
import os
os.environ['OPENBLAS_NUM_THREADS'] = '1'
import argparse
from pathlib import Path
import hashlib
import numpy as np
from numpy.lib.stride_tricks import sliding_window_view

rng = np.random.default_rng(47)

def load():
    f = Path('.cache/mnist.npz')
    assert hashlib.sha256(f.read_bytes()).hexdigest() == '731c5ac602752760c8e48fbffcf8c3b850d9dc2a2aedcf2cc48468fc17b673d1'
    return np.load(f)

# NHWC; the second layer traverses a 4x4 patch, channels innermost.
def conv(x, w, b, k):
    n, h, _, c = x.shape
    s = h-k+1
    col = sliding_window_view(x, (k,k), axis=(1,2)).transpose(0,1,2,4,5,3).reshape(n*s*s,-1)
    y = (col @ w + b).reshape(n,s//2,2,s//2,2,-1)
    m = y.max(axis=(2,4)).clip(min=0)
    def grad(d, propagate):
        mask = (y == m[:,:,None,:,None,:])
        z = (mask * (d*(m>0))[:,:,None,:,None,:]).reshape(n*s*s,-1)
        dx = None
        if propagate:
            patches = (z @ w.T).reshape(n,s,s,k,k,c)
            dx = np.zeros_like(x)
            for i in range(k):
                for j in range(k):
                    dx[:,i:i+s,j:j+s] += patches[:,:,:,i,j]
        return dx, col.T @ z, z.sum(0)
    return m, grad

def train(epochs):
    ds = load()
    x, labels = ds['x_train'], ds['y_train']
    def layer(n, m):
        return [rng.normal(0,(2/n)**0.5,(n,m)).astype('f'), np.zeros(m,'f')]
    p = layer(9,6)+layer(96,12)+layer(300,10)
    mom = [np.zeros_like(w) for w in p]
    var = [np.zeros_like(w) for w in p]
    step = 0
    for e in range(epochs):
        correct = 0
        for ids in np.array_split(rng.permutation(len(x)), 400):
            n = len(ids)
            # Small shifts, stroke thickness and illumination changes.
            a = x[ids].astype('f')/255
            dy, dx = rng.integers(-2,3,(2,n,1,1))
            ij = np.arange(28)
            a = a[np.arange(n)[:,None,None],(ij[:,None]+dy)%28,(ij+dx)%28]
            thick = np.maximum.reduce([np.roll(a,i,axis=j) for i,j in [(1,1),(1,2),(-1,1),(-1,2)]])
            a += (thick-a)*rng.uniform(0,.55,(n,1,1))
            a *= rng.uniform(.72,1.36,(n,1,1))
            a = a.clip(0,1)
            u, g1 = conv(a[:,:,:,None],*p[:2],3)
            v, g2 = conv(u,*p[2:4],4)
            flat = v.reshape(n,-1)
            z = flat @ p[4]+p[5]
            correct += (z.argmax(1)==labels[ids]).sum()
            dz = np.exp(z-z.max(1,keepdims=True))
            dz /= dz.sum(1,keepdims=True)
            dz[np.arange(n), labels[ids]] -= 1
            dz /= n
            du, dw2, db2 = g2((dz @ p[4].T).reshape(v.shape),True)
            _, dw1, db1 = g1(du,False)
            step += 1
            rate = (.003 if e<epochs*.7 else .0008)*(1-.999**step)**.5/(1-.9**step)
            for i, g in enumerate([dw1,db1,dw2,db2,flat.T @ dz,dz.sum(0)]):
                mom[i] = .9*mom[i]+.1*g
                var[i] = .999*var[i]+.001*g*g
                p[i] -= rate*mom[i]/(np.sqrt(var[i])+1e-8)
        np.savez('.cache/net.npz',*p)
        print(e+1,correct/len(x),[round(float(abs(w).max()),3) for w in p],
              'activation max',u.max(),v.max(), flush=True)

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--epochs',type=int,default=10)
    train(parser.parse_args().epochs)
