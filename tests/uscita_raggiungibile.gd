extends SceneTree
func _init():
	var G=0.7
	var ar = OS.get_cmdline_user_args(); var s = int(ar[0])
	var g = load("res://scripts/cave_gen.gd").new(s, 1, float(ar[1]) if ar.size() > 1 else 1.0)
	var a = Vector3i((g.start_pos/G).round())+Vector3i(0,1,0); var ex = Vector3i((g.exit_pos/G).round())+Vector3i(0,1,0)
	# si esplora solo l'aria entro ~14 m dalla via sicura: la rete intera avrebbe decine di milioni di celle
	var near={}
	for i in range(1,g.path.size()):
		var L=g.path[i].distance_to(g.path[i-1])
		for j in int(L/4.0)+1:
			var k=Vector3i((g.path[i-1].lerp(g.path[i],minf(1.0,j*4.0/maxf(L,0.01)))/8.0).floor())
			for x in range(-1,2): for y in range(-1,2): for z in range(-1,2): near[k+Vector3i(x,y,z)]=1
	var seen={a:1}; var buckets={}; var st=[a]; var n=0; var ok=false; var low=0
	while st.size()>0 and n<9000000:
		var c=st.pop_back(); n+=1; low=min(low,int(c.y*G))
		if (c-ex).length_squared()<9: ok=true; break
		for o in [Vector3i(0,1,0),Vector3i(1,0,0),Vector3i(-1,0,0),Vector3i(0,0,1),Vector3i(0,0,-1),Vector3i(0,-1,0)]:
			var q=c+o
			if not seen.has(q) and near.has(Vector3i((Vector3(q)*G/8.0).floor())):
				seen[q]=1
				if g.sdf(Vector3(q)*G) < -0.40: st.append(q)
	print("seed ",s," raggiungibile ",ok," (limite celle raggiunto)" if n>=9000000 else ""," celle ",n," minimo ",low," uscita ",int(g.exit_pos.y)," ristori ",g.rests.size()," casse ",g.caches.size())
	if not ok:
		var last=0
		for i in g.path.size():
			var hit=false
			var c=Vector3i((g.path[i]/G).round())
			for x in range(-1,2): for y in range(-1,2): for z in range(-1,2):
				if seen.has(c+Vector3i(x,y,z)) and g.sdf(Vector3(c+Vector3i(x,y,z))*G)<-0.4: hit=true
			if hit: last=i
		if last+1<g.path.size():
			for i in range(max(0,last-1),min(last+2,g.path.size()-1)):
				var A=g.path[i]; var B=g.path[i+1]; var L=A.distance_to(B); var pr=[]
				for j in int(L/1.0)+1: pr.append(snapped(g.sdf(A.lerp(B,j/L)),0.1))
				print("  tratto ",i," ",A," -> ",B," ",pr)
			for i in g._pa.size():
				if min(g._pa[i].distance_to(g.path[last]),(g._pa[i]+g._ab[i]).distance_to(g.path[last]))<16: print("   prim ",i," ",g._pa[i]," ",g._ab[i]," r",g._ra[i]," ",g._rb[i]," fl",g._fl[i]," te",g._te[i])
	quit()
