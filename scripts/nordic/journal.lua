-- Read-only quest browser for OpenMW 0.51. No quest state is modified.
local M={}
local function nonempty(x) return type(x)=='string' and x~='' end
local function read(types,core,player)
    local byId,ordered={},{}
    local quests=types.Player.quests(player)
    local function ensure(id)
        if byId[id] then return byId[id] end
        local q= id~='' and quests[id] or nil
        local rec=id~='' and core.dialogue.journal.records[id] or nil
        local r={id=id,name=rec and rec.questName or id,stage=q and q.stage or nil,
            finished=q and q.finished or false,started=q and q.started or false,entries={},last=0}
        byId[id]=r; ordered[#ordered+1]=r; return r
    end
    -- Player text includes substitutions, unlike the raw game record.
    local entries=types.Player.journal(player).journalTextEntries
    for i=1,#entries do
        local e=entries[i]; local id=e.questId or ''
        local r=ensure(id)
        r.entries[#r.entries+1]={id=e.id,text=e.text or '',day=e.day}
        r.last=i
    end
    -- Include quests started without a text entry; avoid undiscovered records.
    for id,q in pairs(quests) do
        if q.started or q.finished then ensure(q.id or id) end
    end
    table.sort(ordered,function(a,b)
        if a.last~=b.last then return a.last>b.last end
        return a.id<b.id
    end)
    return ordered,byId
end
M.read=read
-- UTF-8-safe line breaking, conservative width estimate for the default GUI font.
local function lines(str,limit)
    local result={}; local line,n='',0
    local function flush() result[#result+1]=line; line=''; n=0 end
    local function push(word)
        local chars={}
        for ch in word:gmatch('[%z\1-\127\194-\244][\128-\191]*') do chars[#chars+1]=ch end
        if n>0 and n+1+#chars>limit then flush() end
        if n>0 then line=line..' '; n=n+1 end
        for _,ch in ipairs(chars) do
            if n>=limit then flush() end
            line=line..ch; n=n+1
        end
    end
    for paragraph in (str:gsub('\r','')..'\n'):gmatch('(.-)\n') do
        for word in paragraph:gmatch('%S+') do push(word) end
        flush()
    end
    return result
end
M.lines=lines
function M.new(d)
    local j={rows={},byId={},list={},filter=1,tab=1,index=1,first=1,page=1,entry=1,dirty=true,open=false,bypass=false,tracked=nil,notices={},lastPoll=-100,lastDraw=-100}
    local snapshot=nil
    local function label(r) return r.id=='' and d.L('journalNotes') or (nonempty(r.name) and r.name or r.id) end
    local function clear() if j.element then j.element:destroy(); j.element=nil end; j.open=false end
    local function enqueue(kind,r,body)
        if not d.cfg.questNotifications then return end
        if #j.notices>=8 then table.remove(j.notices,1) end
        j.notices[#j.notices+1]={kind=kind,title=label(r),body=body or ''}
    end
    local function rebuild()
        local old=j.list[j.index] and j.list[j.index].id
        j.list={}
        for _,r in ipairs(j.rows) do
            if j.filter==3 or (j.filter==1 and r.id~='' and not r.finished) or (j.filter==2 and r.id~='' and r.finished) then j.list[#j.list+1]=r end
        end
        j.index=math.max(1,math.min(j.index,#j.list))
        if old then for i,r in ipairs(j.list) do if r.id==old then j.index=i; break end end end
    end
    function j.poll(now)
        if now-j.lastPoll<.5 then return end
        j.lastPoll=now
        local rows,byId=read(d.types,d.core,d.player)
        local nextSnapshot={}
        for _,r in ipairs(rows) do
            local last=r.entries[#r.entries]
            local s={finished=r.finished,stage=r.stage,count=#r.entries,last=last and last.id}
            nextSnapshot[r.id]=s
            local old=snapshot and snapshot[r.id]
            if snapshot and r.id~='' then
                if not old then enqueue(r.finished and 'questFinished' or 'questStarted',r,last and last.text)
                elseif r.finished and not old.finished then enqueue('questFinished',r,last and last.text)
                elseif not r.finished and (old.stage~=s.stage or old.count~=s.count or old.last~=s.last or old.finished) then enqueue('questUpdated',r,(old.count~=s.count or old.last~=s.last) and last and last.text or '') end
            end
        end
        snapshot=nextSnapshot; j.rows,j.byId=rows,byId
        if type(j.tracked)=='string' then local r=byId[j.tracked]; if r and r.finished then j.tracked=false; d.trackChanged() end end
        rebuild(); j.dirty=true
    end
    function j.notice(now)
        if not d.cfg.questNotifications then return nil end
        if j.current and now>=j.current.untilTime then j.current=nil end
        if not j.current and #j.notices>0 then
            j.current=table.remove(j.notices,1); j.current.untilTime=now+5
        end
        if j.current then return d.L(j.current.kind)..': '..j.current.title,j.current.body end
    end
    function j.isTracked(id)
        return j.tracked==id or (j.tracked==nil and d.cfg.quests[1] and d.cfg.quests[1].id==id)
    end
    function j.selectTracking()
        local r=j.list[j.index]; if not r or r.finished or r.id=='' then return end
        if j.isTracked(r.id) then j.tracked=false else j.tracked=r.id end
        j.dirty=true; d.trackChanged()
    end
    local function choose(i) j.index=math.max(1,math.min(i,#j.list)); j.entry=1; j.page=1; j.dirty=true end
    local function filter(i) j.filter=i; j.index=1; j.first=1; j.list={}; rebuild(); choose(1) end
    local function tab(i) j.tab=i; j.dirty=true end
    local function native() clear(); j.bypass=true; d.UI.setMode('Journal') end
    local function close() clear(); d.UI.setMode() end
    local function system() clear(); d.UI.setMode('MainMenu') end
    local function draw(w,h)
        local s=math.min(w/1280,h/720); local fs=math.max(10,math.floor(18*s))
        local x,y=w*.10,h*.15; local ww,hh=w*.80,h*.72; local split=x+ww*.36
        local c={}; local function add(a) c[#c+1]=a end
        local function txt(n,xx,yy,wi,he,t,size,bright,center,wrap)
            return d.text(n,xx,yy,math.max(1,wi),math.max(1,he),t,size or fs,bright and d.white or d.dim,center,wrap)
        end
        local function button(n,xx,yy,wi,he,t,fn,bright) add(d.click(txt(n,xx,yy,wi,he,t,fs,bright,true),fn)) end
        local function rect(n,xx,yy,wi,he,col,a) add(d.rect(n,xx,yy,wi,he,col,a)) end
        rect('jshade',0,0,w,h,d.rgb(.03,.03,.03),.25)
        rect('jtop',x,h*.065,ww,50*s,d.rgb(.04,.04,.04),.68)
        add(d.img('jtopframe',x,h*.065,ww,50*s,'textures/nordic/inventory_frame.png'))
        for i,key in ipairs({'journalQuests','journalStats','journalSystem'}) do
            button('jtab'..i,x+(i-1)*ww/3,h*.065,ww/3,50*s,d.L(key),function() tab(i) end,j.tab==i)
        end
        rect('jpanel',x,y,ww,hh,d.rgb(.025,.025,.025),.66)
        add(d.img('jframe',x,y,ww,hh,'textures/nordic/inventory_frame.png'))
        if j.tab==1 then
            rect('jsplit',split,y+8*s,1,hh-16*s,d.white,.5)
            local fw=(split-x-24*s)/3
            for i,key in ipairs({'journalActive','journalDone','journalAll'}) do
                button('jfilter'..i,x+12*s+(i-1)*fw,y+10*s,fw,42*s,d.L(key),function() filter(i) end,j.filter==i)
            end
            local top=y+61*s; local lineH=42*s
            local max=math.max(1,math.floor((hh-115*s)/lineH))
            j.first=math.max(1,math.min(j.first,math.max(1,#j.list-max+1)))
            if j.index<j.first then j.first=j.index elseif j.index>=j.first+max then j.first=j.index-max+1 end
            for i=j.first,math.min(#j.list,j.first+max-1) do
                local r=j.list[i]; local yy=top+(i-j.first)*lineH
                if j.index==i then rect('jselect'..i,x+9*s,yy,split-x-18*s,lineH,d.white,.10) end
                local prefix=j.isTracked(r.id) and '◆ ' or (r.finished and '✓ ' or '◇ ')
                add(d.click(txt('jitem'..i,x+20*s,yy,split-x-38*s,lineH,prefix..label(r),fs,j.index==i,false,true),function() choose(i) end))
            end
            if #j.list==0 then add(txt('jempty',x+15*s,top,split-x-30*s,50*s,d.L('journalEmpty'),fs,true,true,true)) end
            button('jprev',x+10*s,y+hh-45*s,70*s,35*s,'‹',function() choose(j.index-max) end,true)
            button('jnext',split-80*s,y+hh-45*s,70*s,35*s,'›',function() choose(j.index+max) end,true)
            add(txt('jposition',x+80*s,y+hh-45*s,split-x-160*s,35*s,#j.list==0 and '0 / 0' or j.index..' / '..#j.list,fs,false,true))
            local r=j.list[j.index]
            if r then
                local xx=split+25*s; local rw=x+ww-25*s-xx
                add(txt('jname',xx,y+12*s,rw,58*s,label(r),fs+3,true,true,true))
                rect('jrule',xx,y+72*s,rw,1,d.white,.45)
                local status=r.id=='' and d.L('journalNotes') or d.L(r.finished and 'journalDone' or 'journalActive')
                if r.stage~=nil then status=status..'  /  '..d.L('journalStage')..' '..r.stage end
                add(txt('jstatus',xx,y+77*s,rw,32*s,status,fs,false,true))
                local total=#r.entries; j.entry=math.max(1,math.min(j.entry,math.max(1,total)))
                local e=r.entries[total-j.entry+1]
                local content=e and e.text or d.L('journalNoEntry')
                local lineHeight=math.max(fs+7,25*s); local textH=hh-230*s
                local maxLines=math.max(1,math.floor(textH/lineHeight))
                local textLines=lines(content,math.max(12,math.floor(rw/(fs*.9))))
                local pages=math.max(1,math.ceil(#textLines/maxLines)); j.page=math.max(1,math.min(j.page,pages)); j.pages=pages
                for i=1,maxLines do
                    local line=textLines[(j.page-1)*maxLines+i]
                    if line then add(txt('jbody'..i,xx,y+116*s+(i-1)*lineHeight,rw,lineHeight,line,fs,true,false,false)) end
                end
                local yy=y+hh-109*s
                button('jolder',xx,yy,rw*.23,32*s,d.L('journalOlder'),function() j.entry=math.min(math.max(1,total),j.entry+1); j.page=1; j.dirty=true end,true)
                button('jnewer',xx+rw*.77,yy,rw*.23,32*s,d.L('journalNewer'),function() j.entry=math.max(1,j.entry-1); j.page=1; j.dirty=true end,true)
                add(txt('jentry',xx+rw*.24,yy,rw*.52,32*s,total==0 and '0 / 0' or (total-j.entry+1)..' / '..total,fs,false,true))
                yy=yy+33*s
                button('jpageprev',xx,yy,rw*.20,30*s,'‹',function() j.page=math.max(1,j.page-1); j.dirty=true end,true)
                button('jpagenext',xx+rw*.80,yy,rw*.20,30*s,'›',function() j.page=math.min(pages,j.page+1); j.dirty=true end,true)
                add(txt('jpage',xx+rw*.21,yy,rw*.58,30*s,d.L('journalPage')..' '..j.page..' / '..pages,fs,false,true))
                if not r.finished and r.id~='' then
                    local mapped=false; for _,q in ipairs(d.cfg.quests) do if q.id==r.id and r.stage and r.stage>=q.minStage and r.stage<=q.maxStage then mapped=true end end
                    local track=d.L(j.isTracked(r.id) and 'journalUntrack' or 'journalTrack')
                    if not mapped then track=track..'  ·  '..d.L('journalNoMarker') end
                    button('jtrack',xx,y+hh-42*s,rw,35*s,track,j.selectTracking,true)
                end
            end
        elseif j.tab==2 then
            local active,done,total=0,0,0
            for _,r in ipairs(j.rows) do if r.id~='' then if r.finished then done=done+1 else active=active+1 end end; total=total+#r.entries end
            local values={{'journalActive',active},{'journalDone',done},{'journalEntries',total}}
            local A=d.types.Actor
            for _,a in ipairs({{'journalHealth','health'},{'journalMagicka','magicka'},{'journalFatigue','fatigue'}}) do
                local stat=A.stats.dynamic[a[2]](d.player); values[#values+1]={a[1],string.format('%.0f / %.0f',stat.current,stat.base+(stat.modifier or 0))}
            end
            values[#values+1]={'gold',A.inventory(d.player):countOf('gold_001')}
            for i,a in ipairs(values) do
                local yy=y+30*s+(i-1)*58*s
                add(txt('jstatname'..i,x+ww*.10,yy,ww*.55,44*s,d.L(a[1]),fs,true))
                add(txt('jstatvalue'..i,x+ww*.67,yy,ww*.22,44*s,tostring(a[2]),fs+3,true,true))
                rect('jstatline'..i,x+ww*.10,yy+48*s,ww*.80,1,d.white,.25)
            end
        else
            add(txt('jsystemtitle',x+30*s,y+30*s,ww-60*s,55*s,d.L('journalSystem'),fs+5,true,true))
            button('jsystemnative',x+ww*.24,y+hh*.32,ww*.52,60*s,d.L('journalGameMenu'),system,true)
            button('jsystembook',x+ww*.24,y+hh*.50,ww*.52,60*s,d.L('journalNative'),native,true)
            button('jsystemresume',x+ww*.24,y+hh*.68,ww*.52,60*s,d.L('journalResume'),close,true)
        end
        local fy=h-52*s
        rect('jbottom',0,fy,w,52*s,d.rgb(.025,.025,.025),.78)
        rect('jbottomline',0,fy,w,1,d.white,.5)
        button('jnative',8*s,fy,w*.30,52*s,d.L('journalNative'),native,true)
        button('jclose',w*.70,fy,w*.29,52*s,d.L('journalResume'),close,true)
        local l=d.layout('NordicJournal',w,h,c)
        if j.element then j.element.layout=l; j.element:update() else j.element=d.ui.create(l) end
    end
    function j.update(mode,w,h,now)
        if mode~='Journal' then clear(); j.bypass=false; return end
        if j.bypass or not d.cfg.replaceJournal then return end
        if not j.open or j.dirty or j.w~=w or j.h~=h then
            draw(w,h); j.dirty=false; j.w,j.h=w,h
            if not j.open then j.open=true; d.UI.setMode('Journal',{windows={}}) end
        end
    end
    function j.key(k,keys,ctrl)
        if not j.open then return false end
        if ctrl and k==keys.J then native()
        elseif k==keys.UpArrow and j.tab==1 then choose(j.index-1)
        elseif k==keys.DownArrow and j.tab==1 then choose(j.index+1)
        elseif k==keys.LeftArrow then tab((j.tab-2)%3+1)
        elseif k==keys.RightArrow then tab(j.tab%3+1)
        elseif k==keys.Enter and j.tab==1 then j.selectTracking()
        else return false end
        return true
    end
    function j.fail()
        local wasOpen=j.open; clear(); j.bypass=true
        if wasOpen and d.UI.getMode()=='Journal' then d.UI.setMode('Journal') end
    end
    function j.reset(tracked)
        clear(); j.tracked=tracked; j.bypass=false; j.rows={}; j.byId={}; j.list={}; j.index=1; j.first=1; j.entry=1; j.page=1; j.tab=1; j.filter=1; j.notices={}; j.current=nil; j.lastPoll=-100; j.dirty=true; snapshot=nil
    end
    return j
end
return M
