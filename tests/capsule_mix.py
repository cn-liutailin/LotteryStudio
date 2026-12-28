"""Sampled score and stereo sends. No real-time plugins required in Godot."""
from functools import lru_cache
import numpy as np
from capsule_bank import RATE,ROOTS,load

@lru_cache(maxsize=1)
def voices():
    return load()

def score(name, frames):
    stems=np.zeros((3,frames,2))
    def note(inst,at,key,length,level,pan,release=.25):
        base=min(ROOTS[inst],key=lambda n:abs(n-key))
        sample=voices()[inst,base]
        start=round(at*RATE)
        step=2**((key-base)/12)
        n=min(round((length+release)*RATE),int((len(sample)-1)/step),frames-start)
        pos=np.arange(n)*step
        i=pos.astype(int)
        x=sample[i]+(sample[i+1]-sample[i])*(pos-i)
        t=np.arange(n)/RATE
        x*=np.cos(np.clip((t-length)/release,0,1)*np.pi/2)**2
        stems[inst,start:start+n]+=level*x[:,None]*np.sqrt([1-pan,1+pan])
    def strings(at,keys,hold,level,release=.32):
        for j,key in enumerate(keys):
            note(0,at+.008*j,key,hold,level,[-.22,.4,-.47,.19,.26][j],release)
    def harp(at,keys,spacing,level):
        for j,key in enumerate(keys):
            note(1,at+j*spacing,key,.51,level*(1-.035*j),(-.44 if j%2 else .29))
    def crown(at):
        strings(at,[48,55,64,71,74],.81,.185,.69)
        harp(at+.022,[55,64,72],.016,.145)
        for j,key in enumerate([76,79,84,86,91]):
            note(2,at+.39+j*.09,key,.57,.091+j*.009,(j-2)*.27,.45)
        note(2,at+.75,79,.72,.134,0,.52)
    if name=="draw_start":
        strings(.002,[48,55,64,67],.44,.123,.58)
        harp(.021,[48,55,64,67],.129,.158)
    elif name=="draw_win":
        crown(.015)
    else:
        # Keep common tones across handoffs, then hold a suspended dominant.
        strings(.012,[48,55,64],.74,.119,.4)
        harp(.229,[60,67,76],.13,.116)
        strings(.79,[45,52,60,67],.78,.163)
        harp(.91,[52,57,64,67,72,76],.108,.152)
        strings(1.52,[41,48,57,64,67],.75,.165)
        strings(2.36,[43,50,60,62,69],.74,.188,.27)
        for j,(at,pair) in enumerate(zip([1.710,2.120,2.502,2.856],[(57,64),(60,67),(62,69),(67,74)])):
            harp(at,pair,.057,.176+.012*j)
            note(2,at+.117,pair[1]+12,.26,.081+j*.009,(-1)**j*.4,.19)
        harp(3.156,[55,62,67,74,79,86],.06,.158)
        strings(3.818,[48,55,60,64,74],.56,.21,.38)
        harp(3.824,[48,55,64,72,79],.042,.195)
        crown(4.483)
        note(2,5.98,84,.5,.087,0,.45)
        note(1,6.14,67,.42,.074,-.13)
    return stems

def shift(x,seconds):
    n=round(seconds*RATE)
    return np.pad(x[:-n],((n,0),(0,0)))

def band(x,low,high):
    n=len(x)
    f=np.fft.rfftfreq(n,1/RATE)
    b=(1-np.exp(-(f/low)**4))*np.exp(-(f/high)**4)
    return np.fft.irfft(np.fft.rfft(x,axis=0)*b[:,None],n=n,axis=0)

def diffuse(x):
    # Stereo hall with independent diffusion, shared mid, shorter treble decay.
    rng=np.random.default_rng(7513)
    t=np.arange(round(2.5*RATE))/RATE
    size=1<<(len(x)+len(t)-1).bit_length()
    impulse=np.zeros((len(t),2))
    for low,high,life,gain in [(175,1050,.36,.72),(940,3650,.29,.55),(3080,8000,.18,.28)]:
        y=band(rng.normal(size=impulse.shape),low,high)
        y*=(np.clip(t/.07,0,1)*np.exp(-t/life))[:,None]
        impulse+=y*gain/np.sqrt(np.sum(y*y,axis=0))
    src=.67*x+.33*x[:,::-1]
    wet=np.fft.irfft(np.fft.rfft(src,size,axis=0)*np.fft.rfft(impulse,size,axis=0),size,axis=0)[:len(x)]
    return wet

def chorus(x):
    n=np.arange(len(x))
    y=np.zeros_like(x)
    for side in range(2):
        offset=RATE*(.017+.0022*np.sin(2*np.pi*.39*n/RATE+side*1.93))
        y[:,side]=np.interp(n-offset,n,x[:,side],left=0)
    return .79*x+.21*y

def stereo_mix(name,dry,engine,venue=False):
    strings,harp,keys=score(name,len(dry))
    if engine=="pedalboard":
        from pedalboard import (Pedalboard,Chorus,Delay,Reverb,HighpassFilter,
                                LowpassFilter,Compressor)
        def fx(x,*plugins):
            return Pedalboard(list(plugins))(np.ascontiguousarray(x.T,dtype=np.float32),RATE).T
        strings=fx(strings,Chorus(rate_hz=.39,depth=.21,centre_delay_ms=17,
                                  feedback=.065,mix=.21))
        taps=fx(harp+.75*keys,Delay(delay_seconds=.213,feedback=.28,mix=1.))[:,::-1]
    else:
        strings=chorus(strings)
        taps=sum(shift(harp+.75*keys,i*.213)*.28**(i-1) for i in range(1,5))[:,::-1]
    direct=.74*dry+strings+harp+keys+.21*taps
    feed=shift(.36*dry+.84*strings+harp+keys+.34*taps,.034)
    if engine=="pedalboard":
        hall=fx(feed,HighpassFilter(cutoff_frequency_hz=180),
                Reverb(room_size=.54 if venue else .76,damping=.47,wet_level=1.,dry_level=0.,
                       width=1.,freeze_mode=0.), LowpassFilter(cutoff_frequency_hz=6600))
    else:
        hall=diffuse(feed)
    def rms(x):
        return np.sqrt(np.mean(x*x))
    hall*=(.19 if venue else .38)*rms(direct)/max(rms(hall),1e-8)
    t=np.arange(len(dry))/RATE
    if name=="reveal":
        # Reverb ducks on contact and gives space back to the next flourish.
        hall*=np.interp(t,[0,.46,.49,.67,1.6,3.37,3.665,3.86,4.17,4.48,4.80,6.24],
                         [1,.92,.45,1,1.1,1.15,.18,.17,1.05,.68,1.05,1.3])[:,None]
    x=direct+hall
    if venue:
        x=band(x,74,13300)
    if engine=="pedalboard":
        x=fx(x,Compressor(threshold_db=-12.,ratio=1.7,attack_ms=28.,release_ms=160.))
    else:
        # Stereo-linked slow compression leaves the shell attack intact.
        block=441
        energy=np.mean(np.pad(x,((0,-len(x)%block),(0,0))).reshape(-1,block,2)**2,axis=(1,2))
        level=0.
        gains=[]
        for e in energy:
            level+=(e-level)*(.30 if e>level else .062)
            gains.append(max(1,level/.0631)**(-.2059))
        x*=np.interp(np.arange(len(x)),np.arange(len(gains))*block,gains)[:,None]
    print(name,engine,"wet/dry dB",round(20*np.log10(rms(hall)/rms(direct)),2))
    return x
