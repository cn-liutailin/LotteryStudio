"""Render the original capsule sound bank. Python 3 + NumPy + Pedalboard, no downloaded samples."""
from pathlib import Path
import argparse
from capsule_mix import stereo_mix
parser=argparse.ArgumentParser()
parser.add_argument("--engine",choices=["pedalboard","numpy"],default="pedalboard")
parser.add_argument("--preview",action="store_true")
parser.add_argument("--output",type=Path,default=Path(__file__).resolve().parents[1]/"godot"/"ui")
args=parser.parse_args()
import wave
import numpy as np

ui=args.output
ui.mkdir(parents=True,exist_ok=True)
rate = 44100
rng = np.random.default_rng(314159)
tau = 2*np.pi
launch, charge, crack, impact, pop, reward = .930, 1.710, 3.182, 3.637, 3.823, 4.483
beats = [0,.410,.792,1.146]
root = 261.625565

def clock(seconds):
    return np.arange(round(seconds*rate))/rate

def add(at,x,pan=0):
    i=round(at*rate)
    n=min(len(mix)-i,len(x))
    if n <= 0: return
    mix[i:i+n] += x[:n,None]*np.sqrt([1-pan,1+pan])

def shape(t,attack,decay):
    return (1-np.exp(-t/attack))*np.exp(-t/decay)*np.minimum(1,(t[-1]-t)/.009)

def cloud(t,center,width):
    f=np.fft.rfftfreq(len(t),1/rate)
    # Log-spaced band. Avoid both subsonics and brittle ultrasonic energy.
    window=np.exp(-.5*(np.log2(np.maximum(f,1)/center)/width)**2)/(1+(f/8500)**6)
    x=np.fft.irfft(np.fft.rfft(rng.normal(size=len(t)))*window,n=len(t))
    return x/(x.std()+1e-8)

def whoosh(at,d,gain,peak=.65,color=1,pan=0):
    t=clock(d)
    u=t/d
    weight=np.sin(np.pi*.5*np.minimum(u/peak,(1-u)/(1-peak)))**2
    # Air progressively brightens towards the crest.
    for side in [-1,1]:
        x=cloud(t,245*color,.74)*.75+cloud(t,770*color,.62)*(.22+.55*weight)
        x+=cloud(t,2480*color,.66)*(.1+.35*u**2)
        add(at,gain*x*weight,pan+side*.38)

def mallet(at,f,gain,pan=0,life=.32,soft=False):
    # A felt strike, slightly mistuned prongs and a quiet glass overtone.
    t=clock(life*6)
    attack=.013 if soft else .0026
    x=np.zeros_like(t)
    for ratio,amp,tail in [(1,.8,1),(2.005,.28,.51),(3.019,.11,.32),
                           (4.14,.082,.23),(5.46,.032,.16)]:
        if ratio*f>10600: continue
        x+=amp*np.sin(tau*ratio*f*(t+.000056*(1-np.exp(-t/.009))))*shape(t,attack,life*tail)
    add(at,gain*x,pan)
    add(at+.003,gain*.26*np.sin(tau*f*1.003*t)*shape(t,.014,life*.84),-.65*pan)
    if not soft:
        h=clock(.07)
        add(at,cloud(h,min(3200,f*2.4),.65)*shape(h,.0008,.009)*gain*.11,pan)

def tap(at,f,gain,pan=0):
    # Resin shell: hollow body, contact and fast inharmonic resonances.
    t=clock(.19)
    x=np.zeros_like(t)
    for ratio,amp,d in [(1,1,.035),(1.62,.53,.021),(2.73,.38,.015),(4.28,.21,.011),(6.32,.12,.009)]:
        x+=amp*np.sin(tau*f*ratio*(t+.00125*(1-np.exp(-t/.005))))*shape(t,.00052,d)
    x+=cloud(t,1950,.85)*shape(t,.0003,.006)*.6
    add(at,x*gain,pan)

def bloom(at,f,gain,d=.16):
    t=clock(d*6)
    p=tau*f*(t+.018*(1-np.exp(-t/.021)))
    x=np.sin(p)+.49*np.sin(2*p)*np.exp(-t/.11)+.22*np.sin(3*p)*np.exp(-t/.042)
    add(at,gain*np.tanh(1.19*x)*shape(t,.0036,d))

