"""Original, sample-based chamber instruments for the capsule reveal. NumPy only."""
from pathlib import Path
import struct
import numpy as np

RATE=44100
NAMES=['Velvet Strings','Pearl Harp','Glass Keys']
ROOTS=[[48,60,72],[55,67,79],[72,84,96]]
BANK=Path(__file__).with_name("CapsuleChamber.sf2")

def voice(kind,key):
    rng=np.random.default_rng(1200+key+kind*128)
    t=np.arange(round([3.5,2.7,2.25][kind]*RATE))/RATE
    f=440*2**((key-69)/12)
    x=np.zeros_like(t)
    if kind==0:
        # Independent bow drift and vibrato; each partial shares its player's phase.
        for cents in [-6.4,-2.5,0,3.2,6.0]:
            vib=np.sin(2*np.pi*t*rng.uniform(4.4,5.8)+rng.uniform(0,6))*np.minimum(1,t*2)
            drift=np.sin(2*np.pi*t*rng.uniform(.26,.53)+rng.uniform(0,6))
            phase=np.cumsum(f*2*np.pi/RATE*2**((cents+vib*4+drift*2.8)/1200))
            for h in range(1,13):
                amp=(1+.16*np.sin(2*np.pi*t*rng.uniform(.3,1.2)+h))/(h**1.12)
                amp*=np.exp(-((h*f)/3100)**2)
                x+=amp*np.sin(phase*h+rng.uniform(0,6.28))
        x*=(1-np.exp(-t/.091))*np.minimum(1,(t[-1]-t)/.56)
    elif kind==1:
        # Plucked string splits into two polarizations, with quicker upper decay.
        for n in range(1,16):
            freq=f*n*(1+.000094*n*n)
            if freq>12000: break
            phase=2*np.pi*freq*t
            x+=np.sin(n*.69)*np.exp(-t*(1.65+.47*n))*(
                np.sin(phase)+.48*np.sin(phase*1.0018))/(n**1.24)
        x*=(1-np.exp(-t/.002))
    else:
        for ratio,amp,tau in [(1,1,.48),(1.003,.45,.35),(2.012,.29,.23),
                              (2.731,.15,.07),(4.09,.12,.10),(5.83,.059,.04)]:
            if f*ratio<14500:
                x+=amp*np.sin(2*np.pi*f*ratio*t)*np.exp(-t/tau)
        x*=1-np.exp(-t/.0035)
    x*=np.minimum(1,(t[-1]-t)/.06)
    return np.rint(x*(30000/np.max(abs(x)))).astype("<i2").tobytes()

def pack(fmt,*args):
    return struct.pack("<"+fmt,*args)

def chunk(tag,b):
    return tag.encode()+pack("I",len(b))+b+bytes(len(b)%2)

def build(path=BANK):
    # SF2.01 with one preset per instrument and three one-shot key zones.
    info=chunk("LIST",b"INFO"+chunk("ifil",pack("HH",2,1))+chunk("isng",b"EMU8000\0")+
               chunk("INAM",b"Capsule Chamber\0")+chunk("IENG",b"LotteryStudio\0"))
    table={k:bytearray() for k in "phdr pbag pmod pgen inst ibag imod igen shdr".split()}
    pcm=bytearray()
    for preset,(name,roots) in enumerate(zip(NAMES,ROOTS)):
        table["phdr"]+=pack("20sHHHIII",name.encode(),preset,0,preset,0,0,0)
        table["pbag"]+=pack("HH",preset,0)
        table["pgen"]+=pack("HH",41,preset)
        table["inst"]+=pack("20sH",name.encode(),len(table["ibag"])//4)
        for j,key in enumerate(roots):
            lo=0 if j==0 else key-6
            hi=127 if j==2 else key+5
            table["ibag"]+=pack("HH",len(table["igen"])//4,0)
            table["igen"]+=pack("HBB",43,lo,hi)+pack("Hh",38,-1800)+pack("HH",53,preset*3+j)
            start=len(pcm)//2
            pcm+=voice(preset,key)
            end=len(pcm)//2
            pcm+=bytes(92)
            table["shdr"]+=pack("20sIIIIIBbHH",f"{name} {key}".encode(),start,end,start+12,end-12,RATE,key,0,0,1)
    table["phdr"]+=pack("20sHHHIII",b"EOP",0,0,len(NAMES),0,0,0)
    table["inst"]+=pack("20sH",b"EOI",len(table["ibag"])//4)
    for p in "pi":
        table[p+"bag"]+=pack("HH",len(table[p+"gen"])//4,0)
        table[p+"gen"]+=bytes(4)
        table[p+"mod"]+=bytes(10)
    table["shdr"]+=b"EOS"+bytes(43)
    pdta=chunk("LIST",b"pdta"+b"".join(chunk(tag,b) for tag,b in table.items()))
    path.write_bytes(chunk("RIFF",b"sfbk"+info+chunk("LIST",b"sdta"+chunk("smpl",pcm))+pdta))

def load(path=BANK):
    """Read only our generated one-shot layout, not arbitrary external SF2 files."""
    b=path.read_bytes()
    assert b[:4]==b"RIFF" and b[8:12]==b"sfbk" and len(b)==8+struct.unpack_from("<I",b,4)[0]
    def blocks(data):
        i=0
        while i<len(data):
            tag,n=struct.unpack_from("<4sI",data,i)
            yield tag,data[i+8:i+8+n]
            i+=8+n+(n%2)
    _,sdta,pdta=[v for k,v in blocks(b[12:]) if k==b"LIST"]
    samples=np.frombuffer(dict(blocks(sdta[4:]))[b"smpl"],"<i2")/32768.
    tables=dict(blocks(pdta[4:]))
    records=list(struct.iter_unpack("<20sIIIIIBbHH",tables[b"shdr"]))
    assert len(records)==10 and records[-1][0].startswith(b"EOS")
    bank={}
    for i,rec in enumerate(records[:-1]):
        assert rec[5]==RATE and rec[6]==ROOTS[i//3][i%3]
        bank[i//3,rec[6]]=samples[rec[1]:rec[2]]
    return bank

if __name__=="__main__":
    build()
    print("SF2 zones",len(load()))
