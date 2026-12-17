-- Nordic Interface 0.9.0: OpenMW 0.51 / API 129.
local ui = require('openmw.ui')
local util = require('openmw.util')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local async = require('openmw.async')
local nav = require('scripts.nordic.navigation')
local cfg = require('scripts.nordic.config')
local nearby = require('openmw.nearby')
local preview = require('scripts.nordic.preview')
local L = core.l10n('NordicInterface','en')
local A = types.Actor
local v = util.vector2
local rgb = util.color.rgb
local white = rgb(.93,.93,.91)
local dim = rgb(.67,.67,.64)
local tex = {}
local interaction=require('scripts.nordic.interaction').new{cfg=cfg,types=types,core=core,camera=camera,nearby=nearby,player=self.object,v=v,L=L}
local interactionError, subtitleError
local lastPromptScan, prompt = -100,nil
local function clearInteraction()
    interaction.clear(); prompt=nil; lastPromptScan=-100
end
local hud, menu, menuOpen, enabled = nil,nil,false,true
local category, selected, rows = 1,1,{}
local lastTick, lastW, lastH = -1,0,0
local categories = {L('favorites'),L('all'),L('weapons'),L('clothing'),L('consumables'),L('books'),L('misc')}
category=2
local favorites, bypass, failed, dirty = {},false,false,true
local lastMenuTick=-100
local menuStart, previewKey, zoom, listFirst = 0,nil,1,1
local safeRefresh, useSelected, toggleFavorite, nativeMenu, openMagic, openAtlas
local function click(widget, fn)
    widget.events={mouseClick=async:callback(fn)}
    return widget
end
local locations, targets, smooth = {}, {}, {}
local journal, journalError
local magic, magicError
local atlas, atlasError
local requested, ownedHud, lastScan = false, false, -100
local pendingLayers = {}
local announced, lastError, retryAt = false, nil, 0
local markerError, hudError, menuError = nil,nil,nil
print('[NordicInterface 0.9.0] Player script loaded; API '..tostring(core.API_REVISION))
local function restoreNative()
    if ownedHud then I.UI.setHudVisibility(true); ownedHud=false end
end
local function replaceNative()
    if cfg.replaceNativeHud and not ownedHud and I.UI.isHudVisible() then
        I.UI.setHudVisibility(false); ownedHud=true
    end
end
local function texture(path)
    if not tex[path] then tex[path] = ui.texture{path=path} end
    return tex[path]
end
local function img(name,x,y,w,h,path,alpha,color)
    return {name=name,type=ui.TYPE.Image,props={position=v(x,y),size=v(w,h),resource=texture(path),alpha=alpha or 1,color=color or rgb(1,1,1)}}
end
local function rect(name,x,y,w,h,color,alpha)
    return img(name,x,y,w,h,'textures/nordic/white.png',alpha,color)
end
local function text(name,x,y,w,h,label,size,color,center,wrap)
    return {name=name,type=ui.TYPE.Text,props={position=v(x,y),size=v(w,h),autoSize=false,text=label,textSize=size,textColor=color or white,textShadow=true,textAlignH=center and ui.ALIGNMENT.Center or ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,multiline=wrap or false,wordWrap=wrap or false}}
end
local function clearHud() if hud then hud:destroy(); hud=nil end end
local function clearMenu() if menu then menu:destroy(); menu=nil end end
local function layout(layer,w,h,children)
    return {layer=layer,type=ui.TYPE.Widget,props={size=v(w,h)},content=ui.content(children)}
end
journal=require('scripts.nordic.journal').new{cfg=cfg,types=types,core=core,player=self.object,UI=I.UI,ui=ui,L=L,text=text,rect=rect,img=img,click=click,layout=layout,rgb=rgb,white=white,dim=dim,trackChanged=function() lastScan=-100 end}
atlas=require('scripts.nordic.atlas').new{cfg=cfg,player=self.object,UI=I.UI,ui=ui,L=L,text=text,rect=rect,img=img,click=click,layout=layout,rgb=rgb,white=white,dim=dim,locations=function() return locations end,trackChanged=function() lastScan=-100 end,journal=journal,types=types}
local function ratio(stat)
    local max=math.max(1,stat.base+(stat.modifier or 0))
    return math.max(0,math.min(1,stat.current/max))
