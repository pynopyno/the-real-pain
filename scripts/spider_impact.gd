extends RefCounted
## Una risposta per contatto. L'impulso precedente si smorza anche se arriva una raffica.
var pulses:Array[Dictionary]=[]
var displacement:=Vector4.ZERO # x, rollio, torsione, riserva
var leg:=PackedFloat32Array([0,0,0,0,0,0,0,0])
var serial:=0

func strike(local:Vector3,dir:Vector3,force:float)->void:
	serial+=1
	var d:=dir.normalized()
	if d.length_squared()<0.01:d=Vector3.FORWARD
	var side:=signf(local.x) if absf(local.x)>0.055 else (-signf(d.x) if absf(d.x)>0.25 else (1.0 if serial%2 else -1.0))
	var pair:=clampi(roundi(1.48-2.65*local.z),0,3)
	if pulses.size()>=5:pulses.pop_front()
	pulses.append({"t":0.0,"s":side,"j":pair,"dir":d,"force":clampf(force,0.28,1.3)})

func advance(dt:float,pose:Vector4,in_air:bool)->Vector4:
	displacement=Vector4.ZERO
	leg.fill(0.0)
	if pulses.is_empty():return pose
	var add:=Vector4.ZERO
	for i in range(pulses.size()-1,-1,-1):
		var h:=pulses[i]
		h.t+=dt
		var t:float=h.t
		if t>0.54:
			pulses.remove_at(i)
			continue
		var d:Vector3=h.dir
		var s:float=h.s
		var f:float=h.force
		var snap:=f*(smoothstep(0,0.053,t)*(1.0-smoothstep(0.073,0.215,t))-0.32*smoothstep(0.168,0.239,t)*(1.0-smoothstep(0.25,0.407,t)))
		var brace:=f*smoothstep(0.035,0.12,t)*(1.0-smoothstep(0.15,0.40,t))
		displacement.x+=d.x*0.19*snap
		displacement.y+=(-0.30*d.x+0.12*s)*snap
		displacement.z+=(0.17*s+0.10*d.x)*snap
		add.x+=0.12*snap-0.125*brace+0.06*d.y*snap
		add.y+=d.z*0.21*snap
		add.z+=((0.31 if h.j<=1 else -0.24)-0.07*d.z)*snap
		add.w+=absf(snap)
		for j in 8:
			var dist:=absi(j/2-int(h.j))
			var on_side:=float(1-j%2*2)==s
			if not on_side or dist>1:continue
			var u:=clampf((t-0.036*dist)/0.28,0,1)
			leg[j]=minf(1,leg[j]+f*(1.0 if dist==0 else 0.53)*pow(sin(u*PI),2.0))
	displacement.x=clampf(displacement.x,-0.23,0.23)
	displacement.y=clampf(displacement.y,-0.39,0.39)
	displacement.z=clampf(displacement.z,-0.30,0.30)
	var r:=pose+add*(0.62 if in_air else 1.0)
	r.x=maxf(-0.17,r.x)
	r.y=clampf(r.y,-0.38,0.43)
	r.z=clampf(r.z,-0.37,0.55)
	r.w=clampf(r.w,0,1)
	return r

func toe(i:int,q:Vector3)->Vector3:
	var w:=leg[i]
	if w<0.0001:return q
	return q+Vector3(-q.x*0.32,0.36,-q.z*0.20)*w

