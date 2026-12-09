local Vec2 = require("src.math.vec2")

local Perception = {}

local function normalizeAngle(a)
    while a > math.pi do a = a - math.pi * 2 end
    while a < -math.pi do a = a + math.pi * 2 end
    return a
end

function Perception.canSee(npc, grid, targetPos)
    local dist = npc.pos:distTo(targetPos)
    if dist > npc.viewRange then
        return false
    end

    local toTarget = targetPos:sub(npc.pos)
    local angleToTarget = toTarget:angle()
    local diff = math.abs(normalizeAngle(angleToTarget - npc.heading))

    if diff > (npc.fov * 0.5) then
        return false
    end

    return grid:hasLineOfSight(npc.pos, targetPos)
end

function Perception.canHear(npc, soundPos, soundRadius)
    local dist = npc.pos:distTo(soundPos)
    return dist <= soundRadius
end

function Perception.evaluate(npc, grid, player, soundEvents)
    local seesPlayer = Perception.canSee(npc, grid, player.pos)
    local heardPos = nil

    if soundEvents then
        for _, ev in ipairs(soundEvents) do
            if Perception.canHear(npc, ev.pos, ev.radius) then
                if not heardPos or npc.pos:distTo(ev.pos) < npc.pos:distTo(heardPos) then
                    heardPos = ev.pos:clone()
                end
            end
        end
    end

    return {
        seesPlayer = seesPlayer,
        playerPos = seesPlayer and player.pos:clone() or nil,
        heardPos = heardPos,
    }
end

return Perception