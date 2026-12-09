local Vec2 = require("src.math.vec2")

local FlowField = {}
FlowField.__index = FlowField

function FlowField.new(cols, rows)
    return setmetatable({
        cols = cols,
        rows = rows,
        goalTile = nil,
        gridVersion = -1,
        integration = {},
        vectors = {},
    }, FlowField)
end

function FlowField:needsRebuild(grid, goalWorldPos)
    if not goalWorldPos or not self.goalTile then
        return true
    end
    if self.gridVersion ~= grid.version then
        return true
    end
    local gx, gy = grid:worldToTile(goalWorldPos.x, goalWorldPos.y)
    return gx ~= self.goalTile.x or gy ~= self.goalTile.y
end

function FlowField:compute(grid, goalWorldPos)
    local gx, gy = grid:worldToTile(goalWorldPos.x, goalWorldPos.y)
    if not grid:inBounds(gx, gy) then
        return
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

    if not grid:isWalkable(gx, gy) then
        return
    end

    self.goalTile = { x = gx, y = gy }
    self.gridVersion = grid.version
    self.integration = {}
    self.vectors = {}

    local inf = 1e9
    for y = 1, self.rows do
        self.integration[y] = {}
        self.vectors[y] = {}
        for x = 1, self.cols do
            self.integration[y][x] = inf
            self.vectors[y][x] = Vec2.new(0, 0)
        end
    end

    self.integration[gy][gx] = 0
    local queue = { { x = gx, y = gy } }
    local head = 1

    local dirs4 = {
        { 1, 0, 1.0 },
        { -1, 0, 1.0 },
        { 0, 1, 1.0 },
        { 0, -1, 1.0 },
    }

    while head <= #queue do
        local curr = queue[head]
        head = head + 1
        local baseCost = self.integration[curr.y][curr.x]

        for _, d in ipairs(dirs4) do
            local nx, ny = curr.x + d[1], curr.y + d[2]
            if grid:inBounds(nx, ny) and grid:isWalkable(nx, ny) then
                local stepCost = grid:getMoveCost(nx, ny) * d[3]
                local newCost = baseCost + stepCost
                if newCost < self.integration[ny][nx] then
                    self.integration[ny][nx] = newCost
                    table.insert(queue, { x = nx, y = ny })
                end
            end
        end
    end

    -- Kierunek spadku kosztu dla każdego kafelka
    local dirs8 = {
        { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
        { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 },
    }

    for y = 1, self.rows do
        for x = 1, self.cols do
            if grid:isWalkable(x, y) and not (x == gx and y == gy) then
                local bestCost = self.integration[y][x]
                local bestVec = Vec2.new(0, 0)

                for _, d in ipairs(dirs8) do
                    local nx, ny = x + d[1], y + d[2]
                    if grid:inBounds(nx, ny) and grid:isWalkable(nx, ny) then
                        local c = self.integration[ny][nx]
                        if c < bestCost then
                            bestCost = c
                            bestVec = Vec2.new(d[1], d[2]):normalized()
                        end
                    end
                end

                self.vectors[y][x] = bestVec
            end
        end
    end
end

function FlowField:getFlowAtWorld(grid, wx, wy)
    local tx, ty = grid:worldToTile(wx, wy)
    if not grid:inBounds(tx, ty) or not self.vectors[ty] or not self.vectors[ty][tx] then
        return Vec2.new(0, 0)
    end
    return self.vectors[ty][tx]:clone()
end

function FlowField:draw(grid)
    if not self.vectors or #self.vectors == 0 then
        return
    end
    love.graphics.setColor(0.35, 1.0, 0.65, 0.28)
    for y = 1, self.rows do
        for x = 1, self.cols do
            local v = self.vectors[y][x]
            if v and v:lenSq() > 0.01 then
                local c = grid:tileToWorldCenter(x, y)
                local tip = c:add(v:scale(grid.tileSize * 0.35))
                love.graphics.line(c.x, c.y, tip.x, tip.y)
            end
        end
    end
end

return FlowField