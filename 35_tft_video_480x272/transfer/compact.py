"""Lossless per-frame byte runs. TFT2 preserves every 2-bit pixel of TFT1."""
import struct, hashlib, sys
from card import BASE, compress, require

def expand(payload):
    buf=bytearray()
    i=1
    while len(buf)<24300:
        t=payload[i]
        i+=1
        size=(t&127)+1
        if t&128:
            buf.extend(payload[i:i+1]*size)
            i+=1
        else:
            buf.extend(payload[i:i+size])
            i+=size
    require(len(buf)==24300 and not any(payload[i:]),"bad compressed packet")
    return bytes(buf)

def convert(raw):
    n,w,h=struct.unpack_from("<HHH",raw,4)
    require(raw[:4]==b"TFT1" and (w,h)==(360,270) and len(raw)==512+n*24576,"TFT1 dimensions")
    result=bytearray(512)
    result[:10]=b"TFT2"+raw[4:10]
    for off in range(512,len(raw),24576):
        data=raw[off:off+24300]
        payload=compress(data)
        sectors=(len(payload)+512)//512
        require(1<=sectors<=48,"packet too long")
        packet=bytes([sectors])+payload+bytes(sectors*512-1-len(payload))
        require(expand(packet)==data,"encoding mismatch")
        result+=packet
    struct.pack_into("<I",result,10,len(result))
    return result

if __name__=="__main__":
    data=(BASE.parent/"sdcard/VIDEO.BIN").read_bytes()
    require(hashlib.sha256(data).hexdigest()=="c402aae0e30f485c1202beb3647bc2085330c8b343e5fc9998900c312095533a","Unexpected source")
    result=convert(data)
    out=BASE.parent/"board/VIDEO.BIN"
    out.parent.mkdir(exist_ok=True)
    out.write_bytes(result)
    print("PASS: 6573/6573 frames verified losslessly",len(result),hashlib.sha256(result).hexdigest())
