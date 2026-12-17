-- Read-only index of named exterior cells, including installed plugins.
local world=require('openmw.world')
local index
local function build()
    local result={}
    for _,cell in ipairs(world.cells) do
        if cell.isExterior and cell.name and cell.name~='' then
            result[#result+1]={name=cell.name,label=cell.displayName~='' and cell.displayName or cell.name,
                space=cell.worldSpaceId or '',x=(cell.gridX+.5)*8192,y=(cell.gridY+.5)*8192}
        end
    end
    return result
end
local function request(player)
    if not index then index=build() end
    player:sendEvent('NordicLocationsV2',index)
end
return {eventHandlers={NordicRequestLocationsV2=request}}