def halo(at,d,freqs,gain,crest):
    # Bowed, softly beating partials. Shared pitch centres connect the actions.
    t=clock(d)
    u=t/d
    env=np.sin(.5*np.pi*np.minimum(u/crest,(1-u)/(1-crest)))**1.7
    for i,f in enumerate(freqs):
        for side in [-1,1]:
            p=tau*f*(t*(1+side*.0018)+.0001*np.sin(tau*(1.12+i*.17)*t))
            x=np.sin(p+rng.uniform(-1,1))+.18*np.sin(p*2.01)
            add(at,env*x*gain/(1+i*.2),side*.47)

def glitter(at,d,gain,n):
    for k in range(n):
        u=(k+rng.random())/n
        f=root*rng.choice([4,5,6,8,10,12,16])
        mallet(at+d*u,f,gain*(1-u*.68)*rng.uniform(.5,1),rng.uniform(-.86,.86),rng.uniform(.07,.19))

def room(x):
    # Shared early reflections and a diffuse stereo chamber with darkening tails.
    n=len(x)
    t=clock(1.45)
    size=1<<(n+len(t)-1).bit_length()
    out=x.copy()
    for side in range(2):
        ir=np.zeros_like(t)
        for delay,g in [(.018,.12),(.029,.09),(.044,-.071),(.068,.048)]:
            ir[round((delay+rng.uniform(-.004,.004))*rate)]=g
        for hz,life,level in [(560,.25,.24),(2210,.155,.16),(4900,.09,.07)]:
            tail=cloud(t,hz,.8)*np.exp(-t/life)*np.clip((t-.022)/.036,0,1)
            ir+=level*tail/np.linalg.norm(tail)
        src=.65*x[:,side]+.35*x[:,1-side]
        out[:,side]+=np.fft.irfft(np.fft.rfft(src,size)*np.fft.rfft(ir,size),size)[:n]
    return out

def render(name,drive,fade,venue=False):
    x=room(mix)
    if name=="reveal":
        # Pull the room down with the near-silence before the release.
        time=clock(len(mix)/rate)
        x*=np.interp(time,[impact-.06,impact+.045,pop-.026,pop],[1,.32,.32,1])[:,None]
    x=stereo_mix(name,x,args.engine,venue)
    if name=="reveal":
        # Keep headroom for the latch, pressure release and fifth light.
        # Follow the lift and settle of each pose. Smooth slopes keep the hall
        # audible between hits without bringing the entire tail up with each attack.
        knots=[(0,0),(.49,.2),(.86,-2.7),(launch,-1.4),(1.27,-1.6),(1.59,-4.6)]
        for i,offset in enumerate(beats):
            at=charge+offset
            high=[-3.1,-2.4,-2.7,-1.3][i]
            knots.extend([(at,high),(at+.115,high+.25),(at+.269,high-3.5)])
        knots.extend([(crack,-2.9),(3.5,-.65),(3.67,-6),(3.714,-18),(3.808,-18),
                      (pop,1),(pop+.11,.85),(pop+.48,-4.5),(reward,-.2),
                      (reward+.17,0),(reward+.35,-2.5),(reward+.46,-1.5),
                      (reward+.71,-1.2),(reward+.79,1.2),(reward+.93,-.2),
                      (5.68,-3.6),(6.14,-1.6),(6.66,-3.1),(8.,-4.)])
        times,levels=np.array(knots).T
        assert np.all(np.diff(times)>0)
        p=np.interp(time,times,np.arange(len(times)))
        idx=np.minimum(p.astype(int),len(times)-2)
        u=p-idx
        gain_db=levels[idx]+(levels[idx+1]-levels[idx])*u*u*(3-2*u)
        x*=10**(gain_db[:,None]/20)
        if venue: name="reveal_pa"
    # Keep impact transients, only round the loudest peaks.
    x=.93*np.tanh(x*drive)
    x[-round(rate*fade):]*=np.cos(np.linspace(0,np.pi/2,round(rate*fade)))[:,None]**2
    with wave.open(str(ui/(name+".wav")),"wb") as out:
        out.setparams((2,2,rate,0,"NONE","not compressed"))
        out.writeframes(np.rint(x*32767).astype("<i2").tobytes())
    print(name,"peak dBFS",round(20*np.log10(abs(x).max()),2))
    return x

