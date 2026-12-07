local marks, last = {}, {}
local function publish(id) TriggerClientEvent('hex-circle:update',-1,id,marks[id] or {}) end
RegisterNetEvent('hex-circle:sync',function() TriggerClientEvent('hex-circle:snapshot',source,marks) end)
RegisterNetEvent('hex-circle:set',function(d)
 local id=source
 if type(d)~='table' or not Config.Placements[d.place] then return end
 local now=os.time(); if last[id] and now-last[id]<1 then return end
 local function integer(v,a,b) return type(v)=='number' and v==math.floor(v) and v>=a and v<=b end
 if not integer(d.sigil,1,50) or not integer(d.color,1,9) or not integer(d.size,1,100) or not integer(d.opacity,10,100) or not integer(d.duration,0,Config.MaxDuration) then return end
 if not integer(d.thickness,Config.MinThickness,Config.MaxThickness) then return end
 if d.rotation~="none" and d.rotation~="cw" and d.rotation~="ccw" then return end
 if not integer(d.rotationSpeed,1,100) then return end
 if type(d.firefly)~="boolean" or not integer(d.orbSpeed,1,100) or not integer(d.orbSize,1,100) or not integer(d.orbBob,0,100) or not integer(d.orbHeight,0,100) then return end
 if not integer(d.glow,0,Config.CenterGlowMax) or not integer(d.orbGlow,0,Config.FireflyMaxGlow) then return end
 if type(d.smoke)~="boolean" or not integer(d.smokeIntensity,0,100) or type(d.smokeHeight)~="number" or d.smokeHeight~=d.smokeHeight or math.abs(d.smokeHeight)>Config.SmokeHeightLimit then return end
 if type(d.tube)~="boolean" or not integer(d.depth,10,300) or not (d.sides==6 or d.sides==8 or d.sides==12 or d.sides==16) then return end
 local a=d.adjust or {0,0,0}
 if type(a)~='table' then return end
 for i=1,3 do if type(a[i])~='number' or a[i]~=a[i] or math.abs(a[i])>Config.PositionLimit then return end end
 local tilt=d.tilt or {0,0,0}
 if type(tilt)~='table' then return end
 for i=1,3 do if type(tilt[i])~='number' or tilt[i]~=tilt[i] or math.abs(tilt[i])>360 then return end end
 last[id]=now; marks[id]=marks[id] or {}; marks[id][d.place]={tube=d.tube,depth=d.depth,sides=d.sides,sigil=d.sigil,color=d.color,size=d.size,opacity=d.opacity,thickness=d.thickness,rotation=d.rotation,rotationSpeed=d.rotationSpeed,firefly=d.firefly,orbSpeed=d.orbSpeed,orbSize=d.orbSize,orbBob=d.orbBob,orbHeight=d.orbHeight,orbGlow=d.orbGlow,smoke=d.smoke,smokeIntensity=d.smokeIntensity,smokeHeight=d.smokeHeight,glow=d.glow,adjust={a[1],a[2],a[3]},tilt={tilt[1],tilt[2],tilt[3]},expires=d.duration==0 and 0 or now+d.duration}; publish(id)
end)
RegisterNetEvent('hex-circle:clear',function(place)
 local id=source; if not marks[id] then return end
 if place=='all' then marks[id]=nil elseif place=='hands' then for k in pairs(marks[id]) do if k=='leftpalm' or k=='rightpalm' or k=='leftback' or k=='rightback' then marks[id][k]=nil end end elseif Config.Placements[place] then marks[id][place]=nil end; publish(id)
end)
RegisterCommand('adminhexcircleclear',function(source) if source~=0 and not IsPlayerAceAllowed(source,Config.AdminAce) then return end marks={}; TriggerClientEvent('hex-circle:snapshot',-1,marks) end,false)
AddEventHandler('playerDropped',function() local id=source; marks[id]=nil; last[id]=nil; publish(id) end)
CreateThread(function() while true do Wait(1000); local now=os.time(); for id,m in pairs(marks) do local changed=false; for k,v in pairs(m) do if v.expires~=0 and v.expires<=now then m[k]=nil; changed=true end end; if changed then publish(id) end end end end)
