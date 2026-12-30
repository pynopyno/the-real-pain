extends RefCounted
## Impulsi sovrapposti nello spazio locale di Avatar (-Z avanti).
var impulses:Array[Dictionary]=[]
var elapsed:=2.0
var landed:=false
var lead:=1.0
var weight:=1.0
var pelvis:=Vector3.ZERO
var spine:=Vector3.ZERO
var skull:=Vector3.ZERO
var arms:=[Vector3.ZERO,Vector3.ZERO]
var swing:=0.0
var follow:=0.0
var contact:=0.0
var active:=false
var clock:=0.0
var recent:=2.0
var serial:=0

func strike(success:bool)->void:
	elapsed=0.0
	landed=success
	lead=-lead

func hit(direction:Vector3,force:float,local:Vector3)->void:
	serial+=1
	recent=0.0
	var d:=Vector3(direction.x,0,direction.z).normalized()
	if d.length_squared()<0.01:d=Vector3.BACK
	var side:=signf(local.x) if absf(local.x)>0.05 else (-signf(d.x) if absf(d.x)>0.28 else (1.0 if serial%2 else -1.0))
	# L'altezza segue le sfere di impatto del gioco.
	var zone:=2 if local.y>1.43 else (0 if local.y<0.86 else 1)
	if impulses.size()>=5:impulses.pop_front()
	impulses.append({"t":0.0,"d":d,"side":side,"zone":zone,"force":clampf(force,0.35,1.35)*weight})

func pulse(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))

func advance(dt:float,wind:float)->void:
	clock+=dt
	recent+=dt
	elapsed+=dt
	pelvis=Vector3.ZERO
	spine=Vector3.ZERO
	skull=Vector3.ZERO
	for i in 2:
		arms[i]=Vector3.ZERO
	swing=pulse(elapsed,0,0.085,0.12,0.245 if landed else 0.39)
	contact=pulse(elapsed,0.075,0.165,0.185,0.385) if landed else 0.0
	follow=pulse(elapsed,0.08,0.22,0.29,0.60) if not landed else 0.0
	var load:=wind*(1.0-smoothstep(0,0.085,elapsed) if elapsed<0.55 else 1.0)
	active=not impulses.is_empty() or elapsed<0.62 or load>0.0
	if not active:return
	# Il colpo a segno si ferma sul bersaglio, il mancato trascina il busto.
	pelvis=Vector3(0.055*lead*(swing-follow),-0.045*load-0.065*swing-0.10*follow,0.068*load-0.155*swing+0.07*contact-0.102*follow)
	spine=Vector3(0.29*load-0.22*swing+0.24*contact-0.24*follow,lead*(-0.19*load+0.29*swing+0.31*follow-0.15*contact),lead*(0.09*load-0.14*follow))
	skull=Vector3(-0.15*load+0.16*swing-0.18*contact,0.15*lead*load,0.0)
	for k in range(impulses.size()-1,-1,-1):
		var h:=impulses[k]
		h.t+=dt
		var t:float=h.t
		if t>0.67:
			impulses.remove_at(k)
			continue
		var d:Vector3=h.d
		var s:float=h.side
		var f:float=h.force
		var head:bool=h.zone==2
		var knee:bool=h.zone==0
		var snap:=f*(pulse(t,0,0.062,0.078,0.255)-0.25*pulse(t,0.21,0.295,0.31,0.465))
		var sway:=f*(pulse(t,0.006,0.108,0.135,0.37)-0.19*pulse(t,0.33,0.425,0.44,0.60))
		var sink:=f*pulse(t,0.038,0.166,0.205,0.59)
		var lower:float=0.215 if knee else (0.055 if head else 0.105)
		pelvis+=Vector3(d.x*0.095*sway-s*0.078*sink*float(knee),-lower*sink,d.z*0.095*sway)
		spine+=Vector3(d.z*(0.44 if not knee else 0.13)*sway-0.19*sink*float(knee),-s*0.33*sway,-d.x*0.48*sway+s*(0.22 if knee else 0.095)*sink)
		skull+=Vector3(d.z*(0.48 if head else 0.18)*snap,-s*(0.49 if head else 0.13)*snap,-d.x*(0.38 if head else 0.16)*snap)
		for j in 2:
			var side:=float(j*2-1)
			var same:=s==side
			var release:=f*pulse(t,0.018,0.126,0.16,0.52)*(1.0 if same else 0.56)
			arms[j]+=Vector3(side*(0.34 if same else 0.17),0.17 if knee else (-0.38 if same else -0.13),0.30)*release
	pelvis=pelvis.limit_length(0.29)
	spine=spine.limit_length(0.76)
	skull=skull.limit_length(0.67)

func hand(index:int,wind:float,scale:float)->Vector3:
	var side:=float(index*2-1)
	var main:=lead==side
	var wave:=sin(clock*3.1+side)*0.043
	var load:=wind*(1.0-smoothstep(0,0.085,elapsed) if elapsed<0.55 else 1.0)
	var goal:=Vector3(0.19*side,0.10+wave,-0.53)
	goal=goal.lerp(Vector3(0.35*side,0.62 if main else 0.44,-0.22),load)
	goal=goal.lerp(Vector3(0.085*side,0.09 if main else 0.015,-0.82 if main else -0.62),swing)
	goal=goal.lerp(Vector3(0.37*side,0.18,-0.29),contact)
	goal=goal.lerp(Vector3(-0.21*side if main else 0.34*side,-0.41 if main else -0.19,-0.36),follow)
	goal+=arms[index].limit_length(0.55)
	return goal*scale

