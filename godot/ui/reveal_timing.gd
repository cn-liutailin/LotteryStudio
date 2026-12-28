@tool
extends RefCounted
## One show clock for the projector, operator preview, sound and automatic paging.
## Star Pull's five-star timing, adapted to start on publication (all times in seconds).
const LAUNCH := .93
const FLY := .78
const CHARGE := LAUNCH + FLY
const BEATS := [0., .410, .792, 1.146]
const BEAT_TIME := .270
const CRACK := CHARGE + 1.472
const IMPACT := CRACK + .455
const STRIKE := .062
const POP := IMPACT + 3. * STRIKE
const FREEZE := POP - .096
const THROW := .660
const REWARD := POP + THROW
const SPIN := 1.30
const SHOW_NAMES := REWARD + SPIN + .25
# The five lights stay in front when the 3D stamp and rays recede.
const LIGHTS := REWARD + .39
const RELEASE := SHOW_NAMES - .32
const LAND := SHOW_NAMES + .12
const STAGGER := .05
const HOLD := .085
const HOP := .56
const SWEEP := .88
const SINGLE_SETTLED := LAND + .52
const SETTLED := LAND + 4. * STAGGER + 2. * HOP + .15
const STEP_TIME := .26

static func phase(t:float, start:float, duration:float) -> float:
	return clampf((t-start)/duration, 0., 1.)

static func ease(t:float) -> float:
	return 1.-pow(1.-clampf(t,0.,1.),3.)

static func light_in(t:float,i:int) -> float:
	return phase(t,LIGHTS+.09*i,.26)

static func takeoff(i:int,solo:bool) -> float:
	return RELEASE+(absf(i-2)*.023 if solo else i*STAGGER)

static func beat(t:float) -> int:
	for i in range(BEATS.size()-1,-1,-1):
		if t>=CHARGE+BEATS[i] and t<CHARGE+BEATS[i]+BEAT_TIME:
			return i
	return -1

static func dim(t:float) -> float:
	return smoothstep(LAUNCH,LAUNCH+.42,t)*(1.-smoothstep(SHOW_NAMES-.30,SHOW_NAMES,t))

# Smooth at both ends. Each rise resolves below its resting point before the next.
static func swell(t:float,start:float,crest:float,end:float) -> float:
	return smoothstep(start,crest,t)*(1.-smoothstep(crest,end,t))

static func impulse(t:float,i:int) -> float:
	var local:float=t-CHARGE-BEATS[i]
	return swell(local,0.,.115,BEAT_TIME)

static func lift(t:float) -> float:
	var y:=19.*smoothstep(CHARGE,CHARGE+.85,t)
	for i in BEATS.size():
		var start:float=CHARGE+BEATS[i]
		var span:float=BEATS[i+1]-BEATS[i] if i<3 else CRACK-start
		y+=(9.+4.*i)*impulse(t,i)-(4.+i)*swell(t-start,.214,.268,span)
	return y-11.*swell(t,CRACK,IMPACT,FREEZE)

# Sample every animated layer at the same held pose, including foil highlights.
static func pose(t:float) -> float:
	return FREEZE if t>=FREEZE and t<POP else t

static func recoil(t:float) -> Vector2:
	var u:=phase(t,POP,.17)
	return Vector2(2.8*sin(TAU*u),-6.*sin(TAU*u*1.5))*(1.-u)*(1.-u)
