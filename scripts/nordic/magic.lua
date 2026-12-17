-- Native spell records, no changes to spell casting or character stats.
local M={}
local schools={'alteration','conjuration','destruction','illusion','mysticism','restoration'}
function M.new(d)
    local m={open=false,requested=false,favorites={},category=2,index=1,first=1,effectFirst=1,rows={},dirty=true}
    local A=d.types.Actor
    local function clear()
        if m.element then m.element:destroy(); m.element=nil end
        m.open=false; m.requested=false; m.dirty=true
    end
    function m.reset(favorites) clear(); m.favorites=favorites or {}; m.category=2; m.index=1; m.first=1; m.effectFirst=1 end
    function m.close() clear() end
    function m.request() m.requested=true; m.dirty=true end
    local function category(i) return i==1 and 'magicFavorites' or i==2 and 'magicAll' or i==9 and 'magicPowers' or i==10 and 'magicPassive' or 'magic_'..schools[i-2] end
    local function read()
        local rows={}; local st=d.core.magic.SPELL_TYPE
        for _,sp in pairs(A.spells(d.player)) do
            local passive=sp.type~=st.Spell and sp.type~=st.Power
            local power=sp.type==st.Power
            local schoolSet={}
            for _,e in ipairs(sp.effects) do if e.effect.school then schoolSet[e.effect.school:lower()]=true end end
            local cat=m.category
            if cat==2 or (cat==1 and m.favorites[sp.id]) or (cat==9 and power) or (cat==10 and passive) or (cat>=3 and cat<=8 and not passive and not power and schoolSet[schools[cat-2]]) then
                rows[#rows+1]={id=sp.id,name=sp.name~='' and sp.name or sp.id,spell=sp,passive=passive,power=power}
            end
        end
        table.sort(rows,function(a,b) if a.name==b.name then return a.id<b.id end return a.name:lower()<b.name:lower() end)
        local old=m.rows[m.index]; m.rows=rows
        if old then for i,r in ipairs(rows) do if r.id==old.id then m.index=i; break end end end
        m.index=math.max(1,math.min(m.index,#rows))
    end
    local function pick(i) m.index=math.max(1,math.min(i,#m.rows)); m.effectFirst=1; m.dirty=true end
    local function cat(i) m.category=i; m.index=1; m.first=1; m.effectFirst=1; m.rows={}; m.dirty=true end
    local function favorite()
        local r=m.rows[m.index]; if not r then return end
        m.favorites[r.id]=not m.favorites[r.id] or nil; m.dirty=true
    end
    local function selectSpell()
        local r=m.rows[m.index]; if not r or r.passive then return end
        local ok,err=pcall(function()
            local spell=A.spells(d.player)[r.id]
            if not spell then return end
            A.setSelectedSpell(d.player,spell)
        end)
        if not ok then print('[NordicInterface 0.8.0] Spell selection: '..tostring(err)); d.ui.showMessage(d.L('magicError')) end
        m.dirty=true
    end
    local function draw(w,h)
        local s=math.min(w/1280,h/720); local fs=math.max(10,math.floor(18*s)); local a,b=w*.24,w*.54
        local c={}; local function add(x) c[#c+1]=x end
        local function txt(id,x,y,ww,hh,str,size,col,center,wrap) return d.text(id,x,y,ww,hh,str,size or fs,col or d.white,center,wrap) end
        local function button(id,x,y,ww,hh,str,fn,center,col) add(d.click(txt(id,x,y,ww,hh,str,fs,col,center),fn)) end
        local function rect(id,x,y,ww,hh,col,alpha) add(d.rect(id,x,y,ww,hh,col,alpha)) end
        local function rule(id,x,y,ww) rect(id,x,y,ww,math.max(1,s),d.white,.38) end
        rect('mshade',0,0,w,h,d.rgb(.025,.027,.028),.23)
        rect('mside',0,0,a,h,d.rgb(.13,.14,.14),.60)
        rect('mlistshade',a,0,b-a,h,d.rgb(.025,.025,.025),.57)
        rect('mline1',a,8*s,1,h-16*s,d.white,.48); rect('mline2',b,8*s,1,h-16*s,d.white,.38)
        add(txt('mtitle',20*s,15*s,a-40*s,45*s,d.L('magicTitle'),fs+5)); rule('mtitlerule',20*s,61*s,a-40*s)
        local catH=math.min(42*s,(h-140*s)/10)
        for i=1,10 do
            local y=82*s+(i-1)*catH
            if m.category==i then rect('mcatbg'..i,8*s,y,a-16*s,catH,d.white,.10) end
            if i>=3 and i<=8 then add(d.img('mschool'..i,14*s,y+6*s,27*s,27*s,'textures/nordic/magic_'..schools[i-2]..'.png')) end
            button('mcat'..i,48*s,y,a-54*s,catH,d.L(category(i)),function() cat(i) end,false,m.category==i and d.white or d.dim)
        end
        local active=A.getSelectedSpell(d.player); local activeId=active and active.id
        local top=76*s; local rowH=35*s; local max=math.max(1,math.floor((h-top-112*s)/rowH))
        m.first=math.max(1,math.min(m.first,math.max(1,#m.rows-max+1)))
        if m.index<m.first then m.first=m.index elseif m.index>=m.first+max then m.first=m.index-max+1 end
        add(txt('mlisttitle',a+15*s,15*s,b-a-30*s,45*s,d.L(category(m.category))..' / '..#m.rows,fs,d.dim)); rule('mlistrule',a+15*s,61*s,b-a-30*s)
        for i=m.first,math.min(#m.rows,m.first+max-1) do
            local r=m.rows[i]; local y=top+(i-m.first)*rowH
            if m.index==i then rect('msel'..i,a+6*s,y,b-a-12*s,rowH,d.white,.10) end
            local prefix=(activeId==r.id and '◆ ' or '◇ ')..(m.favorites[r.id] and '★ ' or '')
            button('mrow'..i,a+18*s,y,b-a-30*s,rowH,prefix..r.name,function() pick(i) end,false,m.index==i and d.white or d.dim)
        end
        if #m.rows==0 then add(txt('mempty',a+15*s,top,b-a-30*s,45*s,d.L('magicEmpty'),fs,d.dim,true,true)) end
        button('mup',a+10*s,h-93*s,(b-a)*.2,34*s,'‹',function() pick(m.index-max) end,true)
        button('mdown',b-(b-a)*.2-10*s,h-93*s,(b-a)*.2,34*s,'›',function() pick(m.index+max) end,true)
        add(txt('mcount',a+(b-a)*.23,h-93*s,(b-a)*.54,34*s,(#m.rows==0 and 0 or m.index)..' / '..#m.rows,fs,d.dim,true))
        local r=m.rows[m.index]; local x=b+20*s; local rw=w-x-20*s
        if r then
            local sp=r.spell; local first=sp.effects[1]; local school=first and first.effect.school
            local icon=first and first.effect.icon
            if icon and icon~='' then add(d.img('micon',x+rw/2-45*s,18*s,90*s,90*s,icon)) end
            local y=121*s; local hh=h-y-69*s
            rect('mdetailbg',x,y,rw,hh,d.rgb(.015,.016,.017),.68)
            add(d.img('mdetailframe',x,y,rw,hh,'textures/nordic/inventory_frame.png'))
            add(txt('mname',x+14*s,y+10*s,rw-28*s,50*s,r.name,fs+4,d.white,true,true)); rule('mdetailrule',x+18*s,y+65*s,rw-36*s)
            local cost=r.passive and '—' or r.power and '0' or sp.isAutocalc and d.L('magicAuto') or tostring(sp.cost)
            local chance=r.passive and '—' or (not r.power and sp.alwaysSucceedFlag and '100%') or d.L('magicNativeChance')
            add(txt('mcost',x+12*s,y+73*s,rw*.46,48*s,d.L('magicCost')..'  '..cost,fs,d.white,true,true))
            add(txt('mchance',x+rw*.49,y+73*s,rw*.49-8*s,48*s,d.L('magicChance')..'  '..chance,fs,d.white,true,true))
            local kind=r.passive and d.L('magicPassive') or r.power and d.L(A.spells(d.player):canUsePower(sp) and 'magicReady' or 'magicCooldown') or (school and d.L('magic_'..school:lower()) or d.L('magicAll'))
            add(txt('mkind',x+15*s,y+125*s,rw-30*s,30*s,kind,fs,d.dim,true,true)); rule('meffectrule',x+18*s,y+158*s,rw-36*s)
            local eh=66*s; local capacity=math.max(1,math.floor((hh-212*s)/eh)); local effects=sp.effects
            m.effectFirst=math.max(1,math.min(m.effectFirst,math.max(1,#effects-capacity+1)))
            for i=m.effectFirst,math.min(#effects,m.effectFirst+capacity-1) do
                local e=effects[i]; local ey=y+165*s+(i-m.effectFirst)*eh
                local parts={}; if e.effect.hasMagnitude then parts[#parts+1]=e.magnitudeMin==e.magnitudeMax and tostring(e.magnitudeMin) or tostring(e.magnitudeMin)..'–'..tostring(e.magnitudeMax) end
                if e.effect.hasDuration then parts[#parts+1]=tostring(e.duration)..' '..d.L('magicSeconds') end
                if e.area and e.area>0 then parts[#parts+1]=d.L('magicArea')..' '..e.area end
                local range=d.core.magic.RANGE; local key=e.range==range.Self and 'magicSelf' or e.range==range.Touch and 'magicTouch' or 'magicTarget'; if not r.passive then parts[#parts+1]=d.L(key) end
                local name=e.effect.name or e.id; if e.affectedSkill or e.affectedAttribute then name=name..' ('..(e.affectedSkill or e.affectedAttribute)..')' end
                add(txt('meffect'..i,x+18*s,ey,rw-36*s,29*s,name,fs,d.white,false,true))
                add(txt('mparams'..i,x+18*s,ey+29*s,rw-36*s,30*s,table.concat(parts,'  ·  '),math.max(9,fs-2),d.dim,false,true))
            end
            if #effects>capacity then
                button('meprev',x+10*s,y+hh-37*s,rw*.25,30*s,'‹',function() m.effectFirst=math.max(1,m.effectFirst-capacity); m.dirty=true end,true)
                button('menext',x+rw*.75-10*s,y+hh-37*s,rw*.25,30*s,'›',function() m.effectFirst=m.effectFirst+capacity; m.dirty=true end,true)
                add(txt('meindex',x+rw*.25,y+hh-37*s,rw*.5,30*s,m.effectFirst..' / '..#effects,fs,d.dim,true))
            end
        end
        local fy=h-54*s; rect('mfooter',0,fy,w,54*s,d.rgb(.02,.02,.02),.80); rule('mfootline',0,fy,w)
        button('mselect',0,fy,w*.17,54*s,d.L('magicSelect'),selectSpell,true,r and not r.passive and d.white or d.dim)
        button('mfav',w*.17,fy,w*.17,54*s,d.L('magicFavorite'),favorite,true)
        button('minventory',w*.34,fy,w*.19,54*s,d.L('magicInventory'),d.inventory,true)
        button('mnative',w*.53,fy,w*.23,54*s,d.L('magicNative'),d.native,true)
        button('mclose',w*.76,fy,w*.24,54*s,d.L('journalResume'),d.resume,true)
        local l=d.layout('NordicMagic',w,h,c)
        if m.element then m.element.layout=l; m.element:update() else m.element=d.ui.create(l) end
    end
    function m.update(w,h,now)
        if not m.requested then return end
        if not m.open or m.dirty or m.w~=w or m.h~=h or now-(m.last or -100)>.5 then
            read(); draw(w,h); m.open=true; m.dirty=false; m.w=w; m.h=h; m.last=now
        end
    end
    function m.key(k,keys)
        if not m.open then return false end
        if k==keys.LeftArrow then cat((m.category-2)%10+1)
        elseif k==keys.RightArrow then cat(m.category%10+1)
        elseif k==keys.UpArrow then pick(m.index-1)
        elseif k==keys.DownArrow then pick(m.index+1)
        elseif k==keys.Enter then selectSpell()
        elseif k==keys.F then favorite()
        else return false end
        return true
    end
    return m
end
return M