def prize(at):
    # A single resolving flourish. The five smaller lights inherit its timbre.
    bloom(at,root/4,.42,.21)
    whoosh(at,.67,.053,.14,1.34)
    for i,f in enumerate([1,2,2.5,3,4]):
        mallet(at+.012+.009*i,root*f,.208-.012*i,(-1)**i*.31,.40)
    halo(at,1.38,[root,root*1.5,root*2,root*2.5],.047,.22)
    for i,f in enumerate([4,5,6,8,10]):
        mallet(at+.39+.09*i,root*f,.132+i*.008,(i-2)*.24,.24)
    mallet(at+.75,root*5,.19,0,.48)
    halo(at+.74,.88,[root*2,root*3,root*5],.046,.15)
    glitter(at+.46,.77,.054,14)

# Confirmation and reduced-motion reveal use the same room and instrument.
mix=np.zeros((round(2.24*rate),2))
tap(0,438,.135)
bloom(.012,root/2,.18,.1)
for i,f in enumerate([1,1.5,2]):
    mallet(.018+i*.131,root*f,.245,.14*(i-1),.23)
halo(.05,1.23,[root,root*1.5,root*2],.032,.27)
pickup=render("draw_start",1.31,.38)
mix=np.zeros((round(3.18*rate),2))
prize(.015)
render("draw_win",1.02,.45)

# Print the four effects buses together for sample-accurate playback. The score
# and reverb sends are added by capsule_mix. UI follows actual runtime attendance.
bus_db={"mechanical":0., "energy":0., "impact":0., "reward":0.}
buses={name:np.zeros((8*rate,2)) for name in bus_db}
mix=buses["mechanical"]
# A soft pickup instead of an abrupt ratchet. The latch clicks into the tray.
halo(0,1.58,[root,root*1.5,root*2],.043,.46)
whoosh(0,.48,.033,.51,1.1)
for j in range(4):
    tap(.043+j*.041,670-54*j,.036+j*.012,-.12)
tap(.19,505,.102,-.18)
tap(.235,331,.168,.1)
mallet(.248,root*2,.145,-.09,.22)
for at,f,g,pan in [(.49,307,.275,0),(.68,397,.162,-.14),(.87,455,.085,.13)]:
    tap(at,f,g,pan)
    tap(at+.013,1.46*f,g*.28,-pan)
    bloom(at,root*.5,g*.88,.072)
mix=buses["energy"]
# A soft suction leads into a broad lift, then a sustained, rising harmonic field.
whoosh(.55,.8,.049,.51,.84)
whoosh(launch-.036,.76,.032,.37,1.6,.16)
bloom(launch,root/4,.34)
mallet(launch,root*1.5,.26,-.18,.39)
glitter(launch+.085,.59,.076,9)
halo(launch-.06,1.55,[root*.75,root*1.5,root*2,root*3],.038,.54)
halo(1.44,2.19,[root*.75,root*1.5,root*2,root*3],.062,.83)
# Four echoing knocks grow into a single accelerating gesture.
for i,(offset,pitch) in enumerate(zip(beats,[2,2.25,2.5,3])):
    at=charge+offset
    g=.72+.13*i
    pan=(-1)**i*.23
    whoosh(at-.09,.335,.039*g,.59,1+i*.1,pan)
    bloom(at,root*.375,.35*g,.105)
    mallet(at+.003,pitch*root,.306*g,pan,.204)
    for j in range(3):
        tap(at+.009+j*.067,365+27*i+rng.uniform(-31,31),.123*g*(.58**j),pan*(-1)**j)
    if i:
        tap(at+.115,700+i*114,.083+i*.021,-pan)
    if i==3:
        tap(at+.227,470,.22)
    glitter(at+.046,.18,.033*g,3+i)
# Pull the entire space inward, leave a short breath before the shell parts.
whoosh(charge+.32,1.59,.047,.924,1.43)
halo(2.63,.992,[root*3,root*4,root*4.5,root*6],.061,.88)
for i in range(8):
    x=i/8
    tap(crack+.387*(1-(1-x)**1.48),520+146*x,.051+.037*x,(-1)**i*.33)
tap(impact,1120,.138)
for i in range(2):
    tap(impact+(i+1)*.062,1320+i*120,.047-i*.018)