end
local function scanTargets()
    local pos, cell = self.object.position, self.object.cell
    targets={}
    if not cell or not cell.isExterior then return end
    local space=cell.worldSpaceId or ''
    local active={}
    local quests=types.Player.quests(self.object)
    for _,q in ipairs(cfg.quests) do
        local quest=quests[q.id]
        if journal.isTracked(q.id) and quest and quest.started and not quest.finished and quest.stage>=q.minStage and quest.stage<=q.maxStage then
            for _,name in ipairs(q.cellNames) do active[name:lower()]=true end
        end
    end
    local nearest={}
    for _,loc in ipairs(locations) do
        if loc.space==space then
            local dx,dy=loc.x-pos.x,loc.y-pos.y
            local dist=math.sqrt(dx*dx+dy*dy)
            if dist>800 then
                local quest=active[loc.name:lower()] or active[loc.label:lower()]
                if quest or dist<=cfg.locationRange then
                    local prev=nearest[loc.name]
                    if not prev or dist<prev.dist then
                        nearest[loc.name]={x=loc.x,y=loc.y,name=loc.label,dist=dist,quest=quest}
                    end
                end
            end
        end
    end
    local sorted={}
    for _,m in pairs(nearest) do sorted[#sorted+1]=m end
    table.sort(sorted,function(a,b)
        if (not not a.quest) ~= (not not b.quest) then return not not a.quest end
        if a.dist==b.dist then return a.name<b.name end
        return a.dist<b.dist
    end)
    local wp=atlas.waypoint
    if wp and wp.space==space then
        local dx,dy=wp.x-pos.x,wp.y-pos.y
        if dx*dx+dy*dy>64 then targets[#targets+1]={x=wp.x,y=wp.y,name=wp.label,custom=true,dist=math.sqrt(dx*dx+dy*dy)} end
    end
    for i=1,math.min(#sorted,cfg.maxLocations) do targets[#targets+1]=sorted[i] end
end
local function drawHud(w,h,dt)
    local scale=math.min(w/1280,h/720)*cfg.scale
    local bw,bh=math.floor(256*scale),math.max(9,math.floor(18*scale))
    local c={}
    local stats=A.stats.dynamic
    local bars={{stats.magicka(self.object),'blue',.17},{stats.health(self.object),'red',.5},{stats.fatigue(self.object),'green',.83}}
    for i,b in ipairs(bars) do
        local x=math.floor(w*b[3]-bw/2); local y=h-math.floor(44*scale)
        smooth[i]=nav.smooth(smooth[i],ratio(b[1]),dt)
        local fill=math.floor((bw-34*scale)*smooth[i])
        c[#c+1]=img('barbg'..i,x,y,bw,bh,'textures/nordic/bar_bg.png')
        local innerX=x+17*scale
        if i==2 then innerX=innerX+((bw-34*scale)-fill)/2 elseif i==3 then innerX=innerX+(bw-34*scale)-fill end
        c[#c+1]=img('barfill'..i,innerX,y+4*scale,math.max(1,fill),math.max(1,bh-8*scale),'textures/nordic/'..b[2]..'.png',fill>0 and 1 or 0)
        c[#c+1]=img('barframe'..i,x,y,bw,bh,'textures/nordic/bar_frame.png')
    end
    local cw,ch=math.floor(356*scale),math.floor(30*scale)
    local cx,cy=math.floor((w-cw)/2),math.floor(22*scale)
    c[#c+1]=img('compass',cx,cy,cw,ch,'textures/nordic/compass.png')
    local yaw=cfg.yawSign*math.deg(camera.getYaw()+camera.getExtraYaw())+cfg.yawOffset
    local bearings={L('north'),L('northeast'),L('east'),L('southeast'),L('south'),L('southwest'),L('west'),L('northwest')}
    local function screenX(d) return cx+cw/2+d*(cw-62*scale)/150 end
    for i,label in ipairs(bearings) do
        local diff=nav.delta((i-1)*45,yaw)
        if math.abs(diff)<=75 then
            local xx=screenX(diff)
            c[#c+1]=text('direction'..i,xx-20*scale,cy,40*scale,ch,label,math.max(10,math.floor(14*scale)),white,true)
        end
    end
    local pos=self.object.position
    local closest, occupied
    occupied={}
    for i,m in ipairs(targets) do
        local dx,dy=m.x-pos.x,m.y-pos.y
        local diff=nav.delta(nav.bearing(dx,dy),yaw)
        if math.abs(diff)<=75 then
            local xx=screenX(diff)
            local blocked=false
            for _,x in ipairs(occupied) do if math.abs(x-xx)<17*scale then blocked=true end end
            if not blocked then
                occupied[#occupied+1]=xx
                local path=m.custom and 'waypoint.png' or (m.quest and 'quest.png' or 'location.png')
                c[#c+1]=img('marker'..i,xx-8*scale,cy-5*scale,16*scale,16*scale,'textures/nordic/'..path)
                if not closest or math.abs(diff)<closest.angle then closest={name=m.name,angle=math.abs(diff)} end
            end
        end
    end
    if closest and closest.angle<15 then
        c[#c+1]=text('locationLabel',w/2-160*scale,cy+ch+3*scale,320*scale,25*scale,closest.name,math.max(10,math.floor(15*scale)),white,true)
    end
    c[#c+1]=rect('centerMark',w/2-1,cy+3*scale,2,7*scale,white,.9)
    if cfg.replaceNativeHud and camera.getMode()==camera.MODE.FirstPerson then
        c[#c+1]=img('crosshair',w/2-7*scale,h/2-7*scale,14*scale,14*scale,'textures/nordic/crosshair.png',.8)
    end
    local now=core.getRealTime()
    -- A failed prompt/subtitle must not disable the working compass or bars.
    if now-lastPromptScan>=.08 then
        local ok,result=pcall(interaction.target)
        prompt=ok and result or nil; lastPromptScan=now
        if not ok and interactionError~=tostring(result) then interactionError=tostring(result); print('[NordicInterface 0.9.0] Interaction: '..interactionError) end
    end
    if prompt then
        local size=math.max(12,math.floor(17*scale))
        local width=w*.76
        local key=prompt.key~='' and ('['..prompt.key..']  ') or ''
        c[#c+1]=text('interactionAction',w/2-width/2,h/2+19*scale,width,26*scale,key..prompt.action..':',size,white,true)
        c[#c+1]=text('interactionName',w/2-width/2,h/2+46*scale,width,28*scale,prompt.name,size,white,true)
    end
    local ok,line=pcall(interaction.subtitle,now)
    if not ok then
        if subtitleError~=tostring(line) then subtitleError=tostring(line); print('[NordicInterface 0.9.0] Subtitle: '..subtitleError) end
        interaction.clear()
    elseif line then
        local size=math.max(12,math.floor(19*scale))
        c[#c+1]=text('ambientSubtitle',w*.10,h*.71,w*.80,h*.18,line,size,white,true,true)
    end
    local notice,body=journal.notice(now)
    if notice then
        c[#c+1]=text('questNotice',w*.12,h*.115,w*.76,42*scale,notice,math.max(13,math.floor(20*scale)),white,true,true)
        if body and body~='' then
            local fs=math.max(12,math.floor(16*scale))
            local chunks=require('scripts.nordic.journal').lines(body,math.max(15,math.floor(w*.65/(fs*.95))))
            local excerpt=chunks[1] or ''
            if #chunks>1 then excerpt=excerpt..'\n'..chunks[2]..(#chunks>2 and '…' or '') end
            c[#c+1]=text('questNoticeText',w*.15,h*.115+43*scale,w*.70,48*scale,excerpt,fs,white,true,true)
        end
    end
    local l=layout('NordicHUD',w,h,c)
    if hud then hud.layout=l; hud:update() else hud=ui.create(l) end
end
local function classOf(item)
    local t=item.type
    if t==types.Weapon then return 3 end
    if t==types.Clothing or t==types.Armor then return 4 end
    if t==types.Potion or t==types.Ingredient then return 5 end
    if t==types.Book then return 6 end
    return 7
end
local exchange=require('scripts.nordic.exchange').new{ui=ui,types=types,A=A,player=self.object,L=L,categories=categories,classOf=classOf,isFavorite=function(id) return favorites[id] end,text=text,rect=rect,img=img,click=click,layout=layout,rgb=rgb,white=white,dim=dim}
local function modelPath(rec)
    local ok,path=pcall(function() return rec.model end)
    return ok and path or nil
end
local function field(rec,key)
    local ok,value=pcall(function() return rec[key] end)
    if ok then return value end
end
local function readRows()
    local old=rows[selected] and rows[selected].id
    rows={}
    for _,obj in ipairs(A.inventory(self.object):getAll()) do
        local ok,rec=pcall(function() return obj.type.record(obj) end)
        if ok and rec and (category==2 or (category==1 and favorites[obj.recordId]) or classOf(obj)==category) then
            rows[#rows+1]={name=field(rec,'name') or obj.recordId,weight=field(rec,'weight') or 0,value=field(rec,'value') or 0,count=obj.count,icon=field(rec,'icon'),modelPath=modelPath(rec),id=obj.id,recordId=obj.recordId,object=obj,kind=classOf(obj),record=rec,equipped=(function() local success,value=pcall(A.hasEquipped,self.object,obj); return success and value end)()}
        end
    end
    table.sort(rows,function(a,b) if a.name==b.name then return tostring(a.id)<tostring(b.id) end return a.name<b.name end)
    selected=math.max(1,math.min(selected,#rows))
    if old then for i,r in ipairs(rows) do if r.id==old then selected=i; break end end end
end
local function detailRows(item)
    local rec=item.record
    local out={}
    local function put(label,value)
        if value~=nil then out[#out+1]={label=L(label),value=tostring(value)} end
    end
    local function range(prefix)
        local lo,hi=field(rec,prefix..'MinDamage'),field(rec,prefix..'MaxDamage')
        if type(lo)=='number' and type(hi)=='number' then return lo..'–'..hi end
    end
    put('armor',field(rec,'baseArmor'))
    put('chop',range('chop')); put('slash',range('slash')); put('thrust',range('thrust'))
    local hp=field(rec,'health')
    if type(hp)=='number' and hp>0 then
        local ok,data=pcall(function() return types.Item.itemData(item.object) end)
        local condition=ok and data and field(data,'condition') or nil
        if type(condition)=='number' then put('condition',math.floor(condition)..' / '..hp) end
    end
    local enchant=field(rec,'enchant')
    if type(enchant)=='string' and enchant~='' then put('enchantment',L('yes')) end
    return out
end
local function drawMenu(w,h,now)
    local s=math.min(w/1280,h/720); local fs=math.max(10,math.floor(18*s))
    local x1,x2=w*.19,w*.49
    local c={}; local function add(a) c[#c+1]=a end
    local function label(name,x,y,ww,hh,str,size,col,center,wrap)
        return text(name,x,y,math.max(1,ww),math.max(1,hh),str,size,col,center,wrap)
    end
    local function line(name,x,y,ww,alpha) add(rect(name,x,y,ww,math.max(1,s),white,alpha or .35)) end
    local function button(name,x,y,ww,hh,str,fn)
        add(click(label(name,x,y,ww,hh,str,math.max(9,fs-2),white,true),fn))
    end
    local fade=math.min(1,math.max(0,(now-menuStart)/.16))
    add(rect('shade',0,0,w,h,rgb(.025,.027,.028),.23))
    add(rect('side',0,0,x1,h,rgb(.13,.14,.14),.60))
    add(rect('listshade',x1,0,x2-x1,h,rgb(.025,.025,.025),.57))
    add(rect('line1',x1,8*s,1,h-16*s,white,.48)); add(rect('line2',x2,8*s,1,h-16*s,white,.38))
    add(label('title',22*s,18*s,x1-36*s,40*s,L('inventory'),fs+3,white))
    line('titleline',22*s,62*s,x1-44*s)
    if cfg.replaceMagic then button('magicbutton',18*s,72*s,x1-36*s,42*s,L('magicTitle'),openMagic) end
    if cfg.navigationAtlas then button('mapbutton',18*s,114*s,x1-36*s,38*s,L('mapTitle'),openAtlas) end
    for i,catLabel in ipairs(categories) do
        local y=h*.23+(i-1)*42*s
        if i==category then
            add(rect('catbg'..i,8*s,y,x1-16*s,39*s,white,.08))
            add(rect('catmark'..i,10*s,y+9*s,2*s,21*s,white,.85))
        end
        add(click(label('cat'..i,24*s,y,x1-28*s,38*s,catLabel,fs,i==category and white or dim),function() category=i; selected=1; listFirst=1; rows={}; dirty=true end))
    end
    local lineH=34*s; local top=76*s; local maxRows=math.max(1,math.floor((h-top-96*s)/lineH))
    listFirst=math.max(1,math.min(listFirst,math.max(1,#rows-maxRows+1)))
    if selected<listFirst then listFirst=selected elseif selected>=listFirst+maxRows then listFirst=selected-maxRows+1 end
    add(label('listtitle',x1+18*s,20*s,x2-x1-36*s,35*s,categories[category]..'  /  '..#rows,math.max(9,fs-2),dim))
    line('listline',x1+18*s,62*s,x2-x1-36*s)
    for i=listFirst,math.min(#rows,listFirst+maxRows-1) do
        local a=rows[i]; local y=top+(i-listFirst)*lineH
        if i==selected then
            add(rect('selbg'..i,x1+7*s,y,x2-x1-14*s,lineH,white,.10))
            add(label('cursor'..i,x1+8*s,y,16*s,lineH,'›',fs+2,white,true))
        end
        local str=(a.equipped and '◆ ' or '')..(favorites[a.recordId] and '★ ' or '')..a.name..(a.count>1 and (' ('..a.count..')') or '')
        add(click(label('item'..i,x1+27*s,y,x2-x1-39*s,lineH,str,fs,i==selected and white or dim),function() selected=i; dirty=true end))
    end
    if #rows==0 then add(label('empty',x1+20*s,top,x2-x1-40*s,40*s,L('empty'),fs,dim)) end
    if #rows>maxRows then
        local y=h-88*s
        button('prev',x1+10*s,y,(x2-x1)*.25,28*s,'‹',function() selected=math.max(1,selected-maxRows); dirty=true end)
        add(label('page',x1+(x2-x1)*.25,y,(x2-x1)*.5,28*s,selected..' / '..#rows,fs-2,dim,true))
        button('next',x2-(x2-x1)*.25-10*s,y,(x2-x1)*.25,28*s,'›',function() selected=math.min(#rows,selected+maxRows); dirty=true end)
    end
    local item=rows[selected]
    if item then
        if previewKey~=item.id then previewKey=item.id; zoom=1 end
        local cx=(x2+w)/2; local boxw=math.min(w-x2-44*s,540*s); local bx=cx-boxw/2
        local by=h*.54; local boxh=h-64*s-by
        local available=math.min(boxw*.79,by-94*s)
        local image=preview.resolve(item)
        if image and available>0 then
            local sz=preview.size(available,zoom)
            local ok,icon=pcall(img,'icon',cx-sz/2,by*.49-sz/2,sz,sz,image)
            if ok then add(icon) end
        end
        local zy=by-44*s
        button('zoomout',cx-112*s,zy,44*s,30*s,'−',function() zoom=preview.adjust(zoom,-.15); dirty=true end)
        button('zoomin',cx+68*s,zy,44*s,30*s,'+',function() zoom=preview.adjust(zoom,.15); dirty=true end)
        button('zoomreset',cx-68*s,zy,136*s,30*s,string.format('%s %d%%',L('preview'),math.floor(zoom*100+.5)),function() zoom=1; dirty=true end)
        add(rect('detailsbg',bx,by,boxw,boxh,rgb(.015,.016,.017),.68))
        add(img('detailsframe',bx,by,boxw,boxh,'textures/nordic/inventory_frame.png'))
        add(label('kind',bx+17*s,by+9*s,boxw-34*s,22*s,categories[item.kind],math.max(9,fs-3),dim))
        add(label('itemname',bx+17*s,by+30*s,boxw-34*s,44*s,item.name,fs+4,white,true,true))
        line('detaildivider',bx+18*s,by+77*s,boxw-36*s)
        local function metric(name,x,ww,key,val)
            add(label(name..'label',x,by+83*s,ww,22*s,L(key),math.max(9,fs-3),dim,true))
            add(label(name,x,by+105*s,ww,29*s,val,fs+5,white,true))
        end
        metric('weight',bx,boxw/3,'weight',string.format('%.2f',item.weight))
        metric('value',bx+boxw/3,boxw/3,'value',tostring(item.value))
        metric('count',bx+boxw*2/3,boxw/3,'count',tostring(item.count))
        local metrics=detailRows(item)
        local detailH=math.min(26*s,math.max(1,(boxh-150*s)/math.max(1,math.ceil(#metrics/2))))
        for i,m in ipairs(metrics) do
            local col=(i-1)%2; local yy=by+140*s+math.floor((i-1)/2)*detailH
            add(label('detail'..i,bx+16*s+col*(boxw/2-8*s),yy,boxw/2-20*s,detailH,m.label..'  '..m.value,math.max(9,fs-3),white))
        end
    end
    add(rect('bottom',0,h-55*s,w,55*s,rgb(.02,.02,.02),.74))
    line('bottomline',0,h-55*s,w,.5)
    button('use',6*s,h-50*s,w*.15,48*s,L('use'),function() useSelected() end)
    button('favorite',w*.15,h-50*s,w*.16,48*s,L('favorite'),function() toggleFavorite() end)
    button('native',w*.32,h-50*s,w*.25,48*s,L('native'),function() nativeMenu() end)
    local weight=A.getEncumbrance(self.object); local cap=A.getCapacity(self.object); local gold=A.inventory(self.object):countOf('gold_001')
    add(label('stats',w*.60,h-50*s,w*.39,48*s,string.format(L('weight')..' %.0f/%.0f     '..L('gold')..' %d',weight,cap,gold),math.max(9,fs-3),white,true))
    local l=layout('NordicBrowser',w,h,c)
    l.props.alpha=fade
    if menu then menu.layout=l; menu:update() else menu=ui.create(l) end
end
local function closeBrowser() menuOpen=false; previewKey=nil; zoom=1; clearMenu() end
openMagic=function()
    if not cfg.replaceMagic then return end
    local mode=I.UI.getMode()
    if mode~=nil and mode~='Interface' then return end
    atlas.close(); closeBrowser(); bypass=true; magic.request()
    I.UI.setMode('Interface',{windows={}})
end
openAtlas=function()
    if not cfg.navigationAtlas then return end
    local mode=I.UI.getMode(); if mode~=nil and mode~='Interface' then return end
    magic.close(); closeBrowser(); bypass=true; atlas.request()
end
local function nativeMagic()
    magic.close(); bypass=true; closeBrowser(); I.UI.setMode('Interface')
end
magic=require('scripts.nordic.magic').new{cfg=cfg,types=types,core=core,player=self.object,ui=ui,L=L,text=text,rect=rect,img=img,click=click,layout=layout,rgb=rgb,white=white,dim=dim,
    native=nativeMagic, inventory=function() magic.close(); bypass=false; dirty=true end,
    resume=function() magic.close(); I.UI.setMode() end}
local function initLayers()
    local now=core.getRealTime()
    local function ensure(base,name,interactive)
        local index=ui.layers.indexOf(name)
        if index then pendingLayers[name]=nil; return index end
        if ui.layers.indexOf(base) and (not pendingLayers[name] or now-pendingLayers[name]>=2) then
            ui.layers.insertAfter(base,name,{interactive=interactive})
            pendingLayers[name]=now
        end
        -- OpenMW queues layer creation. It is not visible until a later frame.
        return nil
    end
    local hi=ensure('HUD','NordicHUD',false)
    local mi=ensure('Windows','NordicBrowser',true)
    local ji=ensure('Windows','NordicJournal',true)
    local si=ensure('Windows','NordicMagic',true)
    local ai=ensure('Windows','NordicAtlas',true)
    return hi,mi,ji,si,ai
end
local function refresh(force)
    local hi,mi,ji,si,ai=initLayers()
    local now=core.getRealTime()
    if not hi or not mi then return end
    local size=ui.layers[hi].size
    local w,h=size.x,size.y
    if not announced then
        announced=true
        print('[NordicInterface 0.9.0] UI layers ready')
        ui.showMessage('Nordic Interface 0.9.0: loaded')
    end
    if w<1 or h<1 then return end
    if not requested then core.sendGlobalEvent('NordicRequestLocationsV2',self.object); requested=true end
    local mode=I.UI.getMode()
    local gameplay=mode==nil and not core.isWorldPaused()
    if gameplay then atlas.visit() end
    if mode~='Interface' then atlas.close() end
    if mode~='Interface' then
        if magic.open or magic.requested then magic.close() end
        if menuOpen then closeBrowser() end
        bypass=false
    elseif cfg.replaceInventory and not magic.requested and not atlas.active and not bypass and not failed and not menuOpen then
        -- Reuse the native paused inventory mode, without showing its normal windows.
        menuOpen=true; selected=1; listFirst=1; rows={}; dirty=true; menuStart=now
        I.UI.setMode('Interface',{windows={}})
    end
    if not gameplay or not enabled then clearInteraction() end
    if atlas.active and mode=='Interface' then
        restoreNative(); clearHud()
        if ai then
            local ok,err=pcall(atlas.update,w,h)
            if not ok then
                if atlasError~=tostring(err) then atlasError=tostring(err); print('[NordicInterface 0.9.0] Atlas: '..atlasError) end
                atlas.native(); ui.showMessage(L('mapError'))
            end
        end
    elseif magic.requested and mode=='Interface' then
        restoreNative(); clearHud()
        if si then
            local ok,err=pcall(magic.update,w,h,now)
            if not ok then
                if magicError~=tostring(err) then magicError=tostring(err); print('[NordicInterface 0.9.0] Magic: '..magicError) end
                nativeMagic(); ui.showMessage(L('magicError'))
            end
        end
    elseif menuOpen then
        restoreNative(); clearHud()
        if force or dirty or now-lastMenuTick>=.35 or (lastMenuTick<menuStart+.16 and now-lastMenuTick>=1/30) or w~=lastW or h~=lastH then
            local ok,err=pcall(function() readRows(); drawMenu(w,h,now) end)
            if not ok then
                if menuError~=tostring(err) then menuError=tostring(err); print('[NordicInterface 0.9.0] Inventory: '..menuError) end
                bypass=true; closeBrowser(); I.UI.setMode('Interface')
                ui.showMessage('Nordic Interface: inventory error; native menu restored')
            else dirty=false; lastMenuTick=now end
        end
    elseif enabled and gameplay and (ownedHud or I.UI.isHudVisible()) then
        if force or now-lastScan>=.65 then
            local ok,err=pcall(scanTargets)
            if not ok then
                targets={}
                if markerError~=tostring(err) then markerError=tostring(err); print('[NordicInterface 0.9.0] Marker scan: '..markerError) end
            end
            lastScan=now
        end
        if force or now-lastTick>=1/30 or w~=lastW or h~=lastH or not hud then
            local ok,err=pcall(drawHud,w,h,now-lastTick); lastTick=now
            if ok then replaceNative()
            else
                if hudError~=tostring(err) then hudError=tostring(err); print('[NordicInterface 0.9.0] HUD: '..hudError) end
                restoreNative(); clearHud(); clearInteraction(); enabled=false
                ui.showMessage('Nordic Interface: HUD error; native HUD restored')
            end
        end
    else restoreNative(); clearHud(); smooth={} end
    exchange.update(mode,w,h,now)
    if ji then
        local ok,err=pcall(function() journal.poll(now); journal.update(mode,w,h,now) end)
        if not ok then
            if journalError~=tostring(err) then journalError=tostring(err); print('[NordicInterface 0.9.0] Journal: '..journalError) end
            pcall(journal.fail)
        end
    end
    lastW,lastH=w,h
end
safeRefresh=function(force)
    local now=core.getRealTime()
    if not force and now<retryAt then return end
    local ok,err=pcall(refresh,force)
    if not ok then
        if lastError~=tostring(err) then lastError=tostring(err); print('[NordicInterface 0.9.0] Refresh: '..lastError) end
        retryAt=now+2
        bypass=true
        local wasOpen=menuOpen
        pcall(restoreNative); pcall(closeBrowser); pcall(clearHud); pcall(exchange.reset); pcall(journal.fail); local wasMagic=magic.requested; local wasAtlas=atlas.active; pcall(atlas.close); pcall(magic.close); clearInteraction()
        if wasOpen or wasMagic or wasAtlas then pcall(I.UI.setMode,'Interface') end
    else retryAt=0 end
end
nativeMenu=function()
    if menuOpen then
        bypass=true; closeBrowser(); I.UI.setMode('Interface')
    end
end
useSelected=function()
    if not menuOpen then return end
    local row=rows[selected]; if not row then return end
    -- Find the current reference again to avoid acting on a removed inventory stack.
    for _,obj in ipairs(A.inventory(self.object):getAll()) do
        if obj.id==row.id and obj.count>0 then
            if A.hasEquipped(self.object,obj) then
                self.object:sendEvent('Unequip',{item=obj})
            else
                core.sendGlobalEvent('UseItem',{actor=self.object,object=obj})
            end
            dirty=true; return
        end
    end
    dirty=true
end
toggleFavorite=function()
    local r=rows[selected]; if not menuOpen or not r then return end
    favorites[r.recordId]=not favorites[r.recordId] or nil; dirty=true
end
local function onKey(key)
    local k=key.code
    if key.withCtrl and k==input.KEY.N and I.UI.getMode()==nil then enabled=not enabled; safeRefresh(true); return end
    if cfg.navigationAtlas and key.withCtrl and input.KEY.K and k==input.KEY.K then
        if atlas.active=='atlas' then atlas.native() else openAtlas() end
        safeRefresh(true); return
    end
    if atlas.active then
        if key.withCtrl and k==input.KEY.B then atlas.close(); bypass=false; dirty=true; I.UI.setMode('Interface',{windows={}}); safeRefresh(true)
        elseif key.withCtrl and k==input.KEY.M then openMagic(); safeRefresh(true)
        elseif atlas.key(k,input.KEY) then safeRefresh(true) end
        return
    end
    if cfg.replaceMagic and key.withCtrl and k==input.KEY.M then
        if magic.requested then nativeMagic() else openMagic() end
        safeRefresh(true); return
    end
    if magic.requested then
        if key.withCtrl and k==input.KEY.B then magic.close(); bypass=false; dirty=true; safeRefresh(true)
        elseif magic.key(k,input.KEY) then safeRefresh(true) end
        return
    end
    if key.withCtrl and k==input.KEY.B then
        if exchange.toggle(I.UI.getMode()) then safeRefresh(true); return end
        if menuOpen then nativeMenu()
        elseif I.UI.getMode()=='Interface' then bypass=false; dirty=true; safeRefresh(true)
        elseif I.UI.getMode()==nil then I.UI.setMode('Interface') end
        return
    end
    if journal.key(k,input.KEY,key.withCtrl) then safeRefresh(true); return end
    if exchange.key(k,input.KEY) then safeRefresh(true); return end
    if not menuOpen or I.UI.getMode()~='Interface' then return end
    if k==input.KEY.LeftArrow then category=(category-2)%#categories+1; selected=1; listFirst=1; rows={}
    elseif k==input.KEY.RightArrow then category=category%#categories+1; selected=1; listFirst=1; rows={}
    elseif k==input.KEY.UpArrow then selected=math.max(1,selected-1)
    elseif k==input.KEY.DownArrow then selected=math.min(math.max(1,#rows),selected+1)
    elseif k==input.KEY.Enter then useSelected()
    elseif k==input.KEY.F then toggleFavorite()
    else return end
    dirty=true; safeRefresh(true)
end
return {engineHandlers={onFrame=function() safeRefresh(false) end,onKeyPress=onKey,
    onSave=function() return {favorites=favorites,trackedQuest=journal.tracked,magicFavorites=magic.favorites,atlas=atlas.save()} end,
    onLoad=function(data) atlas.reset(data and data.atlas); lastScan=-100; magic.reset(data and data.magicFavorites); journal.reset(data and data.trackedQuest); clearInteraction(); exchange.reset(); favorites=(data and data.favorites) or {}; dirty=true; enabled=true; failed=false; bypass=false; retryAt=0; announced=false end,
    onInactive=function() atlas.close(); magic.close(); journal.reset(journal.tracked); clearInteraction(); exchange.reset(); pcall(restoreNative); closeBrowser(); clearHud(); requested=false; locations={}; targets={}; smooth={} end,
    onQuestUpdate=function() lastScan=-100; journal.lastPoll=-100 end},
    eventHandlers={DialogueResponse=function(e)
        if not enabled or I.UI.getMode()~=nil or core.isWorldPaused() then return end
        local ok,err=pcall(interaction.response,e,core.getRealTime())
        if not ok and subtitleError~=tostring(err) then subtitleError=tostring(err); print('[NordicInterface 0.9.0] DialogueResponse: '..subtitleError) end
    end,UiModeChanged=function(data) exchange.modeChanged(data) end,NordicLocationsV2=function(data) locations=data; atlas.dirty=true; lastScan=-100 end}}
