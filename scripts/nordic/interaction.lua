-- OpenMW 0.51 player context. Presentation only; never activates or modifies objects.
local M = {}
local function length(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end
local function distance(a,b) return length(a-b) end
local function valid(obj) return obj and obj:isValid() and obj.enabled and obj.count>0 end
local function nameOf(obj)
    local r=obj.type.record(obj)
    return r and type(r.name)=='string' and r.name or nil
end
local function matches(t,obj) return t and t.objectIsInstance and t.objectIsInstance(obj) end
local function clean(s) return (s:gsub('[%c]+',' '):gsub('^%s+',''):gsub('%s+$','')) end
local function charCount(s) return #s-select(2,s:gsub('[\128-\191]','')) end
function M.new(d)
    local state={line=nil}
    local cfg,types=d.cfg,d.types
    function state.clear() state.line=nil end
    function state.target()
        if not cfg.interactionPrompts then return end
        local camera=d.camera
        local mode=camera.getMode()
        if mode~=camera.MODE.FirstPerson and mode~=camera.MODE.ThirdPerson then return end
        local origin=camera.getPosition()
        local head=camera.getTrackedPosition()
        local dir=camera.viewportToWorldVector(d.v(.5,.5))
        local magnitude=length(dir); if magnitude<.0001 then return end
        local range=cfg.activationRange
        if not range then
            local ok,value=pcall(d.core.getGMST,'iMaxActivateDist')
            range=ok and type(value)=='number' and value>0 and value or 192
        end
        local extra=distance(origin,head)
        local result=d.nearby.castRenderingRay(origin,origin+dir*((range+extra)/magnitude),{ignore=d.player})
        if not result.hit or not result.hitPos or distance(head,result.hitPos)>range then return end
        local obj=result.hitObject
        if not valid(obj) or obj==d.player or obj.parentContainer then return end
        local action
        if matches(types.NPC,obj) then
            action=types.Actor.isDead(obj) and 'searchObject' or 'talkObject'
        elseif matches(types.Actor,obj) then
            if not types.Actor.isDead(obj) then return end
            action='searchObject'
        elseif matches(types.Door,obj) or matches(types.Container,obj) then action='openObject'
        elseif matches(types.Item,obj) then action='takeObject'
        elseif matches(types.Activator,obj) then action='activateObject'
        else return end
        local name=nameOf(obj); if not name or name=='' then return end
        return {action=d.L(action),name=name,key=cfg.activationKeyLabel or d.L('activateKey')}
    end
    function state.response(e,now)
        if not cfg.ambientSubtitles or not e or e.type~='voice' then return false end
        local actor=e.actor
        if not valid(actor) or actor==d.player or not matches(types.Actor,actor) then return false end
        if distance(d.player.position,actor.position)>(cfg.subtitleRange or 1500) then return false end
        local records=d.core.dialogue.voice.records
        local record=records[e.recordId]; if not record then return false end
        for _,info in pairs(record.infos) do
            if info.id==e.infoId and type(info.text)=='string' then
                local line=clean(info.text); if line=='' then return false end
                local name=nameOf(actor); if name and name~='' then line=name..': '..line end
                local duration=math.max(2.5,math.min(12,charCount(line)/14+1))
                state.line={text=line,actor=actor,expires=now+duration,hardExpiry=now+math.max(duration,20)}
                return true
            end
        end
        return false
    end
    function state.subtitle(now)
        local line=state.line; if not line then return end
        if not valid(line.actor) or distance(d.player.position,line.actor.position)>(cfg.subtitleRange or 1500) or now>=line.hardExpiry then state.clear(); return end
        if now>=line.expires then
            local ok,active=pcall(function() return d.core.sound.isSayActive(line.actor) end)
            if not ok or not active then state.clear(); return end
        end
        return line.text
    end
    return state
end
return M
