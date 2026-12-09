local Vec2 = require("src.math.vec2")

local Steering = {}

function Steering.seek(npc, targetPos, maxSpeed)
    local desired = targetPos:sub(npc.pos):normalized():scale(maxSpeed or npc.maxSpeed)
    return desired:sub(npc.vel):limit(npc.maxForce)
end

function Steering.arrive(npc, targetPos, slowRadius, maxSpeed)
    local toTarget = targetPos:sub(npc.pos)
    local dist = toTarget:len()
    if dist < 1e-4 then
        return npc.vel:scale(-1):limit(npc.maxForce)
    end
    local speed = maxSpeed or npc.maxSpeed
    if dist < slowRadius then
        speed = speed * (dist / slowRadius)
    end
    local desired = toTarget:normalized():scale(speed)
    return desired:sub(npc.vel):limit(npc.maxForce)
end

function Steering.flee(npc, threatPos, maxSpeed)
    local desired = npc.pos:sub(threatPos):normalized():scale(maxSpeed or npc.maxSpeed)
    return desired:sub(npc.vel):limit(npc.maxForce)
end

function Steering.wander(npc, dt)
    npc.wanderAngle = (npc.wanderAngle or 0) + (math.random() - 0.5) * 2.4 * dt
    local ahead = npc.pos:add(Vec2.fromAngle(npc.heading, 36))
    local offset = Vec2.fromAngle(npc.wanderAngle, 18)
    return Steering.seek(npc, ahead:add(offset), npc.maxSpeed * 0.55)
end

function Steering.separation(npc, neighbors, desiredSep)
    desiredSep = desiredSep or (npc.radius * 3.0)
    local sum = Vec2.new(0, 0)
    local count = 0

    for _, other in ipairs(neighbors) do
        if other ~= npc and other.alive then
            local d = npc.pos:distTo(other.pos)
            if d > 0 and d < desiredSep then
                local push = npc.pos:sub(other.pos):normalized():scale((desiredSep - d) / desiredSep)
                sum = sum:add(push)
                count = count + 1
            end
        end
    end

    if count > 0 then
        return sum:scale(1 / count):normalized():scale(npc.maxSpeed * 0.75):sub(npc.vel):limit(npc.maxForce * 1.1)
    end
    return Vec2.new(0, 0)
end

-- Lepsze omijanie przeszkód: sprawdza środek oraz dwa skośne wąsy z przodu
function Steering.obstacleAvoidance(npc, grid)
    local lookAhead = math.max(npc.radius * 2.6, grid.tileSize * 1.1)
    local probes = {
        npc.pos:add(Vec2.fromAngle(npc.heading, lookAhead)),
        npc.pos:add(Vec2.fromAngle(npc.heading - 0.55, lookAhead * 0.85)),
        npc.pos:add(Vec2.fromAngle(npc.heading + 0.55, lookAhead * 0.85)),
    }

    local avoidForce = Vec2.new(0, 0)
    local hits = 0

    for _, probe in ipairs(probes) do
        local tx, ty = grid:worldToTile(probe.x, probe.y)
        if not grid:isWalkable(tx, ty) then
            local center = grid:tileToWorldCenter(tx, ty)
            local push = npc.pos:sub(center):normalized()
            avoidForce = avoidForce:add(push)
            hits = hits + 1
        end
    end

    if hits > 0 then
        local desired = avoidForce:scale(1 / hits):normalized():scale(npc.maxSpeed)
        return desired:sub(npc.vel):limit(npc.maxForce * 1.8)
    end

    return Vec2.new(0, 0)
end

function Steering.followPath(npc, grid, path, arriveRadius)
    if not path or #path == 0 then
        return Vec2.new(0, 0)
    end

    local idx = npc.pathIndex or 1
    if idx > #path then
        idx = #path
    end

    local target = path[idx]
    if npc.pos:distTo(target) < (arriveRadius or 15) then
        if idx < #path then
            npc.pathIndex = idx + 1
            target = path[npc.pathIndex]
        else
            return Steering.arrive(npc, target, 24)
        end
    end

    local tx, ty = grid:worldToTile(npc.pos.x, npc.pos.y)
    local terrainCost = grid:getMoveCost(tx, ty)
    local speedMod = 1.0 / math.sqrt(math.max(1.0, terrainCost))
    return Steering.seek(npc, target, npc.maxSpeed * speedMod)
end

-- Kolizja koła NPC z prostokątnymi kafelkami nieprzechodnimi
function Steering.resolveWorldCollisions(npc, grid)
    local r = npc.radius
    local minTx, minTy = grid:worldToTile(npc.pos.x - r - grid.tileSize, npc.pos.y - r - grid.tileSize)
    local maxTx, maxTy = grid:worldToTile(npc.pos.x + r + grid.tileSize, npc.pos.y + r + grid.tileSize)

    for ty = minTy, maxTy do
        for tx = minTx, maxTx do
            if not grid:isWalkable(tx, ty) then
                local rx = (tx - 1) * grid.tileSize
                local ry = (ty - 1) * grid.tileSize
                local rw = grid.tileSize
                local rh = grid.tileSize

                local closestX = math.max(rx, math.min(npc.pos.x, rx + rw))
                local closestY = math.max(ry, math.min(npc.pos.y, ry + rh))

                local dx = npc.pos.x - closestX
                local dy = npc.pos.y - closestY
                local distSq = dx * dx + dy * dy

                if distSq < r * r then
                    local dist = math.sqrt(distSq)
                    local nx, ny, overlap
                    if dist > 1e-5 then
                        nx, ny = dx / dist, dy / dist
                        overlap = r - dist
                    else
                        -- Środek jednostki znalazł się wewnątrz kafelka: wypchnij w stronę środka kafelka
                        local cx, cy = rx + rw * 0.5, ry + rh * 0.5
                        local pushVec = Vec2.new(npc.pos.x - cx, npc.pos.y - cy):normalized()
                        if pushVec:lenSq() < 1e-5 then
                            pushVec = Vec2.new(0, -1)
                        end
                        nx, ny = pushVec.x, pushVec.y
                        overlap = r + grid.tileSize * 0.5
                    end

                    npc.pos.x = npc.pos.x + nx * overlap
                    npc.pos.y = npc.pos.y + ny * overlap

                    -- Usuń składową prędkości wbijającą w ścianę, zachowując ślizg wzdłuż niej
                    local vn = npc.vel.x * nx + npc.vel.y * ny
                    if vn < 0 then
                        npc.vel.x = npc.vel.x - vn * nx
                        npc.vel.y = npc.vel.y - vn * ny
                    end
                end
            end
        end
    end
end

function Steering.integrate(npc, force, grid, dt)
    local acc = force:limit(npc.maxForce * 2.0)
    npc.vel = npc.vel:add(acc:scale(dt)):limit(npc.maxSpeed)
    npc.vel = npc.vel:scale(math.max(0, 1 - 2.2 * dt))
    npc.pos = npc.pos:add(npc.vel:scale(dt))

    if grid then
        Steering.resolveWorldCollisions(npc, grid)
    end

    if npc.vel:lenSq() > 4.0 then
        npc.heading = npc.vel:angle()
    end
end

return Steering