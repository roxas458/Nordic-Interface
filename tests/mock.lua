-- Mocked API test: not an OpenMW runtime test.
local nav=require('scripts.nordic.navigation')
assert(nav.bearing(0,1)==0 and nav.bearing(1,0)==90 and nav.bearing(0,-1)==180 and nav.bearing(-1,0)==270)
assert(nav.delta(5,355)==10 and nav.delta(355,5)==-10)
assert(nav.smooth(nil,.4,.1)==.4 and nav.smooth(1,0,.1)>0 and nav.smooth(1,0,.1)<1)
local visible,mode,now=true,nil,100
local sent, windows, equipped=nil,nil,false
local player={position={x=0,y=0},cell={isExterior=true,worldSpaceId='mw'}}
local layers={{name='HUD',size={x=1280,y=720}},{name='Windows',size={x=1280,y=720}}}
function layers.indexOf(name) for i,l in ipairs(layers) do if l.name==name then return i end end end
local queued={}
function layers.insertAfter(after,name,opts) assert(not queued[name]); queued[name]=after end
local function flushLayers() for name,after in pairs(queued) do table.insert(layers,layers.indexOf(after)+1,{name=name,size={x=1280,y=720}}) end; queued={} end
local elements={}
local function verify(l)
    local names={}
    for _,w in ipairs(l.content or {}) do assert(not names[w.name]); names[w.name]=true; assert(w.props.size.x>=0 and w.props.size.y>=0) end
