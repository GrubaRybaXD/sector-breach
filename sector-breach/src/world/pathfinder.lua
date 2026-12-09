local Pathfinder = {}

local function heuristic(ax, ay, bx, by)
    return math.abs(ax - bx) + math.abs(ay - by)
end

local function key(x, y)
    return x .. ":" .. y
end

local function hasClearCorridor(grid, p1, p2)
    local dist = p1:distTo(p2)
    local steps = math.max(1, math.ceil(dist / (grid.tileSize * 0.3)))
    local perpX = -(p2.y - p1.y)
    local perpY = (p2.x - p1.x)
    local len = math.sqrt(perpX * perpX + perpY * perpY)
    if len > 1e-5 then
        perpX = perpX / len
        perpY = perpY / len
    end

    local offsets = { 0, -6, 6 }
    for i = 0, steps do
        local t = i / steps
        local bx = p1.x + (p2.x - p1.x) * t
        local by = p1.y + (p2.y - p1.y) * t
        for _, off in ipairs(offsets) do
            local tx, ty = grid:worldToTile(bx + perpX * off, by + perpY * off)
            if not grid:isWalkable(tx, ty) then
                return false
            end
        end
    end
    return true
end

function Pathfinder.findPath(grid, startWorld, goalWorld)
    local sx, sy = grid:worldToTile(startWorld.x, startWorld.y)
    local gx, gy = grid:worldToTile(goalWorld.x, goalWorld.y)

    if not grid:inBounds(sx, sy) or not grid:inBounds(gx, gy) then
        return nil
    end

    if not grid:isWalkable(gx, gy) then
        local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
        for _, d in ipairs(dirs) do
            if grid:isWalkable(gx + d[1], gy + d[2]) then
                gx, gy = gx + d[1], gy + d[2]
                break
            end
        end
    end

    if not grid:isWalkable(sx, sy) or not grid:isWalkable(gx, gy) then
        return nil
    end

    local open = { { x = sx, y = sy, g = 0, f = heuristic(sx, sy, gx, gy) } }
    local closed = {}
    local cameFrom = {}
    local gScore = { [key(sx, sy)] = 0 }

    local neighbors = {
        { 1, 0, 1.0 },
        { -1, 0, 1.0 },
        { 0, 1, 1.0 },
        { 0, -1, 1.0 },
        { 1, 1, 1.414 },
        { -1, 1, 1.414 },
        { 1, -1, 1.414 },
        { -1, -1, 1.414 },
    }

    while #open > 0 do
        table.sort(open, function(a, b) return a.f < b.f end)
        local current = table.remove(open, 1)
        local cKey = key(current.x, current.y)

        if current.x == gx and current.y == gy then
            local raw = {}
            local cx, cy = gx, gy
            while cx and cy do
                table.insert(raw, 1, grid:tileToWorldCenter(cx, cy))
                local prev = cameFrom[key(cx, cy)]
                if prev then
                    cx, cy = prev.x, prev.y
                else
                    cx, cy = nil, nil
                end
            end
            return Pathfinder.smoothPath(grid, raw)
        end

        closed[cKey] = true

        for _, n in ipairs(neighbors) do
            local nx, ny = current.x + n[1], current.y + n[2]
            local nKey = key(nx, ny)
            if grid:inBounds(nx, ny) and grid:isWalkable(nx, ny) and not closed[nKey] then
                local cornerOk = true
                if n[1] ~= 0 and n[2] ~= 0 then
                    if not grid:isWalkable(current.x + n[1], current.y) or not grid:isWalkable(current.x, current.y + n[2]) then
                        cornerOk = false
                    end
                end

                if cornerOk then
                    local cost = grid:getMoveCost(nx, ny) * n[3]
                    local tentativeG = (gScore[cKey] or math.huge) + cost
                    if tentativeG < (gScore[nKey] or math.huge) then
                        cameFrom[nKey] = { x = current.x, y = current.y }
                        gScore[nKey] = tentativeG
                        table.insert(open, {
                            x = nx,
                            y = ny,
                            g = tentativeG,
                            f = tentativeG + heuristic(nx, ny, gx, gy),
                        })
                    end
                end
            end
        end
    end

    return nil
end

function Pathfinder.smoothPath(grid, points)
    if not points or #points <= 2 then
        return points
    end
    local smoothed = { points[1] }
    local anchorIdx = 1

    while anchorIdx < #points do
        local farthest = anchorIdx + 1
        for i = #points, anchorIdx + 1, -1 do
            if hasClearCorridor(grid, points[anchorIdx], points[i]) then
                farthest = i
                break
            end
        end
        table.insert(smoothed, points[farthest])
        anchorIdx = farthest
    end

    return smoothed
end

return Pathfinder