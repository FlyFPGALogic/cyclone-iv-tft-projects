"""Local USB-Blaster transport, only for sd_bridge.sof."""
import struct, zlib, subprocess, re, time, socket, secrets, os
from pathlib import Path
from contextlib import contextmanager

BASE = Path(__file__).resolve().parent
STP = r"D:\quartus\quartus\bin64\quartus_stp.exe"
def require(ok, message):
    if not ok:
        raise RuntimeError(message)

# Token bit 7: repeat one byte. Low 7 bits: count - 1.
runs = re.compile(rb"(.)\1{2,127}", re.S)
def compress(data):
    out = bytearray()
    def literal(a,b):
        for i in range(a,b,128):
            part = data[i:min(i+128,b)]
            out.append(len(part)-1)
            out.extend(part)
    p = 0
    for m in runs.finditer(data):
        literal(p,m.start())
        out.extend((127+len(m[0]),data[m.start()]))
        p=m.end()
    literal(p,len(data))
    return bytes(out)

class Card:
    def __init__(self):
        with socket.socket() as server:
            server.bind(("127.0.0.1",0))
            server.listen(1)
            server.settimeout(20)
            token=secrets.token_hex(24)
            env=dict(os.environ,TFT_PORT=str(server.getsockname()[1]),TFT_TOKEN=token)
            with (BASE/"link.log").open("w") as log:
                self.proc=subprocess.Popen([STP,"-t","link.tcl"],cwd=BASE,env=env,
                    stdout=log,stderr=subprocess.STDOUT)
            self.conn,_=server.accept()
            self.conn.settimeout(20)
            self.stream=self.conn.makefile("r",encoding="ascii",errors="replace")
            require(self.stream.readline().strip()==token,"controller identity")
        s=self.exchange(None)[0]
        require(s[:8]=="53444233" and s[10:12].lower() in ("00","e3","e4"),"Bridge not ready: "+s)
        self.seq=int(s[8:10],16)
    def close(self):
        if self.proc.poll() is None:
            self.conn.sendall(b"quit\n")
            self.proc.wait(timeout=15)
        self.stream.close()
        self.conn.close()
    def exchange(self, cmd):
        if cmd:
            self.conn.sendall((cmd+"\n").encode())
        for line in self.stream:
            if line.startswith("OK "):
                return line.split()[1:]
            if line.startswith("FAIL") or line.startswith("Error"):
                raise RuntimeError(line)
        raise RuntimeError("JTAG disconnected")
    def command(self,lba,n,payload=None,crc=0,return_data=True):
        require(0<=lba<=0xffffffff and 1<=n<=64, "range")
        self.seq=(self.seq+1)&255
        packet=struct.pack(">HBBBBHIII",0xb173,0x52 if payload is None else 0xa6,
            self.seq,n,255-n,0xc59a,lba,lba^0xffffffff,crc)
        s,*rest=self.exchange("%s %s %d"%(packet.hex(),"-" if payload is None else payload[::-1].hex(),512*n if return_data else 0))
        require(s[:8]=="53444233" and int(s[8:10],16)==self.seq and s[10:12]=="00"
            and int(s[12:16],16)==n*512,f"block {lba} status {s}")
        readcrc=int(s[16:],16)
        if return_data:
            block=bytes.fromhex(rest[0])[::-1]
            require(len(block)==n*512 and zlib.crc32(block)==readcrc,
                f"JTAG read CRC mismatch {lba} {s} length {len(block)}")
            return block
        return readcrc
    def read(self,lba,n=1):
        require(1<=n<=8,"readback buffer")
        return self.command(lba,n)
    def check(self,lba,n):
        return self.command(lba,n,return_data=False)
    def put(self,lba,data,packed=None):
        require(0<lba and 0<len(data)<=32768 and len(data)%512==0,"block size")
        if packed is None: packed=compress(data)
        require(0<len(packed)<=8192,"payload size")
        crc=zlib.crc32(data)
        require(self.command(lba,len(data)//512,packed,crc,False)==crc,"readback CRC")
@contextmanager
def link():
    c=Card()
    try: yield c
    finally: c.close()

u16=lambda b,p:struct.unpack_from("<H",b,p)[0]
u32=lambda b,p:struct.unpack_from("<I",b,p)[0]
if __name__=="__main__":
    with link() as c:
        m=c.read(0)
        print("Sector 0 signature",m[510:].hex(),"type",m[450],"offset",u32(m,454),"sector size",u16(m,11))
        start=0 if u16(m,11)==512 and m[13] and m[16] in [1,2] else u32(m,454)
        b=c.read(start)
        print("BPB",b[3:8],u16(b,11),b[13],u16(b,14),b[16],u32(b,32),u32(b,36),u32(b,44),b[82:90])
        require(b[510:]==b"\x55\xaa" and u16(b,11)==512 and b[13]>0,"unrecognized")
        root=start+u16(b,14)+b[16]*u32(b,36)+(u32(b,44)-2)*b[13]
        sector=c.read(root)
        print("Root sector",root,"entry types",[(sector[i],sector[i+11],sector[i:i+11]==b"VIDEO   BIN") for i in range(0,512,32)])
        require(c.read(root,8)[:512]==sector,"root read repeat")
        print("Readback OK")
