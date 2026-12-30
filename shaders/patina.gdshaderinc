uniform sampler2DArray material_map : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray grain_map : repeat_enable, filter_linear_mipmap;
// Coordinate solidali al materiale. Le derivate trasportano il rilievo dalla posa di riposo alla vista.
vec4 surface_grain(vec3 p,float layer,vec3 eye_pos,inout vec3 normal){
	vec3 u=vec3(p.x,-p.y,p.z);
	vec3 du=dFdx(u), dv=dFdy(u);
	#ifdef REST_SURFACE
	vec3 w=abs(rest_normal);
#else
	vec3 w=abs(cross(du,dv));
#endif
	w/=max(max(w.x,max(w.y,w.z)),1e-12);
	w=w*w*w*w;
	w/=max(w.x+w.y+w.z,1e-8);
	vec3 a=vec3(u.zy,layer), b=vec3(u.xz,layer), c=vec3(u.xy,layer);
	vec3 tint=texture(material_map,a).rgb*w.x+texture(material_map,b).rgb*w.y+texture(material_map,c).rgb*w.z;
	vec4 x=texture(grain_map,a),y=texture(grain_map,b),z=texture(grain_map,c);
	vec2 sx=x.xy*2.-1.,sy=y.xy*2.-1.,sz=z.xy*2.-1.;
	vec3 slope=vec3(0.,-sx.y,sx.x)*w.x+vec3(sy.x,0.,-sy.y)*w.y+vec3(sz.x,-sz.y,0.)*w.z;
	vec3 dx=dFdx(eye_pos),dy=dFdy(eye_pos);
	vec3 r=cross(dy,normal),t=cross(normal,dx);
	float det=dot(dx,r);
	vec3 grad=(r*dot(slope,du)+t*dot(slope,dv))*sign(det)/max(abs(det),1e-10);
	normal=normalize(normal+grad*(.69/max(1.,length(grad))));
	return vec4(tint,dot(w,vec3(x.a,y.a,z.a)));
}