end
local ui={showMessage=function()end,TYPE={Image='Image',Text='Text',Widget='Widget'},ALIGNMENT={Center=1,Start=0},layers=layers,texture=function(x)return x end,content=function(x)return x end}
function ui.create(l) verify(l); local e={layout=l,update=function(self) verify(self.layout) end,destroy=function(self) self.layout=nil end}; elements[l.layer]=e; return e end
local stat={base=100,modifier=0,current=50}
local weapon={record=function() return {name='Test item',weight=2,value=15,chopMinDamage=1,chopMaxDamage=7,model='meshes/test.nif',icon='icons/test.dds',slashMinDamage=2,slashMaxDamage=8,thrustMinDamage=3,thrustMaxDamage=9,health=100,enchant='test'} end}
local obj={id='item1',recordId='test_item',count=1,type=weapon}
local inventory={getAll=function()return {obj}end,countOf=function()return 0 end}
function player:sendEvent(name,data) sent={name=name,data=data} end
local types={Item={itemData=function()return {condition=75}end},Weapon=weapon,Actor={hasEquipped=function()return equipped end,stats={dynamic={health=function()return stat end,magicka=function()return stat end,fatigue=function()return stat end}},inventory=function()return inventory end,getEncumbrance=function()return 0 end,getCapacity=function()return 100 end},Player={quests=function()return {a1_1_findspymaster={started=true,finished=false,stage=1}}end}}
types.Actor.objectIsInstance=function(o) return o==player or o.isActor end
types.Actor.getBarterGold=function(o) return o.gold end
local chestType={record=function() return {name='Chest'} end}
local chest={id='chest1',recordId='chest',type=chestType}
local merchant={id='npc1',recordId='merchant',type={record=function() return {name='Merchant'} end},isActor=true,gold=450}
local otherItem={id='item2',recordId='test_other',count=3,type={record=function()return {name='Other item',weight=1,value=8} end}}
local otherInv={getAll=function()return {otherItem}end}
types.Container={objectIsInstance=function(o)return o==chest end,inventory=function()return otherInv end}
local actorInv=types.Actor.inventory; types.Actor.inventory=function(o) if o==merchant then return otherInv else return actorInv(o) end end
local keys={J=9,N=1,B=2,LeftArrow=3,RightArrow=4,UpArrow=5,DownArrow=6,Enter=7,F=8}
local modules={async={callback=function(_,fn)return fn end},ui=ui,util={vector2=function(x,y)return{x=x,y=y}end,color={rgb=function(...)return {...}end}},self={object=player},types=types,interfaces={UI={getMode=function()return mode end,setMode=function(m,o)mode=m; windows=o and o.windows end,isHudVisible=function()return visible end,setHudVisibility=function(v)visible=v end}},camera={MODE={FirstPerson=1},getMode=function()return 1 end,getYaw=function()return 0 end,getExtraYaw=function()return 0 end},core={l10n=function()return function(k)return k end end,getRealTime=function()return now end,isWorldPaused=function()return false end,sendGlobalEvent=function(name,data) sent={name=name,data=data} end},input={KEY=keys}}
local questEntries={{id='start',questId='a1_1_findspymaster',text='Go to Balmora.',day=1}}
local questStates={a1_1_findspymaster={id='a1_1_findspymaster',started=true,finished=false,stage=1}}
types.Player.quests=function() return questStates end
types.Player.journal=function() return {journalTextEntries=questEntries} end
local journalRecords={a1_1_findspymaster={questName='Find the Spymaster'}}
modules.core.dialogue={journal={records=journalRecords}}
local mt={}; local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__mul=function(a,b)return vec(a.x*b,a.y*b,a.z*b)end
modules.nearby={castRenderingRay=function() return {hit=false} end}
modules.camera.getPosition=function() return vec(0,0,0) end
modules.camera.getTrackedPosition=modules.camera.getPosition
modules.camera.viewportToWorldVector=function() return vec(0,1,0) end
for k,v in pairs(modules) do package.preload['openmw.'..k]=function()return v end end
local mod=require('scripts.nordic.player'); local h=mod.engineHandlers
mod.eventHandlers.NordicLocationsV2({{name='Balmora',label='Balmora',space='mw',x=0,y=8192}})
h.onFrame(); assert(visible and not elements.NordicHUD and queued.NordicHUD and queued.NordicBrowser)
h.onFrame(); assert(visible and not elements.NordicHUD) -- no duplicate requests before engine flush
flushLayers(); h.onFrame(); assert(not visible); assert(elements.NordicHUD.layout)
local found=false; for _,w in ipairs(elements.NordicHUD.layout.content) do if w.name=='marker1' then found=true; assert(w.props.resource.path=='textures/nordic/quest.png') end end; assert(found)
now=101; mode='Journal'; h.onFrame(); assert(visible and not elements.NordicHUD.layout)
mode=nil; now=102; h.onFrame(); assert(not visible)
h.onKeyPress({code=keys.N,withCtrl=true}); assert(visible and not elements.NordicHUD.layout)
h.onKeyPress({code=keys.N,withCtrl=true}); assert(not visible)
h.onKeyPress({code=keys.B,withCtrl=true}); assert(mode=='Interface'); h.onFrame(); assert(visible and elements.NordicBrowser.layout and #windows==0)
local function widget(name) if not elements.NordicBrowser or not elements.NordicBrowser.layout then return end; for _,w in ipairs(elements.NordicBrowser.layout.content) do if w.name==name then return w end end end
assert(widget('item1').props.text:find('Test item'))
assert(widget('detail1').props.text:find('1–7'))
assert(widget('detail2').props.text:find('2–8'))
assert(widget('detail3').props.text:find('3–9'))
assert(widget('detail4').props.text:find('75 / 100'))
assert(widget('detail5').props.text:find('yes'))
assert(elements.NordicBrowser.layout.props.alpha==0)
now=now+.2; h.onFrame(); assert(elements.NordicBrowser.layout.props.alpha==1)
local originalSize=widget('icon').props.size.x
widget('zoomin').events.mouseClick(); h.onFrame(); assert(widget('icon').props.size.x>originalSize)
widget('zoomreset').events.mouseClick(); h.onFrame(); assert(widget('icon').props.size.x==originalSize)
widget('zoomout').events.mouseClick(); h.onFrame(); assert(widget('icon').props.size.x<originalSize)
local pv=require('scripts.nordic.preview'); assert(pv.adjust(1,10)==1.6 and pv.adjust(1,-10)==.6)
assert(pv.descriptor({recordId='test_item',modelPath='meshes/test.nif'}).modelPath=='meshes/test.nif')
for _,res in ipairs({{800,600},{1920,1080},{2560,1080},{3840,2160}}) do
    for _,l in ipairs(layers) do l.size={x=res[1],y=res[2]} end
    h.onFrame(); assert(elements.NordicBrowser.layout.props.size.x==res[1]); assert(widget('item1'))
    for _,w in ipairs(elements.NordicBrowser.layout.content) do
        local p=w.props; assert(p.position.x>=0 and p.position.y>=0,w.name)
        assert(p.position.x+p.size.x<=res[1]+1 and p.position.y+p.size.y<=res[2]+1,w.name)
    end
end

h.onKeyPress({code=keys.Enter}); assert(sent.name=='UseItem' and sent.data.object==obj)
equipped=true; widget('use').events.mouseClick(); assert(sent.name=='Unequip' and sent.data.item==obj)
h.onKeyPress({code=keys.F}); assert(h.onSave().favorites.test_item)
widget('cat1').events.mouseClick(); h.onFrame(); assert(widget('item1'))
h.onKeyPress({code=keys.F}); assert(not h.onSave().favorites.test_item and widget('empty'))
h.onLoad({favorites={test_item=true}}); h.onFrame(); assert(widget('item1'))
h.onKeyPress({code=keys.B,withCtrl=true}); assert(mode=='Interface' and windows==nil and not elements.NordicBrowser.layout)
h.onFrame(); assert(not elements.NordicBrowser.layout)
mode=nil; h.onFrame(); assert(not visible)
mode='Barter'; h.onFrame(); assert(visible and not elements.NordicBrowser.layout)
mod.eventHandlers.UiModeChanged({oldMode=nil,newMode='Barter',arg=merchant})
h.onKeyPress({code=keys.B,withCtrl=true}); assert(widget('exother').props.text:find('Merchant')); assert(widget('exitem1').props.text:find('Other item')); assert(widget('exgold').props.text:find('450')); assert(widget('exmetric2').props.text=='8'); assert(mode=='Barter')
widget('explayer').events.mouseClick(); h.onFrame(); assert(widget('exitem1').props.text:find('Test item'))
widget('excat3').events.mouseClick(); h.onFrame(); assert(widget('exitem1'))
widget('exnative').events.mouseClick(); h.onFrame(); assert(mode=='Barter' and not elements.NordicBrowser.layout)
mode='Container'; mod.eventHandlers.UiModeChanged({oldMode='Barter',newMode='Container',arg=chest}); h.onKeyPress({code=keys.B,withCtrl=true}); assert(widget('exother').props.text:find('Chest')); assert(widget('exitem1').props.text:find('Other item')); assert(widget('exmetric3').props.text=='3')
for _,res in ipairs({{800,600},{1920,1080},{2560,1080},{3840,2160}}) do
    for _,l in ipairs(layers) do l.size={x=res[1],y=res[2]} end
    h.onFrame(); assert(elements.NordicBrowser.layout.props.size.x==res[1]);
    for _,w in ipairs(elements.NordicBrowser.layout.content) do local p=w.props; assert(p.position.x>=0 and p.position.y>=0 and p.position.x+p.size.x<=res[1]+1 and p.position.y+p.size.y<=res[2]+1,w.name) end
end
mode=nil; mod.eventHandlers.UiModeChanged({oldMode='Container',newMode=nil}); h.onFrame(); assert(not elements.NordicBrowser.layout)
mode='Barter'; mod.eventHandlers.UiModeChanged({newMode='Barter'}); h.onKeyPress({code=keys.B,withCtrl=true}); assert(widget('exempty').props.text=='targetUnavailable'); assert(not widget('exitem1')); assert(widget('exgold').props.text:find('—'))
h.onInactive(); assert(visible)
print('PASS: exchange browser, merchant gold, container counts, categories, native return, missing target and resolution bounds (mock API)')
print('PASS: deferred layer initialization, navigation, HUD, inventory mode, item use/unequip dispatch, mouse clicks, favorites, save/load, native fallback (mock API)')

-- Integration test of actual HUD widgets and DialogueResponse handler.
local npcType={record=function()return {name='Test guard'}end,objectIsInstance=function(o)return o==merchant end}
merchant.type=npcType; merchant.position=vec(0,100,0); merchant.enabled=true; merchant.count=1; merchant.isValid=function()return true end
player.position=vec(0,0,0)
types.NPC=npcType; types.Actor.isDead=function()return false end
modules.nearby.castRenderingRay=function()return {hit=true,hitObject=merchant,hitPos=vec(0,100,0)}end
modules.core.getGMST=function()return 192 end
modules.core.dialogue.voice={records={idle={infos={{id='hello',text='Test greeting'}}}}}
modules.core.sound={isSayActive=function()return false end}
local function hudWidget(name)
    local e=elements.NordicHUD; if not e or not e.layout then return end
    for _,w in ipairs(e.layout.content) do if w.name==name then return w end end
end
mode=nil; now=now+1; h.onFrame()
assert(hudWidget('interactionAction').props.text:find('talkObject'))
assert(hudWidget('interactionName').props.text=='Test guard')
mod.eventHandlers.DialogueResponse({actor=merchant,type='voice',recordId='idle',infoId='hello'})
now=now+.1; h.onFrame(); assert(hudWidget('ambientSubtitle').props.text=='Test guard: Test greeting')
modules.nearby.castRenderingRay=function()return {hit=false}end
now=now+.2; h.onFrame(); assert(not hudWidget('interactionAction') and hudWidget('ambientSubtitle'))
mode='Dialogue'; now=now+.1; h.onFrame(); assert(not hudWidget('ambientSubtitle'))
mode=nil; now=now+.1; h.onFrame(); assert(not hudWidget('ambientSubtitle'))
modules.nearby.castRenderingRay=function()error('simulated ray failure')end
now=now+.2; h.onFrame(); assert(hudWidget('compass') and not hudWidget('interactionAction') and not visible)
print('PASS: prompt and subtitle HUD widgets, menu transitions, look-away and isolated ray failure (mock API)')

dofile('tests/test_interaction.lua')

-- Journal integration with the same player script, no actual game state changes.
local function jw(name)
    local e=elements.NordicJournal; if not e or not e.layout then return end
    for _,w in ipairs(e.layout.content) do if w.name==name then return w end end
end
mode=nil; now=now+1; h.onFrame()
assert(not hudWidget('questNotice'))
mode='Journal'; now=now+1; h.onFrame(); assert(jw('jname').props.text=='Find the Spymaster' and #windows==0)
assert(jw('jbody1').props.text=='Go to Balmora.')
assert(jw('jtrack').props.text=='journalUntrack')
jw('jtrack').events.mouseClick(); h.onFrame(); assert(h.onSave().trackedQuest==false)
jw('jtrack').events.mouseClick(); h.onFrame(); assert(h.onSave().trackedQuest=='a1_1_findspymaster')
for _,res in ipairs({{800,600},{1280,720},{1920,1080},{2560,1080},{3840,2160}}) do
    for _,l in ipairs(layers) do l.size={x=res[1],y=res[2]} end
    for t=1,3 do
        jw('jtab'..t).events.mouseClick(); h.onFrame(); assert(jw('jtab'..t))
        for _,w in ipairs(elements.NordicJournal.layout.content) do local p=w.props; assert(p.position.x>=0 and p.position.y>=0,w.name); assert(p.position.x+p.size.x<=res[1]+1 and p.position.y+p.size.y<=res[2]+1,w.name) end
    end
end
assert(jw('jsystemnative')); jw('jsystemnative').events.mouseClick(); assert(mode=='MainMenu' and not jw('jname')); h.onFrame()
mode='Journal'; now=now+1; h.onFrame(); jw('jtab1').events.mouseClick(); h.onFrame(); assert(jw('jname')); h.onKeyPress({code=keys.J,withCtrl=true}); assert(mode=='Journal' and windows==nil and not jw('jname')); h.onFrame(); assert(not jw('jname'))
mode=nil; now=now+1; h.onFrame();
questStates.a1_1_findspymaster.stage=2; questEntries[#questEntries+1]={id='next',questId='a1_1_findspymaster',text='Новая запись. '..string.rep('Длинный текст задания. ',100),day=2}; h.onQuestUpdate(); now=now+1; h.onFrame(); now=now+.1; h.onFrame(); assert(hudWidget('questNotice').props.text:find('questUpdated'))
mode='Journal'; now=now+1; h.onFrame(); assert(jw('jbody1').props.text:find('Новая запись')); assert(jw('jpage').props.text:match(' / [2-9]') or jw('jpage').props.text:match(' / %d%d')); jw('jpagenext').events.mouseClick(); h.onFrame(); assert(jw('jpage').props.text:find('2 /')); jw('jolder').events.mouseClick(); h.onFrame(); assert(jw('jbody1').props.text=='Go to Balmora.')
mode=nil; now=now+6; h.onFrame(); questStates.a1_1_findspymaster.finished=true; now=now+1; h.onFrame(); now=now+.1; h.onFrame(); assert(hudWidget('questNotice').props.text:find('questFinished')); assert(h.onSave().trackedQuest==false)
mode='Journal'; now=now+1; h.onFrame(); assert(jw('jempty')); jw('jfilter2').events.mouseClick(); h.onFrame(); assert(jw('jname') and not jw('jtrack'))
local saved=h.onSave(); h.onLoad(saved); mode=nil; now=now+1; h.onFrame(); assert(h.onSave().trackedQuest==false and not hudWidget('questNotice'))
local jl=require('scripts.nordic.journal'); local lines=jl.lines('Привет мир!\nДлинноеслово',5); for _,line in ipairs(lines) do assert(utf8.len(line) and utf8.len(line)<=5) end
print('PASS: journal native mode, filters, real mock text, UTF-8 pagination, tracking save/load, quest notifications, tabs, fallback and 5 resolutions (mock API)')

mode=nil; now=now+1; h.onFrame()
questStates.newquest={id='newquest',started=true,finished=false,stage=10}; journalRecords.newquest={questName='New quest'}; questEntries[#questEntries+1]={id='new',questId='newquest',text='New quest entry',day=3}; now=now+1; h.onFrame(); now=now+.1; h.onFrame(); assert(hudWidget('questNotice').props.text:find('questStarted')); assert(hudWidget('questNoticeText').props.text=='New quest entry')
mode='Journal'; now=now+1; h.onFrame(); assert(jw('jtrack').props.text:find('journalNoMarker')); jw('jtrack').events.mouseClick(); h.onFrame(); assert(h.onSave().trackedQuest=='newquest')
local readJournal=types.Player.journal; types.Player.journal=function() error('simulated journal read error') end; now=now+1; h.onFrame(); assert(mode=='Journal' and windows==nil and not jw('jname')); types.Player.journal=readJournal; mode=nil; now=now+1; h.onFrame(); assert(hudWidget('compass'))
print('PASS: new quest notification, text excerpt, unmapped tracking and journal error fallback (mock API)')

-- Magic integration: emulate indexed spell collection and native selection.
keys.M=10
local ST={Spell=0,Power=1,Ability=2,Disease=3}; local RG={Self=0,Touch=1,Target=2}
modules.core.magic={SPELL_TYPE=ST,RANGE=RG}
local function effect(school,name)
    return {effect={school=school,name=name,icon='icons/test.dds',hasMagnitude=true,hasDuration=true},magnitudeMin=2,magnitudeMax=5,duration=10,area=0,range=RG.Self}
end
local heal={id='heal',name='Healing',type=ST.Spell,cost=5,isAutocalc=false,alwaysSucceedFlag=true,effects={effect('restoration','Restore Health')}}
local multi={id='multi',name='Mixed magic',type=ST.Spell,cost=12,isAutocalc=true,effects={effect('destruction','Effect A'),effect('mysticism','Effect B'),effect('illusion','Effect C'),effect('restoration','Effect D'),effect('alteration','Effect E'),effect('conjuration','Effect F')}}
local power={id='power',name='Power',type=ST.Power,cost=0,effects={effect('restoration','Power effect')}}
local passive={id='ability',name='Ability',type=ST.Ability,cost=0,effects={effect('restoration','Ability effect')}}
local spells={heal,multi,power,passive}
setmetatable(spells,{__index=function(t,k) if k=='canUsePower' then return function()return false end end; for _,r in ipairs(t) do if r.id==k then return r end end end})
local selectedSpell=nil; local calls=0
types.Actor.spells=function()return spells end
types.Actor.getSelectedSpell=function()return selectedSpell end
types.Actor.setSelectedSpell=function(_,sp) selectedSpell=sp; calls=calls+1 end
local function mw(name)
    local e=elements.NordicMagic; if not e or not e.layout then return end
    for _,w in ipairs(e.layout.content) do if w.name==name then return w end end
end
local function press(name) mw(name).events.mouseClick(); now=now+.1; h.onFrame() end
mode=nil; now=now+1; h.onFrame(); h.onKeyPress({code=keys.M,withCtrl=true}); assert(mode=='Interface' and #windows==0 and mw('mtitle'))
assert(mw('mname').props.text=='Ability'); press('mselect'); assert(calls==0)
press('mcat8'); assert(mw('mrow1').props.text:find('Healing')); press('mselect'); assert(selectedSpell==heal and calls==1); assert(mw('mchance').props.text:find('100%%'))
press('mfav'); assert(h.onSave().magicFavorites.heal); press('mcat1'); assert(mw('mrow1').props.text:find('Healing') and not mw('mrow2'))
local saved=h.onSave(); h.onLoad(saved); mode=nil; h.onFrame(); h.onKeyPress({code=keys.M,withCtrl=true}); assert(h.onSave().magicFavorites.heal)
press('mcat5'); assert(mw('mname').props.text=='Mixed magic'); assert(mw('mcost').props.text:find('magicAuto')); assert(mw('mchance').props.text:find('magicNativeChance')); assert(mw('menext')); press('menext'); assert(not mw('meffect1'))
for _,i in ipairs({3,4,5,6,7}) do press('mcat'..i); assert(mw('mname').props.text=='Mixed magic') end; press('mcat9'); assert(mw('mkind').props.text=='magicCooldown'); press('mcat10'); assert(mw('mname').props.text=='Ability')
for _,res in ipairs({{800,600},{1280,720},{1920,1080},{2560,1080},{3840,2160}}) do
    for _,l in ipairs(layers) do l.size={x=res[1],y=res[2]} end
    h.onFrame(); assert(mw('mname'))
    for _,w in ipairs(elements.NordicMagic.layout.content) do local p=w.props; assert(p.position.x>=0 and p.position.y>=0 and p.position.x+p.size.x<=res[1]+1 and p.position.y+p.size.y<=res[2]+1,w.name) end
end
press('minventory'); assert(widget('magicbutton') and not mw('mtitle')); widget('magicbutton').events.mouseClick(); h.onFrame(); assert(mw('mtitle') and not widget('magicbutton'))
press('mnative'); assert(mode=='Interface' and windows==nil and not mw('mtitle')); h.onKeyPress({code=keys.M,withCtrl=true}); assert(mw('mtitle'))
local getSpells=types.Actor.spells; types.Actor.spells=function() error('simulated magic read error') end; now=now+1; h.onFrame(); assert(mode=='Interface' and windows==nil and not mw('mtitle')); types.Actor.spells=getSpells
mode=nil; now=now+1; h.onFrame(); assert(hudWidget('compass'))
print('PASS: spell list, all school filters, passive safety, native selection, favorites, save/load, effect paging, 5 resolutions, inventory switch and native fallback (mock API)')

-- Navigation atlas: native map stays on the engine path; no teleport or quest mutation.
keys.K=11
player.position={x=0,y=0}; player.cell={isExterior=true,worldSpaceId='mw'}
local localCells={{name='Seyda Neen',label='Seyda Neen',space='mw',x=4096,y=4096},{name='Balmora',label='Balmora',space='mw',x=0,y=8192},{name='Other',label='Other',space='mw',x=16000,y=16000},{name='Other world',label='Other world',space='other',x=0,y=0}}
mod.eventHandlers.NordicLocationsV2(localCells)
mode=nil; now=now+1; h.onFrame()
local function aw(name)
 local e=elements.NordicAtlas; if not e or not e.layout then return end
 for _,w in ipairs(e.layout.content) do if w.name==name then return w end end
end
local function ap(name) aw(name).events.mouseClick(); h.onFrame() end
h.onKeyPress({code=keys.K,withCtrl=true}); assert(mode=='Interface' and #windows==0 and aw('atitle') and not widget('item1'))
assert(aw('arow1').props.text:find('Seyda Neen') and not aw('arow2'))
ap('afilter'); assert(aw('arow1').props.text:find('Balmora') and aw('arow3') and not aw('arow4'))
ap('arow1'); ap('aset'); assert(h.onSave().atlas.waypoint.label=='Balmora'); assert(aw('acustom'))
ap('azplus'); ap('azminus'); ap('acenter'); h.onKeyPress({code=keys.RightArrow}); assert(aw('agridbg'))
for _,res in ipairs({{800,600},{1280,720},{1920,1080},{2560,1080},{3840,2160}}) do
 for _,l in ipairs(layers) do l.size={x=res[1],y=res[2]} end
 h.onFrame(); assert(aw('atitle'))
 for _,w in ipairs(elements.NordicAtlas.layout.content) do local p=w.props; assert(p.position.x>=0 and p.position.y>=0 and p.position.x+p.size.x<=res[1]+1 and p.position.y+p.size.y<=res[2]+1,w.name) end
end
ap('anative'); assert(mode=='Interface' and windows[1]=='Map' and not aw('atitle') and not widget('item1'))
h.onKeyPress({code=keys.K,withCtrl=true}); assert(aw('atitle')); ap('aclose'); assert(mode==nil and not aw('atitle'))
now=now+1; h.onFrame(); assert(hudWidget('marker1').props.resource.path=='textures/nordic/waypoint.png')
local save=h.onSave(); h.onLoad(save); mode=nil; now=now+1; h.onFrame(); assert(h.onSave().atlas.waypoint.label=='Balmora' and h.onSave().atlas.visited['mw:0:0'])
h.onKeyPress({code=keys.K,withCtrl=true}); ap('aclear'); assert(not h.onSave().atlas.waypoint)
ap('ahere'); assert(h.onSave().atlas.waypoint.x==0)
ap('aclose'); player.cell={isExterior=false,worldSpaceId='mw'}; h.onKeyPress({code=keys.K,withCtrl=true}); assert(aw('ainter')); ap('anative'); assert(windows[1]=='Map')
mode=nil; h.onFrame(); player.cell={isExterior=true,worldSpaceId='mw'}
h.onLoad({}); assert(not h.onSave().atlas.waypoint and next(h.onSave().atlas.visited)==nil)
print('PASS: atlas visited cells, all filter, waypoint compass and save/load, native map mode, zoom, panning, interiors and five resolutions (mock API)')
