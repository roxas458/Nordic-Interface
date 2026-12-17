-- A read-only schematic of named exterior cells. Native terrain maps remain in MyGUI.
local nav=require('scripts.nordic.navigation')
local M={}
local function finite(x) return type(x)=='number' and x==x and math.abs(x)<1e9 end
local function valid(p) return type(p)=='table' and finite(p.x) and finite(p.y) and type(p.space)=='string' and type(p.label)=='string' end
local function id(space,x,y) return space..':'..math.floor(x/8192)..':'..math.floor(y/8192) end
M.id=id
function M.project(x,y,cx,cy,scale,sx,sy) return sx+(x-cx)*scale,sy-(y-cy)*scale end
function M.new(d)
 local a={active=nil,visited={},waypoint=nil,dirty=true,all=false,zoom=1,index=1,first=1}
 local function clear() if a.element then a.element:destroy(); a.element=nil end end
 local function exterior() local c=d.player.cell; if c and c.isExterior then return c.worldSpaceId or '',d.player.position end end
 function a.visit()
  local space,pos=exterior(); if not space then return end
  local k=id(space,pos.x,pos.y); if not a.visited[k] then a.visited[k]=true; a.dirty=true end
 end
 function a.close() clear(); a.active=nil end
 function a.request() a.active='atlas'; a.dirty=true; d.UI.setMode('Interface',{windows={}}) end
 function a.native() clear(); a.active='native'; d.UI.setMode('Interface',{windows={'Map'}}) end
 function a.resume() a.close(); d.UI.setMode() end
 function a.save() return {visited=a.visited,waypoint=a.waypoint} end
 function a.reset(saved)
  a.close(); a.visited={}; a.waypoint=nil; a.all=false; a.zoom=1; a.index=1; a.first=1; a.cx=nil; a.cy=nil; a.space=nil; a.dirty=true
  if type(saved)=='table' then
   if type(saved.visited)=='table' then for k,v in pairs(saved.visited) do if type(k)=='string' and v==true then a.visited[k]=true end end end
   if valid(saved.waypoint) then a.waypoint=saved.waypoint end
  end
 end
 local function set(p) if valid(p) then a.waypoint={x=p.x,y=p.y,space=p.space,label=p.label}; a.dirty=true; d.trackChanged() end end
 local function remove() a.waypoint=nil; a.dirty=true; d.trackChanged() end
 local function selected() return a.rows and a.rows[a.index] end
 local function choose(i) a.index=math.max(1,math.min(i,#(a.rows or {}))); a.dirty=true end
 local function center() local space,pos=exterior(); if space then a.cx,a.cy,a.space=pos.x,pos.y,space; a.dirty=true end end
 local function selectedCenter() local r=selected(); if r then a.cx,a.cy=r.x,r.y; a.dirty=true end end
 local function questTarget(loc)
  local quests=d.types.Player.quests(d.player)
  for _,q in ipairs(d.cfg.quests or {}) do
   local state=quests[q.id]
   if d.journal.isTracked(q.id) and state and state.started and not state.finished and state.stage>=q.minStage and state.stage<=q.maxStage then
    for _,n in ipairs(q.cellNames) do if n:lower()==(loc.name or ''):lower() or n:lower()==loc.label:lower() then return true end end
   end
  end
  return false
 end
 local function draw(w,h)
  local s=math.min(w/1280,h/720); local fs=math.max(10,math.floor(17*s)); local space,pos=exterior()
  if space and (a.space~=space or not a.cx) then center() end
  local rows={}; local old=selected(); local seen={}
  for _,r in ipairs(d.locations()) do
   if valid(r) and r.space==a.space then
    local k=id(r.space,r.x,r.y)..':'..r.label
    if not seen[k] and (a.all or a.visited[id(r.space,r.x,r.y)] or questTarget(r)) then rows[#rows+1]=r; seen[k]=true end
   end
  end
  table.sort(rows,function(x,y) if x.label~=y.label then return x.label<y.label end; if x.x~=y.x then return x.x<y.x end; return x.y<y.y end)
  a.rows=rows; if old then for i,r in ipairs(rows) do if r==old then a.index=i; break end end end
  a.index=math.max(1,math.min(a.index,#rows))
  local c={}; local function add(o) c[#c+1]=o end
  local function txt(n,x,y,ww,hh,str,bright,center,wrap) return d.text(n,x,y,ww,hh,str,fs,bright and d.white or d.dim,center,wrap) end
  local function button(n,x,y,ww,hh,str,fn) add(d.click(txt(n,x,y,ww,hh,str,true,true),fn)) end
  local function rect(n,x,y,ww,hh,col,alpha) add(d.rect(n,x,y,ww,hh,col,alpha)) end
  local split=w*.30; local mx,my,mw,mh=split+15*s,78*s,w-split-30*s,h-157*s
  rect('ashade',0,0,w,h,d.rgb(.02,.025,.03),.66); rect('alistbg',0,0,split,h,d.rgb(.02,.025,.03),.55)
  rect('aseparator',split,0,1,h,d.white,.45)
  add(txt('atitle',16*s,10*s,split-32*s,40*s,d.L('mapTitle'),true,false))
  button('afilter',8*s,54*s,split-16*s,40*s,d.L(a.all and 'mapAll' or 'mapVisited'),function() a.all=not a.all; a.index=1; a.first=1; a.dirty=true end)
  local rh=34*s; local max=math.max(1,math.floor((h-225*s)/rh))
  a.first=math.max(1,math.min(a.first,math.max(1,#rows-max+1)))
  if a.index<a.first then a.first=a.index elseif a.index>=a.first+max then a.first=a.index-max+1 end
  for i=a.first,math.min(#rows,a.first+max-1) do
   local r=rows[i]; local y=102*s+(i-a.first)*rh
   if i==a.index then rect('asel'..i,8*s,y,split-16*s,rh,d.white,.10) end
   local prefix=questTarget(r) and '◆ ' or (a.visited[id(r.space,r.x,r.y)] and '◇ ' or '· ')
   add(d.click(txt('arow'..i,18*s,y,split-36*s,rh,prefix..r.label,i==a.index,false,true),function() choose(i); selectedCenter() end))
  end
  if #rows==0 then add(txt('aempty',16*s,105*s,split-32*s,100*s,d.L('mapEmpty'),false,true,true)) end
  button('aprev',8*s,h-112*s,split*.23,32*s,'‹',function() choose(a.index-max) end)
  button('anext',split*.75,h-112*s,split*.23,32*s,'›',function() choose(a.index+max) end)
  add(txt('acount',split*.25,h-112*s,split*.50,32*s,a.index..' / '..#rows,false,true))
  button('aset',8*s,h-76*s,split-16*s,34*s,d.L('mapSet'),function() set(selected()) end)
  add(txt('aschematic',mx,8*s,mw,34*s,d.L('mapSchematic'),true,true))
  add(txt('awaypoint',mx,43*s,mw,28*s,d.L('mapTarget')..': '..(a.waypoint and a.waypoint.label or '—'),true,true,true))
  rect('agridbg',mx,my,mw,mh,d.rgb(.09,.12,.13),.85)
  local scale=math.min(mw,mh)/(8192*20)*a.zoom; local cx,cy=a.cx or 0,a.cy or 0; local sx,sy=mx+mw/2,my+mh/2
  local function point(x,y) return M.project(x,y,cx,cy,scale,sx,sy) end
  local step=8192; while step*scale<28*s do step=step*2 end
  local gx=math.floor((cx-mw/(2*scale))/step)*step
  local gy=math.floor((cy-mh/(2*scale))/step)*step
  local j=0; for x=gx,cx+mw/(2*scale),step do local px=point(x,cy); if px>=mx and px<mx+mw then j=j+1; rect('av'..j,px,my,1,mh,d.white,.12) end end
  j=0; for y=gy,cy+mh/(2*scale),step do local _,py=point(cx,y); if py>=my and py<my+mh then j=j+1; rect('ah'..j,mx,py,mw,1,d.white,.12) end end
  local function within(x,y) return x>mx+12*s and x<mx+mw-12*s and y>my+12*s and y<my+mh-12*s end
  for i,r in ipairs(rows) do local x,y=point(r.x,r.y); if within(x,y) then
   local path=questTarget(r) and 'quest.png' or 'location.png'; local size=i==a.index and 24*s or 16*s
   add(d.click(d.img('apin'..i,x-size/2,y-size/2,size,size,'textures/nordic/'..path,a.visited[id(r.space,r.x,r.y)] and 1 or .7),function() choose(i) end))
  end end
  if pos and space==a.space then local x,y=point(pos.x,pos.y); if within(x,y) then add(d.img('aplayer',x-11*s,y-11*s,22*s,22*s,'textures/nordic/map_arrow.png')) end end
  if a.waypoint and a.waypoint.space==a.space then local x,y=point(a.waypoint.x,a.waypoint.y); if within(x,y) then add(d.img('acustom',x-12*s,y-12*s,24*s,24*s,'textures/nordic/waypoint.png')) end end
  add(txt('anorth',mx+5*s,my+3*s,32*s,26*s,'N',true,true))
  local function pan(dx,dy) a.cx=(a.cx or 0)+dx*8192/a.zoom; a.cy=(a.cy or 0)+dy*8192/a.zoom; a.dirty=true end
  button('apanw',mx+mw-144*s,my+3*s,32*s,28*s,'‹',function() pan(-1,0) end)
  button('apann',mx+mw-108*s,my+3*s,32*s,28*s,'↑',function() pan(0,1) end)
  button('apans',mx+mw-72*s,my+3*s,32*s,28*s,'↓',function() pan(0,-1) end)
  button('apane',mx+mw-36*s,my+3*s,32*s,28*s,'›',function() pan(1,0) end)
  if not space then add(txt('ainter',mx,my+mh*.42,mw,mh*.16,d.L('mapInterior'),true,true,true)) end
  local fy=h-73*s; local bw=mw/5
  button('azminus',mx,fy,bw,32*s,'−',function() a.zoom=nav.clamp(a.zoom/1.5,.25,8); a.dirty=true end)
  button('azplus',mx+bw,fy,bw,32*s,'+',function() a.zoom=nav.clamp(a.zoom*1.5,.25,8); a.dirty=true end)
  button('acenter',mx+bw*2,fy,bw,32*s,d.L('mapCenter'),center)
  button('afocus',mx+bw*3,fy,bw,32*s,d.L('mapFocus'),selectedCenter)
  button('aclear',mx+bw*4,fy,bw,32*s,d.L('mapClear'),remove)
  local fy=h-36*s; button('anative',mx,fy,mw*.48,34*s,d.L('mapNative'),a.native)
  button('ahere',mx+mw*.49,fy,mw*.25,34*s,d.L('mapHere'),function() if space then set({space=space,x=pos.x,y=pos.y,label=d.L('mapHere')}) end end)
  button('aclose',mx+mw*.76,fy,mw*.24,34*s,d.L('mapExit'),a.resume)
  local l=d.layout('NordicAtlas',w,h,c); if a.element then a.element.layout=l; a.element:update() else a.element=d.ui.create(l) end
 end
 function a.update(w,h) if a.active~='atlas' then return end; if a.dirty or a.w~=w or a.h~=h then draw(w,h); a.dirty=false; a.w,a.h=w,h end end
 function a.key(k,keys)
  if a.active~='atlas' then return false end
  if k==keys.UpArrow then choose(a.index-1)
  elseif k==keys.DownArrow then choose(a.index+1)
  elseif k==keys.Enter then set(selected())
  elseif k==keys.LeftArrow then a.cx=(a.cx or 0)-8192/a.zoom; a.dirty=true
  elseif k==keys.RightArrow then a.cx=(a.cx or 0)+8192/a.zoom; a.dirty=true
  else return false end; return true
 end
 return a
end
return M
