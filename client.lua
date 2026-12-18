local marks, nearby, preview, opened = {}, {}, nil, false
local adjusting=false
local function stamp(data)
 for _,d in pairs(data) do d.localStart=GetGameTimer() end
 return data
end
local designs=json.decode(LoadResourceFile(GetCurrentResourceName(),'html/sigils.json'))
local function close() opened=false; adjusting=false; preview=nil; SetNuiFocus(false,false); SendNUIMessage({action='close'}) end
RegisterNetEvent('hex-circle:snapshot',function(data) marks=data; for _,m in pairs(marks) do stamp(m) end end)
RegisterNetEvent('hex-circle:update',function(id,data) marks[tostring(id)]=nil; marks[tonumber(id)]=stamp(data) end)
RegisterCommand('hexcircle',function(_,args) if args[1]=='clear' then TriggerServerEvent('hex-circle:clear',args[2] or 'all'); return end; if adjusting then return end; opened=true; SetNuiFocus(true,true); SendNUIMessage({action='open',tubeDepth=Config.TubeDefaultDepth,tubeSides=Config.TubeDefaultSides,duration=Config.DefaultDuration,size=Config.DefaultSize,thickness=Config.DefaultThickness,minThickness=Config.MinThickness,maxThickness=Config.MaxThickness,orbBob=Config.FireflyDefaultBob,orbHeight=Config.FireflyDefaultHeight,glow=Config.CenterGlowDefault,glowMax=Config.CenterGlowMax,orbGlow=Config.FireflyDefaultGlow,orbGlowMax=Config.FireflyMaxGlow,smokeIntensity=Config.SmokeDefaultIntensity,smokeHeight=Config.SmokeDefaultHeight,smokeHeightLimit=Config.SmokeHeightLimit}) end,false)
RegisterNUICallback('close',function(_,cb) close(); cb(true) end)
RegisterNUICallback('preview',function(d,cb) if Config.Placements[d.place] and designs[d.sigil] and Config.Colors[d.color] then d.adjust=(preview and preview.place==d.place and preview.adjust) or {0,0,0}; d.tilt=(preview and preview.place==d.place and preview.tilt) or {0,0,0}; d.localStart=(preview and preview.rotation==d.rotation and preview.rotationSpeed==d.rotationSpeed and preview.localStart) or GetGameTimer(); preview=d end; cb(true) end)
RegisterNUICallback('apply',function(d,cb) if preview then TriggerServerEvent('hex-circle:set',preview) end; close(); cb(true) end)
RegisterNUICallback('clear',function(d,cb) TriggerServerEvent('hex-circle:clear',d.place); preview=nil; cb(true) end)
CreateThread(function() Wait(1000); TriggerServerEvent('hex-circle:sync'); while true do local list={}; local pos=GetEntityCoords(PlayerPedId()); for id,m in pairs(marks) do local p=GetPlayerFromServerId(tonumber(id)); if p~=-1 and next(m) then local ped=GetPlayerPed(p); if DoesEntityExist(ped) and #(GetEntityCoords(ped)-pos)<=Config.Distance then list[#list+1]={ped=ped,m=m} end end end; nearby=list; Wait(350) end end)
local function rotate(x,y,z,r) local a,b,c=math.rad(r[1]),math.rad(r[2]),math.rad(r[3]); y,z=y*math.cos(a)-z*math.sin(a),y*math.sin(a)+z*math.cos(a); x,z=x*math.cos(b)+z*math.sin(b),-x*math.sin(b)+z*math.cos(b); x,y=x*math.cos(c)-y*math.sin(c),x*math.sin(c)+y*math.cos(c); return x,y,z end
-- Cache only ground elevation, never horizontal position or foot animation.
local groundCache={}
local function groundZ(ped,pos)
 local now=GetGameTimer()
 local state=groundCache[ped]
 if not state or now-state.last>1000 or #(pos-state.pos)>3.0 then
  local target=pos.z-GetEntityHeightAboveGround(ped)
  state={z=target,target=target,last=now,sample=now,pos=pos}
  groundCache[ped]=state
 else
  if now-state.sample>=50 then
   state.target=pos.z-GetEntityHeightAboveGround(ped)
   state.sample=now
  end
  local dt=math.max(0,now-state.last)/1000
  if math.abs(state.target-state.z)>1.5 then state.z=state.target else
   state.z=state.z+(state.target-state.z)*(1-math.exp(-dt/math.max(0.01,Config.GroundSmoothing or 0.12)))
  end
  state.last=now; state.pos=pos
 end
 return state.z
end
CreateThread(function()
 while true do
  Wait(5000)
  local now=GetGameTimer()
  for ped,state in pairs(groundCache) do
   if not DoesEntityExist(ped) or now-state.last>2000 then groundCache[ped]=nil end
  end
 end
end)
-- Local looped particles, reconciled against the visible sigils each frame.
local smokeHandles, smokeSeen = {}, {}
local function stopSmoke(key)
 local h=smokeHandles[key]
 if h then StopParticleFxLooped(h.handle,false); smokeHandles[key]=nil end
end
local function drawSmoke(ped,place,d,center)
 if not d.smoke or (tonumber(d.smokeIntensity) or 0)<=0 then return end
 local key=tostring(ped)..':'..place
 smokeSeen[key]=true
 local amount=math.max(0,math.min(100,d.smokeIntensity))/100
 local height=math.max(-Config.SmokeHeightLimit,math.min(Config.SmokeHeightLimit,tonumber(d.smokeHeight) or 0))
 local pos=center+vector3(0.0,0.0,height)
 local scale=math.max(0.05,Config.SmokeMaxScale*amount)
 local state=smokeHandles[key]
 local h=state and state.handle
 if h and not DoesParticleFxLoopedExist(h) then smokeHandles[key]=nil; h=nil; state=nil end
 if not h then
  if not HasNamedPtfxAssetLoaded(Config.SmokeAsset) then RequestNamedPtfxAsset(Config.SmokeAsset); return end
  UseParticleFxAsset(Config.SmokeAsset)
  h=StartParticleFxLoopedAtCoord(Config.SmokeEffect,pos.x,pos.y,pos.z,0.0,0.0,0.0,scale,false,false,false,false)
  if not h or h==0 then return end
  state={handle=h}; smokeHandles[key]=state
 end
 SetParticleFxLoopedOffsets(h,pos.x,pos.y,pos.z,0.0,0.0,0.0)
 if state.scale~=scale then SetParticleFxLoopedScale(h,scale); state.scale=scale end
 local alpha=Config.SmokeMaxAlpha*amount
 if state.alpha~=alpha then SetParticleFxLoopedAlpha(h,alpha); state.alpha=alpha end
end
-- Cache normalized tube rings per design and quality; width/depth applied at draw time.
local tubeCache={}
local function tubeMesh(id,design,sides)
 local key=id..':'..sides
 if tubeCache[key] then return tubeCache[key] end
 local mesh={}
 local function ring(x,y,nx,ny,rad,z,tx,ty,shift)
  local r={}
  for j=0,sides-1 do
   local a=j*2*math.pi/sides
   r[j+1]={x,y,nx*math.cos(a)*rad+tx*shift,ny*math.cos(a)*rad+ty*shift,math.sin(a)*rad+z}
  end
  return r
 end
 for _,path in ipairs(design.paths) do
  local pts={}
  for _,q in ipairs(path) do local l=pts[#pts]; if not l or math.abs(q[1]-l[1])+math.abs(q[2]-l[2])>1e-6 then pts[#pts+1]=q end end
  local n=#pts
  if n>1 then
   local closed=math.abs(pts[1][1]-pts[n][1])+math.abs(pts[1][2]-pts[n][2])<1e-6
   if closed then n=n-1 end
   if n>1 then
    local rings={}
    local function tangent(a,b) local x,y=b[1]-a[1],b[2]-a[2]; local l=math.sqrt(x*x+y*y); return x/l,y/l end
    for i=1,n do
     local q=pts[i]; local ax,ay,bx,by
     if i>1 or closed then ax,ay=tangent(pts[(i-2)%n+1],q) end
     if i<n or closed then bx,by=tangent(q,pts[i%n+1]) end
     ax,ay=ax or bx,ay or by; bx,by=bx or ax,by or ay
     local tx,ty=ax+bx,ay+by; local len=math.sqrt(tx*tx+ty*ty)
     if len<1e-6 then tx,ty=bx,by else tx,ty=tx/len,ty/len end
     local nx,ny=-ty,tx
     local capSteps=math.max(2,math.floor(sides/4))
     if not closed and i==1 then for k=capSteps,1,-1 do local a=k*math.pi/(2*capSteps); rings[#rings+1]=ring(q[1],q[2],nx,ny,math.cos(a),0,tx,ty,-math.sin(a)) end end
     rings[#rings+1]=ring(q[1],q[2],nx,ny,1,0,tx,ty,0)
     if not closed and i==n then for k=1,capSteps do local a=k*math.pi/(2*capSteps); rings[#rings+1]=ring(q[1],q[2],nx,ny,math.cos(a),0,tx,ty,math.sin(a)) end end
    end
    mesh[#mesh+1]={rings=rings,closed=closed}
   end
  end
 end
 tubeCache[key]=mesh; return mesh
end
local function drawTube(d,design,center,u,v,scale,width,color,alpha,ped)
 local distance=#(GetEntityCoords(PlayerPedId())-GetEntityCoords(ped))
 if distance>Config.TubeDistance then return false end
 local sides=tonumber(d.sides) or Config.TubeDefaultSides
 if sides~=6 and sides~=8 and sides~=12 and sides~=16 then sides=8 end
 if distance>Config.TubeLowDetailDistance then sides=6 end
 local mesh=tubeMesh(d.sigil,design,sides)
 local normal=vector3(u.y*v.z-u.z*v.y,u.z*v.x-u.x*v.z,u.x*v.y-u.y*v.x)
 local radius=width/2; local depth=radius*math.max(10,math.min(300,tonumber(d.depth) or 100))/100
 local shades={}
 for j=1,sides do local shade=0.70+0.30*math.sin((j-0.5)*2*math.pi/sides); shades[j]={math.floor(color[1]*shade),math.floor(color[2]*shade),math.floor(color[3]*shade)} end
 local function tri(a,b,c,r,g,bl)
  DrawPoly(a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,r,g,bl,alpha)
 end
 for _,path in ipairs(mesh) do
  local rings={}
  for i,ring in ipairs(path.rings) do
   local world={}; for j,q in ipairs(ring) do world[j]=center+u*(q[1]*scale+q[3]*radius)+v*(q[2]*scale+q[4]*radius)+normal*(q[5]*depth) end; rings[i]=world
  end
  for i=1,(path.closed and #rings or #rings-1) do
   local a,b=rings[i],rings[i%#rings+1]
   for j=1,sides do
    local k=j%sides+1
    local rgb=shades[j]; local r,g,bl=rgb[1],rgb[2],rgb[3]
    tri(a[j],b[j],a[k],r,g,bl); tri(a[k],b[j],b[k],r,g,bl)
   end
  end
 end
 return true
end

local flatCache={}
local function flatMesh(id,design)
 local steps=math.max(4,math.min(32,math.floor(Config.RoundSegments or 16)))
 local key=id..':'..steps
 if flatCache[key] then return flatCache[key] end
 -- Rounded stroke joins and caps. Only fill the outside wedge at a bend,
 -- avoiding full overlapping discs at every vertex.
 local mesh={}

 local function point(x,y) return {x,y,0,0} end
 local function offset(p,x,y) return {p[1],p[2],x,y} end
 local function tri(a,b,c) mesh[#mesh+1]={a,b,c} end
 local function arc(c,angle,sweep)
  local n=math.max(1,math.ceil(math.abs(sweep)/(2*math.pi)*steps))
  local prev=offset(c,math.cos(angle),math.sin(angle))
  for j=1,n do
   local t=angle+sweep*j/n
   local nextp=offset(c,math.cos(t),math.sin(t))
   tri(c,prev,nextp); prev=nextp
  end
 end
 for _,path in ipairs(design.paths) do
  local pts={}
  for _,q in ipairs(path) do
   local last=pts[#pts]
   if not last or math.abs(q[1]-last[1])+math.abs(q[2]-last[2])>0.000001 then pts[#pts+1]=q end
  end
  local n=#pts
  if n>=2 then
   local closed=math.abs(pts[1][1]-pts[n][1])+math.abs(pts[1][2]-pts[n][2])<0.000001
   if closed then n=n-1 end
   local count=closed and n or n-1
   local angles={}
   for i=1,count do
    local a,b=pts[i],pts[i%n+1]
    local angle=math.atan(b[2]-a[2],b[1]-a[1]); angles[i]=angle
    local ox,oy=-math.sin(angle),math.cos(angle)
    local first,last=point(a[1],a[2]),point(b[1],b[2])
    local fp,fm,lp,lm=offset(first,ox,oy),offset(first,-ox,-oy),offset(last,ox,oy),offset(last,-ox,-oy)
    tri(fp,fm,lp); tri(fm,lm,lp)
   end
   for i=closed and 1 or 2,closed and n or n-1 do
    local incoming=angles[(i-2)%count+1]; local outgoing=angles[i]
    local turn=(outgoing-incoming+math.pi)%(2*math.pi)-math.pi
    if math.abs(turn)>0.00001 then
     arc(point(pts[i][1],pts[i][2]),incoming+(turn>0 and -math.pi/2 or math.pi/2),turn)
    end
   end
   if not closed then
    arc(point(pts[1][1],pts[1][2]),angles[1]+math.pi/2,math.pi)
    arc(point(pts[n][1],pts[n][2]),angles[count]-math.pi/2,math.pi)
   end
  end
 end
 flatCache[key]=mesh
 return mesh
end
local glowDirections={}
for j=0,32 do local a=j*2*math.pi/32; glowDirections[j]={math.cos(a),math.sin(a)} end
-- Stable model-relative halo anchor, independent of animated head bones.
local haloModelHeights={}
local function haloAnchor(ped)
 local model=GetEntityModel(ped)
 local height=haloModelHeights[model]
 if not height then
  local _,upper=GetModelDimensions(model)
  height=math.max(0.0,upper.z-0.15)
  haloModelHeights[model]=height
 end
 local pos=GetEntityCoords(ped)
 return vector3(pos.x,pos.y,pos.z+height)
end
local function draw(ped,place,d)
 local p=Config.Placements[place]; local design=designs[d.sigil]; local color=Config.Colors[d.color]; if not p or not design or not color then return end
 local a=d.adjust or {0,0,0}; local o={p.offset[1]+a[1],p.offset[2]+a[2],p.offset[3]+a[3]}
 local center,u,v
 if p.ground then
  local pos=GetEntityCoords(ped)
  local h=math.rad(GetEntityHeading(ped))
  u=vector3(math.cos(h),math.sin(h),0.0)
  v=vector3(-math.sin(h),math.cos(h),0.0)
  center=vector3(pos.x,pos.y,groundZ(ped,pos))+vector3(o[1],o[2],o[3])
 else
  if p.halo then
   center=haloAnchor(ped)+vector3(o[1],o[2],o[3])
  else
   if GetPedBoneIndex(ped,p.bone)==-1 then return end
   center=GetPedBoneCoords(ped,p.bone,0.0,0.0,0.0)+vector3(o[1],o[2],o[3])
  end
  local h=math.rad(GetEntityHeading(ped)); u=vector3(math.cos(h),math.sin(h),0.0); v=vector3(-math.sin(h),math.cos(h),0.0)
 end
 drawSmoke(ped,place,d,center)
 local tilt=d.tilt or {0,0,0}
 local normal=vector3(0.0,0.0,1.0)
 local x,y,z=rotate(1,0,0,tilt); local nu=u*x+v*y+normal*z
 x,y,z=rotate(0,1,0,tilt); v=u*x+v*y+normal*z; u=nu

 local orbitU,orbitV=u,v
 if d.rotation=='cw' or d.rotation=='ccw' then
  local speed=Config.MinRotationSpeed+(Config.MaxRotationSpeed-Config.MinRotationSpeed)*((d.rotationSpeed or Config.DefaultRotationSpeed)-1)/99
  local angle=math.rad(((GetGameTimer()-(d.localStart or GetGameTimer()))/1000*speed)%360)*(d.rotation=='cw' and -1 or 1)
  local c,s=math.cos(angle),math.sin(angle)
  u,v=u*c+v*s,v*c-u*s
 end
 local scale=p.base*d.size/200; local alpha=math.floor(255*d.opacity/100)
 local width=Config.StrokeRatio*scale*2*math.max(Config.MinThickness,math.min(Config.MaxThickness,tonumber(d.thickness) or Config.DefaultThickness))/100
 -- Soft center illumination, independent of fireflies.
 local glowMultiplier=math.max(0,math.min(Config.CenterGlowMax,tonumber(d.glow) or Config.CenterGlowDefault))/100
 if Config.CenterGlow and glowMultiplier>0 and alpha>0 and color[1]+color[2]+color[3]>0 then
  local glowRadius=scale*Config.CenterGlowRadiusRatio
  local n=vector3(u.y*v.z-u.z*v.y,u.z*v.x-u.x*v.z,u.x*v.y-u.y*v.x)
  local origin=center-n*0.002
  -- Concentric non-overlapping bands approximate a radial falloff.
  local bands,segments=10,32
  local directions={}
  for j=0,segments do local q=glowDirections[j]; directions[j]=u*q[1]+v*q[2] end
  for band=1,bands do
   local inner=glowRadius*(band-1)/bands
   local outer=glowRadius*band/bands
   local ga=math.min(255,math.floor(Config.CenterGlowAlpha*glowMultiplier*(alpha/255)*(1-(band-0.5)/bands)^2+0.5))
   if ga>0 then
    local function glowTri(a,b,c)
     DrawPoly(a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,color[1],color[2],color[3],ga)
     DrawPoly(c.x,c.y,c.z,b.x,b.y,b.z,a.x,a.y,a.z,color[1],color[2],color[3],ga)
    end
    for j=0,segments-1 do
     local va,vb=directions[j],directions[j+1]
     local ia,ib,oa,ob=origin+va*inner,origin+vb*inner,origin+va*outer,origin+vb*outer
     glowTri(ia,oa,ob)
     if band>1 then glowTri(ia,ob,ib) end
    end
   end
  end
  DrawLightWithRange(center.x,center.y,center.z+0.025,color[1],color[2],color[3],math.max(0.05,scale*2*Config.CenterGlowRangeRatio),Config.CenterGlowIntensity*glowMultiplier*alpha/255)
 end
 if d.firefly then
  local orbGlow=math.max(0,math.min(Config.FireflyMaxGlow,tonumber(d.orbGlow) or Config.FireflyDefaultGlow))/100
  local t=GetGameTimer()/1000
  local speed=Config.FireflyMinSpeed+(Config.FireflyMaxSpeed-Config.FireflyMinSpeed)*((d.orbSpeed or 30)-1)/99
  local radius=(Config.FireflyMinRadius+(Config.FireflyMaxRadius-Config.FireflyMinRadius)*((d.orbSize or 15)-1)/99)*math.max(0.35,math.min(4.0,scale/0.5))
  local normal=vector3(orbitU.y*orbitV.z-orbitU.z*orbitV.y,orbitU.z*orbitV.x-orbitU.x*orbitV.z,orbitU.x*orbitV.y-orbitU.y*orbitV.x)
  local normalLength=#normal
  if normalLength>0.0001 then normal=normal/normalLength end
  local lift=vector3(0.0,0.0,1.0)
  local factor=math.max(0.1,math.min(4.0,scale/0.5))
  local bob=Config.FireflyMaxBob*factor*math.max(0,math.min(100,tonumber(d.orbBob) or Config.FireflyDefaultBob))/100
  local height=Config.FireflyMaxHeight*factor*math.max(0,math.min(100,tonumber(d.orbHeight) or Config.FireflyDefaultHeight))/100
  local r,g,b=color[1],color[2],color[3]
  -- Black cannot emit black light; use a dim neutral glow for visibility.
  if r+g+b==0 then r,g,b=90,90,90 end
  for i=1,math.max(1,math.min(12,Config.FireflyCount)) do
   local angle=math.rad((t*speed)%360)+i*2*math.pi/Config.FireflyCount
   local orbit=scale*(1.12+0.08*math.sin(t*1.4+i))
   local pos=center+orbitU*(math.cos(angle)*orbit)+orbitV*(math.sin(angle)*orbit)+normal*radius*1.5+lift*(height+bob*math.sin(t*2+i))
   DrawMarker(28,pos.x,pos.y,pos.z,0.0,0.0,0.0,0.0,0.0,0.0,radius*2,radius*2,radius*2,r,g,b,alpha,false,false,2,false,nil,nil,false)
   if orbGlow>0 then
    DrawLightWithRange(pos.x,pos.y,pos.z,r,g,b,math.max(0.12,Config.FireflyLightRange*math.min(2.0,math.max(0.25,scale/0.5))),Config.FireflyLightIntensity*d.opacity/100*orbGlow)
   end
  end
 end
 if d.tube and drawTube(d,design,center,u,v,scale,width,color,alpha,ped) then return end
 local function tri(a,b,c)
  DrawPoly(a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,color[1],color[2],color[3],alpha)
  DrawPoly(c.x,c.y,c.z,b.x,b.y,b.z,a.x,a.y,a.z,color[1],color[2],color[3],alpha)
 end
 local radius=width/2
 local mesh=flatMesh(d.sigil,design)
 local world={}
 local function transform(q)
  local p=world[q]
  if not p then p=center+u*(q[1]*scale+q[3]*radius)+v*(q[2]*scale+q[4]*radius); world[q]=p end
  return p
 end
 for _,t in ipairs(mesh) do tri(transform(t[1]),transform(t[2]),transform(t[3])) end
end
CreateThread(function() while true do smokeSeen={}; if #nearby==0 and not preview then for key in pairs(smokeHandles) do stopSmoke(key) end; Wait(200) else for _,entry in ipairs(nearby) do if DoesEntityExist(entry.ped) then for place,d in pairs(entry.m) do if not (preview and entry.ped==PlayerPedId() and preview.place==place) then draw(entry.ped,place,d) end end end end; if preview then draw(PlayerPedId(),preview.place,preview) end; for key in pairs(smokeHandles) do if not smokeSeen[key] then stopSmoke(key) end end; Wait(0) end end end)
AddEventHandler('onResourceStop',function(r) if r==GetCurrentResourceName() then SetNuiFocus(false,false); for key in pairs(smokeHandles) do stopSmoke(key) end; RemoveNamedPtfxAsset(Config.SmokeAsset) end end)

RegisterNUICallback('move',function(d,cb)
 if not opened or not preview then cb({ok=false}); return end
 local a=preview.adjust or {0,0,0}
 local keys={ArrowLeft={1,-1},ArrowRight={1,1},ArrowUp={2,1},ArrowDown={2,-1},w={3,1},s={3,-1}}
 local k=keys[d.key]
 if d.key=='r' then a={0,0,0} elseif k then
  a[k[1]]=math.max(-Config.PositionLimit,math.min(Config.PositionLimit,a[k[1]]+k[2]*Config.PositionStep))
 end
 preview.adjust=a; cb({ok=true,adjust=a})
end)

RegisterNUICallback('adjust',function(d,cb)
 if not opened or adjusting or not Config.Placements[d.place] or not designs[d.sigil] or not Config.Colors[d.color] then cb(false); return end
 d.adjust=(preview and preview.place==d.place and preview.adjust) or {0,0,0}
 d.tilt=(preview and preview.tilt) or {0,0,0}; d.localStart=(preview and preview.localStart) or GetGameTimer(); preview=d; adjusting=true; SetNuiFocus(false,false); SendNUIMessage({action='adjust'}); cb(true)
end)
local function nudge(axis,sign)
 local a=preview.adjust
 a[axis]=math.max(-Config.PositionLimit,math.min(Config.PositionLimit,a[axis]+sign*Config.PositionStep))
end
CreateThread(function()
 local nextMove=0
 while true do
  if not adjusting or not preview then nextMove=0; Wait(150) else
   -- Leave look controls enabled; suppress locomotion and conflicting actions.
   for _,id in ipairs({30,31,32,33,34,35,172,173,174,175,44,20,73,26,38,51,45,177,200,24,25,37,21,22,23,75,140,141,142,143}) do DisableControlAction(0,id,true) end
   DisablePlayerFiring(PlayerId(),true)
   if IsDisabledControlJustPressed(0,177) or IsDisabledControlJustPressed(0,200) then
    close()
   elseif IsDisabledControlJustPressed(0,38) or IsDisabledControlJustPressed(0,51) then
    TriggerServerEvent('hex-circle:set',preview); close()
   else
    if IsDisabledControlJustPressed(0,45) then preview.adjust={0,0,0}; preview.tilt={0,0,0} end
    local now=GetGameTimer()
    if now>=nextMove then
     for _,k in ipairs({{174,1,-1},{175,1,1},{172,2,1},{173,2,-1},{32,3,1},{33,3,-1}}) do
      if IsDisabledControlPressed(0,k[1]) then nudge(k[2],k[3]) end
     end
     for _,k in ipairs({{44,3,1},{20,3,-1},{34,2,-1},{35,2,1},{73,1,1},{26,1,-1}}) do
      if IsDisabledControlPressed(0,k[1]) then preview.tilt[k[2]]=(preview.tilt[k[2]]+k[3]*Config.RotationStep)%360 end
     end
     nextMove=now+40
    end
   end
   Wait(0)
  end
 end
end)
