local Vec2 = require("src.math.vec2")

local TacticalAI = {}

local function isAdjacentToCoverOrWall(grid, tx, ty)
    local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    for _, d in ipairs(dirs) do
        local t = grid:getTile(tx + d[1], ty + d[2])
        if t == 1 or t == 3 then
            return true
        end
    end
    return false
end

-- Zwraca najlepszy punkt osłony w promieniu N kafelków od NPC względem gracza
function TacticalAI.findBestCover(grid, npcPos, playerPos, searchRadius)
    searchRadius = searchRadius or 5
    local ntx, nty = grid:worldToTile(npcPos.x, npcPos.y)
    local bestPos = nil
    local bestScore = -math.huge

    for dy = -searchRadius, searchRadius do
        for dx = -searchRadius, searchRadius do
            local tx, ty = ntx + dx, nty + dy
            if grid:inBounds(tx, ty) and grid:isWalkable(tx, ty) then
                if isAdjacentToCoverOrWall(grid, tx, ty) then
                    local cand = grid:tileToWorldCenter(tx, ty)
                    local losToPlayer = grid:hasLineOfSight(cand, playerPos)
                    local distFromNpc = npcPos:distTo(cand)
                    local distFromPlayer = cand:distTo(playerPos)

                    -- Dobra osłona: brak bezpośredniej linii strzału wprost na ciało, sensowny dystans, blisko NPC
                    local score = 0
                    if not losToPlayer then
                        score = score + 50
                    else
                        score = score - 15
                    end

                    if distFromPlayer > 110 and distFromPlayer < 340 then
                        score = score + 25
                    end

                    score = score - distFromNpc * 0.08

                    if score > bestScore then
                        bestScore = score
                        bestPos = cand
                    end
                end
            end
        end
    end

    return bestPos, bestScore
end

-- Wyznacza pozycję flankującą na boku gracza
function TacticalAI.computeFlankPosition(grid, playerPos, playerHeading, sideSign, flankDist)
    flankDist = flankDist or 150
    local perpAngle = playerHeading + (sideSign or 1) * (math.pi * 0.5)
    local raw = playerPos:add(Vec2.fromAngle(perpAngle, flankDist))
    local tx, ty = grid:worldToTile(raw.x, raw.y)

    if grid:inBounds(tx, ty) and grid:isWalkable(tx, ty) then
        return grid:tileToWorldCenter(tx, ty)
    end

    -- Awaryjnie szukaj w pobliżu punktu flanki
    for r = 1, 3 do
        for dy = -r, r do
            for dx = -r, r do
                if grid:inBounds(tx + dx, ty + dy) and grid:isWalkable(tx + dx, ty + dy) then
                    return grid:tileToWorldCenter(tx + dx, ty + dy)
                end
            end
        end
    end

    return playerPos:clone()
end

function TacticalAI.isCoverStillValid(grid, npcPos, playerPos)
    local tx, ty = grid:worldToTile(npcPos.x, npcPos.y)
    if not grid:inBounds(tx, ty) or not grid:isWalkable(tx, ty) then
        return false
    end
    if not isAdjacentToCoverOrWall(grid, tx, ty) then
        return false
    end
    return not grid:hasLineOfSight(npcPos, playerPos)
end

return TacticalAI