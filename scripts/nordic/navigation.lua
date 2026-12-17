-- Pure math; coordinates in Morrowind world units, north = +Y.
local M={}
function M.clamp(n,a,b) return math.max(a,math.min(b,n)) end
function M.delta(b,h) return (b-h+180)%360-180 end
function M.bearing(dx,dy)
    if dy==0 then return dx>=0 and 90 or 270 end
    local angle=math.deg(math.atan(dx/dy))
    if dy<0 then angle=angle+180 end
    return angle%360
end
function M.smooth(previous,target,dt)
    if previous==nil then return target end
    local value=target+(previous-target)*math.exp(-12*M.clamp(dt,0,.25))
    return math.abs(value-target)<.001 and target or value
end
return M