# Bloom from one shared transient into separated shell halves and a reward.
whoosh(pop-.31,.20,.081,.68,1.48)
mix=buses["impact"]
tap(pop-.003,1490,.194)
whoosh(pop,.544,.095,.146,1.18)
t=clock(.275)
add(pop, .42*shape(t,.001,.062)*np.sin(tau*(106*t+1.73*(1-np.exp(-t/.014)))))
add(pop+.004,.16*cloud(t,3120,.72)*shape(t,.0005,.017))
tap(pop,275,.385)
tap(pop+.008,820,.242)
bloom(pop+.006,root*.25,.71,.235)
bloom(pop+.021,root*.5,.26,.11)
for side in [-1,1]:
    whoosh(pop+.026,.51,.043,.33,1+side*.19,side*.52)
    tap(pop+.071+side*.018,453+side*75,.101,side*.68)
for i,f in enumerate([1,1.5,2,2.5]):
    mallet(pop+.018+.019*i,root*f,.235,(-1)**i*.25,.44)
halo(pop,.97,[root,root*1.5,root*2,root*3],.057,.33)
glitter(pop+.071,.57,.092,17)
mix=buses["reward"]
prize(reward)
fx_state=rng.bit_generator.state
# Rounded landing under the small lights, with a separate soft release.
bloom(reward+.38,root*.75,.113,.064)
whoosh(reward+.685,.34,.021,.45,1.84)
rng.bit_generator.state=fx_state
mix=sum(buses[k]*10**(db/20) for k,db in bus_db.items())
room_state=rng.bit_generator.state
out=render("reveal",1.20,.84)
rng.bit_generator.state=room_state
render("reveal",1.20,.84,True)

# Separate cues follow the live ticket count. Dry enough to leave room for speech.
def clip(name,source=None):
    x=.85*np.tanh(room(mix)) if source is None else source.copy()
    x[-882:]*=np.linspace(1,0,882)[:,None]
    with wave.open(str(ui/(name+".wav")),"wb") as dest:
        dest.setparams((2,2,rate,0,"NONE","not compressed"))
        dest.writeframes(np.rint(x*32767).astype("<i2").tobytes())
    return x

mix=np.zeros_like(out[:round(.39*rate)])
whoosh(0,.35,.046,.39,1.95)
trail=clip("star_trail")
mix=np.zeros_like(out[:round(.36*rate)])
tap(0,522,.123)
bloom(.004,196,.079,.036)
t=clock(.213)
add(.093,.041*cloud(t,2200,.82)*np.sin(np.pi*t/.213)**2*(.77+.23*np.sin(t*153)))
paper=clip("paper")
clip("paper_left",paper*np.sqrt([1.32,.68]))
clip("paper_right",paper*np.sqrt([.68,1.32]))
mix=np.zeros_like(out[:round(.52*rate)])
mallet(0,root*2,.148,0,.092)
mallet(.012,root*3,.105,0,.084)
tap(.004,294,.09)
seal=clip("seal")
def overlay(at,clip,pan=0):
    start=round(rate*at)
    n=min(len(clip),len(out)-start)
    out[start:start+n]+=clip[:n]*np.sqrt([1-pan,1+pan])
overlay(5.713,trail)
overlay(6.238,trail)
for i in range(10):
    overlay(6.153+.05*(i%5)+.56*(i//5),paper,-.32 if i<5 else .32)
overlay(7.393,seal)
assert np.max(abs(out))<1
for a,b in [(0,launch),(launch,charge),(charge,crack),(crack,impact),(impact,pop),(pop,reward),(reward,8.00)]:
    x=out[round(a*rate):round(b*rate)]
    rms=np.sqrt(np.mean(x*x))
    mono=np.sqrt(np.mean(x.mean(axis=1)**2))
    assert np.isfinite(x).all() and mono>.6*rms>0, (a,"mono fold-down")
    print(a,"stereo / mono RMS dB",np.round(20*np.log10([rms,mono]),1))

# Optional operator preview: model a reveal pressed 650 ms after confirmation.
if __name__=="__main__":
    if args.preview:
        wait=.65
        t=clock(len(pickup)/rate)
        fade=np.clip((t-wait)/.44,0,1)
        gain=10**((-4.5-50.5*fade**2)/20)*(fade<1)
        demo=np.pad(out*10**(-6/20),((round(wait*rate),0),(0,0)))
        demo[:len(t)]+=pickup*gain[:,None]
        assert np.max(np.abs(demo))<1
        with wave.open(str(Path(__file__).resolve().parents[1]/"docs"/"Capsule-Reveal-0.5.15.wav"),"wb") as dest:
            dest.setparams((2,2,rate,0,"NONE","not compressed"))
            dest.writeframes(np.rint(demo*32767).astype("<i2").tobytes())
