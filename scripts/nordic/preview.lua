-- Stock OpenMW 0.51 has no Lua model-render widget. This provider returns only an image.
-- Future native provider can consume descriptor.modelPath without changing item selection.
local M={}
function M.descriptor(item)
    return {recordId=item.recordId,modelPath=item.modelPath,icon=item.icon}
end
function M.resolve(item)
    local d=M.descriptor(item)
    if type(d.icon)=='string' and d.icon~='' then return d.icon end
end
function M.adjust(zoom,delta) return math.max(.6,math.min(1.6,zoom+delta)) end
function M.size(available,zoom) return available*.60*M.adjust(zoom,0) end
return M
