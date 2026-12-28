"""Rebuild the stage reveal effect using Python 3 and NumPy. No external samples."""
from pathlib import Path
import wave
import numpy as np

ui = Path(__file__).resolve().parents[1]/"godot"/"ui"
rate = 44100
rng = np.random.default_rng(52026)
# Seconds from publication. tests/reveal_audio.gd checks against reveal_timing.gd.
launch, charge, crack, impact, pop, reward = .930, 1.710, 3.182, 3.637, 3.823, 4.483
mix = np.zeros((round(6.4*rate),2))
def clock(d):
    return np.arange(round(rate*d))/rate

def add(at, x, pan=0):
    i = round(at*rate)
    n = min(len(mix)-i,len(x))
    mix[i:i+n] += x[:n,None]*np.sqrt([1-pan,1+pan])

def env(t, attack, decay):
    return np.minimum(1,t/attack)*np.exp(-t/decay)*np.minimum(1,(t[-1]-t)/.009)

def ring(at, hz, amp, decay, pan=0, bend=0, attack=.002):
    t=clock(decay*6)
    phase=hz*t+bend*.035*(1-np.exp(-t/.035))
    add(at,amp*np.sin(2*np.pi*phase)*env(t,attack,decay),pan)

def noise(t, center, bandwidth):
    freq=np.fft.rfftfreq(len(t),1/rate)
    band=np.exp(-.5*((freq-center)/bandwidth)**2)*np.minimum(1,freq/90)
    x=np.fft.irfft(np.fft.rfft(rng.normal(size=len(t)))*band,n=len(t))
    return x/np.std(x)

def air(at,d,amp,pan=0,rise=.45,bright=1):
    t=clock(d)
    u=t/d
    shape=np.sin(np.pi*.5*np.minimum(u/rise,(1-u)/(1-rise)))**2
    x=noise(t,420*bright,260*bright)+.5*noise(t,1600*bright,640*bright)*u
    add(at,x*shape*amp,pan)

def knock(at,f,amp,pan=0):
    # Two coupled plastic shell resonances and the short latch transient.
    ring(at,f,amp,.047,pan,f*.7,.0008)
    ring(at,f*2.42,amp*.49,.028,pan,95)
    ring(at,f*4.61,amp*.25,.018,pan)
    t=clock(.05)
    add(at,noise(t,2850,1430)*env(t,.0007,.007)*amp*.58,pan)

def pulse(at,amp,base):
    ring(at,base,amp,.107,0,148)
    ring(at,base*2,amp*.52,.079,0,120)
    ring(at+.014,base*3,amp*.32,.096,0,35)

def sweep(at,d,a,b,amp,pan=0):
    t=clock(d)
    k=np.log(b/a)/d
    phase=2*np.pi*a*np.expm1(t*k)/k
    add(at,amp*(np.sin(phase)+.24*np.sin(2*phase))*np.sin(np.pi*t/d)**1.3,pan)

# Dispenser winds, releases, then the capsule drops and bounces twice.
for i in range(6):
    knock(i*.038,310+i*32,.12+.017*i,(-1)**i*.16)
knock(.235,257,.35)
air(.225,.28,.065,rise=.77)
sweep(.235,.255,740,275,.13)
pulse(.49,.39,89)
for at,amp,f in [(.49,.50,360),(.68,.31,428),(.87,.19,477)]:
    knock(at,f,amp)
    knock(at+.016,f*1.57,amp*.37,.18)

# Launch and spinning fly-by.
pulse(launch,.42,82)
air(launch-.09,.62,.121,-.29,.32)
air(launch+.09,.67,.098,.36,.46,1.25)
sweep(launch-.025,.55,148,725,.195)
sweep(launch+.20,.57,1020,504,.097,.25)
for i in range(3):
    air(launch+.125*i,.193,.071,(-1)**i*.45,bright=1.7)

# Increasingly forceful shakes. Keep bass centered for mono PA systems.
for i,offset in enumerate([0,.410,.792,1.146]):
    at=charge+offset
    gain=.69+.116*i
    pulse(at,.59*gain,71+i*6)
    sweep(at,.245,240+i*55,480+i*100,.14*gain)
    for j in range(4):
        knock(at+j*.0675,410+58*i+33*j,gain*(.32-.045*j),(-1)**j*.32)
    air(at,.264,.094*gain,(-1)**i*.32,.34,1+i*.25)
# Pressurize, then briefly pull back before the three impact flashes.
sweep(charge+.11,impact-charge-.16,118,540,.077)
air(charge+.2,impact-charge-.23,.066,rise=.88)
air(crack-.04,.447,.148,rise=.76,bright=1.5)
sweep(crack-.07,.469,470,1320,.12)
for j in range(7):
    knock(crack+.043*j,660+j*66,.105+j*.013,(-1)**j*.38)
for j in range(3):
    knock(impact+j*.062,640+230*j,.28+.04*j,(-1)**j*.18)

# Snap, body, shell halves moving apart and a bright reward tail.
pulse(pop,.94,64)
knock(pop,292,.65)
knock(pop+.011,716,.48)
air(pop-.009,.323,.215,rise=.064,bright=1.6)
for pan in [-.64,.64]:
    air(pop+.023,.52,.105,pan,.24,1+pan*.42)
    sweep(pop+.017,.36,862+pan*162,195,.135,pan)
for i,f in enumerate([523.25,659.25,784,1046.5,1318.51]):
    at=pop+.038+i*.146
    ring(at,f,.227,.34,(-1)**i*.29,4,.008)
    ring(at,f*2.01,.052,.17,(-1)**i*.29)
pulse(reward,.39,98)
for i,f in enumerate([784,1046.5,1318.51,1568,2093]):
    at=reward+.39+i*.09
    ring(at,f,.151,.195,(i-2)*.29,8,.004)
    ring(at,f*2.48,.024,.074,(i-2)*.29)

# Short reflections, with headroom for the operator's audio system.
dry=mix.copy()
for delay,gain in [(.037,.095),(.071,.066),(.126,.044),(.181,.03)]:
    n=round(delay*rate)
    mix[n:]+=dry[:-n,::-1]*gain
mix=np.tanh(mix*1.21)*.92
mix[-4410:]*=np.linspace(1,0,4410)[:,None]
with wave.open(str(ui/"reveal.wav"),"wb") as out:
    out.setparams((2,2,rate,0,"NONE","not compressed"))
    out.writeframes(np.rint(mix*32767).astype("<i2").tobytes())
for a,b in [(0,launch),(launch,charge),(charge,crack),(crack,impact),(impact,pop),(pop,reward),(reward,6.4)]:
    x=mix[round(a*rate):round(b*rate)]
    print(a,"peak / mono RMS dB",np.round(20*np.log10([abs(x).max(),np.mean(x.mean(axis=1)**2)**.5]),1))
