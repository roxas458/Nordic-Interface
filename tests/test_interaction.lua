local M=require('scripts.nordic.interaction')
local mt={}; local function vec(x,y,z) return setmetatable({x=x,y=y,z=z},mt) end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,b)return vec(a.x*b,a.y*b,a.z*b)end
local function kind(k)
    return {objectIsInstance=function(o)return o.kind==k end,record=function(o)return {name=o.name} end}
end
local T={NPC=kind('npc'),Door=kind('door'),Container=kind('container'),Item=kind('item'),Activator=kind('activator'),Actor={objectIsInstance=function(o)return o.kind=='npc' or o.kind=='creature' end,isDead=function(o)return o.dead==true end}}
local function obj(k,name,dist)
    return {kind=k,name=name,position=vec(0,dist,0),enabled=true,count=1,isValid=function(o)return not o.invalid end,type=T[k=='npc' and 'NPC' or k=='door' and 'Door' or k=='container' and 'Container' or k=='item' and 'Item' or k=='activator' and 'Activator' or 'NPC']}
end
local player=obj('npc','Player',0); local npc=obj('npc','Guard',100)
local result={hit=true,hitPos=vec(0,100,0),hitObject=npc}
local cfg={interactionPrompts=true,ambientSubtitles=true,subtitleRange=1500}
local active=false; local mode=1; local camera={MODE={FirstPerson=1,ThirdPerson=2},getMode=function()return mode end,getPosition=function()return vec(0,0,0)end,getTrackedPosition=function()return vec(0,0,0)end,viewportToWorldVector=function()return vec(0,1,0)end}
local d={cfg=cfg,types=T,player=player,camera=camera,v=function(x,y)return{x=x,y=y}end,L=function(k)return k end,nearby={castRenderingRay=function(a,b,opts) assert(opts.ignore==player and math.abs(b.y-192)<.001);return result end},core={getGMST=function(k)assert(k=='iMaxActivateDist');return 192 end,dialogue={voice={records={idle={infos={{id='x',text='Hello there'},{id='empty',text='  '}}}}}},sound={isSayActive=function()return active end}}}
local s=M.new(d)
assert(s.target().action=='talkObject' and s.target().name=='Guard' and s.target().key=='activateKey')
cfg.activationKeyLabel='E'; assert(s.target().key=='E')
npc.dead=true; assert(s.target().action=='searchObject'); npc.dead=false
for k,a in pairs({door='openObject',container='openObject',item='takeObject',activator='activateObject'}) do result.hitObject=obj(k,k,100); assert(s.target().action==a) end
result.hitObject=npc; result.hitPos=vec(0,193,0); assert(not s.target()); result.hitPos=vec(0,100,0)
result.hit=false; assert(not s.target()); result.hit=true; result.hitObject=nil; assert(not s.target()); result.hitObject=npc
npc.enabled=false; assert(not s.target()); npc.enabled=true; mode=3; assert(not s.target()); mode=1
cfg.interactionPrompts=false; assert(not s.target()); cfg.interactionPrompts=true
local e={actor=npc,type='voice',recordId='idle',infoId='x'}
assert(s.response(e,0)); assert(s.subtitle(1)=='Guard: Hello there'); assert(not s.subtitle(12))
assert(s.response(e,20)); active=true; assert(s.subtitle(32)); assert(not s.subtitle(41)); active=false
assert(not s.response({actor=npc,type='topic',recordId='idle',infoId='x'},0)); assert(not s.response({actor=npc,type='voice',recordId='idle',infoId='empty'},0)); assert(not s.response({actor=npc,type='voice',recordId='absent',infoId='x'},0))
npc.position=vec(0,2000,0); assert(not s.response(e,0)); npc.position=vec(0,100,0)
assert(s.response(e,0)); npc.invalid=true; assert(not s.subtitle(1)); npc.invalid=false
assert(s.response(e,0)); s.clear(); assert(not s.subtitle(1)); cfg.ambientSubtitles=false; assert(not s.response(e,0))
print('PASS: interaction target, range, occlusion, categories, key label, voice record lookup, subtitle expiry, audio extension, invalid actors and toggles (mock API)')
