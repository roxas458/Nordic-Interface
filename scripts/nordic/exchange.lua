-- Read-only exchange browser. Native windows stay alive; no inventory or gold mutation.
local M={}
function M.new(d)
    local e={mode=nil,target=nil,open=false,side=1,category=2,selected=1,first=1,rows={},dirty=true,last=-100}
    local function clear() if e.element then e.element:destroy(); e.element=nil end end
    function e.close() e.open=false; clear() end
    function e.reset() e.close(); e.mode=nil; e.target=nil; e.rows={} end
    local function relevant(mode) return mode=='Barter' or mode=='Container' end
    local function prop(o,k) local ok,value=pcall(function() return o[k] end); if ok then return value end end
    local function valid(t) return t and (prop(t,'type')~=nil) and (prop(t,'recordId')~=nil) end
    function e.modeChanged(data)
        local mode=data.newMode
        if not relevant(mode) then e.reset(); return end
        e.close(); e.mode=mode; e.target=nil; e.side=1; e.category=2; e.selected=1; e.first=1; e.rows={}; e.dirty=true
        local arg=data.arg
        if valid(arg) then e.target=arg
        elseif valid(prop(arg,'target')) then e.target=prop(arg,'target') end
        -- Do not infer the counterpart from crosshair, nearby actors, or previous transactions.
    end
    function e.toggle(mode)
        if not relevant(mode) then return false end
        if e.open then e.close(); return true end
        if e.mode~=mode then e.reset(); e.mode=mode end
        e.open=true; e.dirty=true; e.last=-100
        return true
    end
    local function inventory(o)
        if not o then return nil end
        if d.types.Container and d.types.Container.objectIsInstance(o) then return d.types.Container.inventory(o) end
        if o==d.player or d.A.objectIsInstance(o) then return d.A.inventory(o) end
    end
    local function targetName()
        local o=e.target
        if o then local ok,rec=pcall(function() return o.type.record(o) end); if ok and rec then return prop(rec,'name') or o.recordId end end
        return d.L(e.mode=='Barter' and 'merchant' or 'container')
    end
    local function read()
        local old=e.rows[e.selected] and e.rows[e.selected].id
        local o
        if e.side==1 then o=e.target else o=d.player end
        local inv=inventory(o); e.rows={}; e.available=inv~=nil
        if inv then
            for _,obj in ipairs(inv:getAll()) do
                local ok,rec=pcall(function() return obj.type.record(obj) end)
                local kind=d.classOf(obj)
                if ok and rec and obj.count>0 and (e.category==2 or kind==e.category or (e.category==1 and d.isFavorite(obj.recordId))) then
                    e.rows[#e.rows+1]={id=obj.id,name=prop(rec,'name') or obj.recordId,recordId=obj.recordId,count=obj.count,weight=prop(rec,'weight') or 0,value=prop(rec,'value') or 0,icon=prop(rec,'icon'),kind=kind}
                end
            end
        end
        table.sort(e.rows,function(a,b) if a.name==b.name then return tostring(a.id)<tostring(b.id) end return a.name<b.name end)
        e.selected=math.max(1,math.min(e.selected,#e.rows))
        if old then for i,r in ipairs(e.rows) do if r.id==old then e.selected=i; break end end end
    end
    local function change(side,category) e.side=side or e.side; e.category=category or e.category; e.selected=1; e.first=1; e.rows={}; e.dirty=true end
    function e.key(k,keys)
        if not e.open then return false end
        if k==keys.LeftArrow then change(nil,(e.category-2)%#d.categories+1)
        elseif k==keys.RightArrow then change(nil,e.category%#d.categories+1)
        elseif k==keys.UpArrow then e.selected=math.max(1,e.selected-1)
        elseif k==keys.DownArrow then e.selected=math.min(math.max(1,#e.rows),e.selected+1)
        else return false end
        e.dirty=true; return true
    end
    local function draw(w,h)
        local s=math.min(w/1280,h/720); local fs=math.max(9,math.floor(17*s)); local x1,x2=w*.23,w*.56
        local c={}; local function add(a) c[#c+1]=a end
        local function txt(n,x,y,ww,hh,str,center,bright,wrap) return d.text(n,x,y,ww,hh,str,fs,bright and d.white or d.dim,center,wrap) end
        local function button(n,x,y,ww,hh,str,fn,bright) add(d.click(txt(n,x,y,ww,hh,str,false,bright),fn)) end
        local function rect(n,x,y,ww,hh,col,alpha) add(d.rect(n,x,y,ww,hh,col,alpha)) end
        rect('exshade',0,0,w,h,d.rgb(.025,.027,.028),.84)
        rect('exside',0,0,x1,h,d.rgb(.13,.14,.14),.60)
        rect('exlist',x1,0,x2-x1,h,d.rgb(.015,.016,.017),.58)
        rect('exline1',x1,0,1,h,d.white,.45); rect('exline2',x2,0,1,h,d.white,.4)
        add(txt('extitle',18*s,10*s,x1-30*s,42*s,d.L(e.mode=='Barter' and 'barter' or 'container'),false,true))
        button('exother',18*s,58*s,x1-30*s,42*s,(e.side==1 and '› ' or '')..targetName(),function() change(1,2) end,e.side==1)
        button('explayer',18*s,102*s,x1-30*s,42*s,(e.side==2 and '› ' or '')..d.L('player'),function() change(2,2) end,e.side==2)
        for i,label in ipairs(d.categories) do
            button('excat'..i,24*s,156*s+(i-1)*39*s,x1-36*s,36*s,(i==e.category and '› ' or '')..label,function() change(nil,i) end,i==e.category)
        end
        add(txt('exlisttitle',x1+15*s,15*s,x2-x1-30*s,40*s,d.categories[e.category]..' / '..#e.rows,false,true))
        local top,lineH=65*s,35*s; local max=math.max(1,math.floor((h-top-105*s)/lineH))
        e.first=math.max(1,math.min(e.first,math.max(1,#e.rows-max+1)))
        if e.selected<e.first then e.first=e.selected elseif e.selected>=e.first+max then e.first=e.selected-max+1 end
        for i=e.first,math.min(#e.rows,e.first+max-1) do
            local r=e.rows[i]; local y=top+(i-e.first)*lineH
            if i==e.selected then rect('exsel'..i,x1+5*s,y,x2-x1-10*s,lineH,d.white,.12) end
            button('exitem'..i,x1+15*s,y,x2-x1-30*s,lineH,(i==e.selected and '› ' or '')..r.name..' ('..r.count..')',function() e.selected=i; e.dirty=true end,i==e.selected)
        end
        if #e.rows==0 then add(txt('exempty',x1+15*s,top,x2-x1-30*s,65*s,d.L(e.available and 'empty' or 'targetUnavailable'),false,true,true)) end
        if #e.rows>max then
            button('exprev',x1+15*s,h-95*s,50*s,30*s,'‹',function() e.selected=math.max(1,e.selected-max); e.dirty=true end,true)
            button('exnext',x2-65*s,h-95*s,50*s,30*s,'›',function() e.selected=math.min(#e.rows,e.selected+max); e.dirty=true end,true)
        end
        local r=e.rows[e.selected]; local cx=(x2+w)/2; local bw=w-x2-40*s; local bx=cx-bw/2; local by=h*.52
        if r then
            local sz=math.min(bw*.65,by*.65,200*s)
            if r.icon and r.icon~='' then local ok,icon=pcall(d.img,'exicon',cx-sz/2,by*.5-sz/2,sz,sz,r.icon); if ok then add(icon) end end
            local bh=155*s
            rect('exdetailbg',bx,by,bw,bh,d.rgb(.02,.02,.02),.7)
            add(d.img('exframe',bx,by,bw,bh,'textures/nordic/inventory_frame.png'))
            add(txt('exname',bx+10*s,by+10*s,bw-20*s,48*s,r.name,true,true,true))
            local labels={{'weight',string.format('%.2f',r.weight)},{'baseValue',tostring(r.value)},{'count',tostring(r.count)}}
            for i,a in ipairs(labels) do local x=bx+(i-1)*bw/3; add(txt('exmetriclabel'..i,x,by+66*s,bw/3,30*s,d.L(a[1]),true,false)); add(txt('exmetric'..i,x,by+99*s,bw/3,34*s,a[2],true,true)) end
        end
        local gold=d.A.inventory(d.player):countOf('gold_001'); local merchantGold=nil
        if e.mode=='Barter' and e.target then local ok,g=pcall(d.A.getBarterGold,e.target); if ok and type(g)=='number' then merchantGold=g end end
        local summary=d.L('gold')..' '..gold
        if e.mode=='Barter' then summary=summary..'  /  '..d.L('merchantGold')..' '..(merchantGold and tostring(merchantGold) or '—') end
        rect('exbottom',0,h-62*s,w,62*s,d.rgb(.02,.02,.02),.9)
        button('exnative',12*s,h-58*s,w*.38,54*s,d.L(e.mode=='Barter' and 'nativeTrade' or 'nativeTransfer'),e.close,true)
        add(txt('exgold',w*.42,h-58*s,w*.57,54*s,summary,true,true))
        local l=d.click(d.layout('NordicBrowser',w,h,c),function() end)
        if e.element then e.element.layout=l; e.element:update() else e.element=d.ui.create(l) end
    end
    function e.update(mode,w,h,now)
        if mode~=e.mode then e.reset(); return end
        if not e.open then return end
        if e.dirty or now-e.last>=.4 or w~=e.w or h~=e.h then
            local ok,err=pcall(function() read(); draw(w,h) end)
            if not ok then e.close(); print('[NordicInterface 0.5.0] Exchange: '..tostring(err)); d.ui.showMessage(d.L('exchangeError')); return end
            e.last=now; e.w=w; e.h=h; e.dirty=false
        end
    end
    return e
end
return M
