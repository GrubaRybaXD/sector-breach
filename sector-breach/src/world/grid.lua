local Vec2 = require("src.math.vec2")
local Cellular = require("src.world.cellular")

local Grid = {}
Grid.__index = Grid

function Grid.new(cols, rows, tileSize, seed)
    local self = setmetatable({}, Grid)
    self.cols = cols
    self.rows = rows
    self.tileSize = tileSize
    self.version = 1
    self.tiles = Cellular.generate(cols, rows, seed)
    self.smokeClouds = {} -- { x, y, radius, ttl }
    return self
end

function Grid:regenerate(seed)
    self.tiles = Cellular.generate(self.cols, self.rows, seed)
    self.smokeClouds = {}
    self.version = self.version + 1
end

function Grid:addSmoke(wx, wy, radius, duration)
    table.insert(self.smokeClouds, {
        x = wx,
        y = wy,
        radius = radius or 72,
        ttl = duration or 6.0,
    })
    self.version = self.version + 1
end

function Grid:update(dt)
    if #self.smokeClouds == 0 then return end
    local nextSmoke = {}
    local changed = false
    for _, s in ipairs(self.smokeClouds) do
        s.ttl = s.ttl - dt
        if s.ttl > 0 then
            table.insert(nextSmoke, s)
        else
            changed = true
        end
    end
    self.smokeClouds = nextSmoke
    if changed then
        self.version = self.version + 1
    end
end

function Grid:isPointInSmoke(wx, wy)
    for _, s in ipairs(self.smokeClouds) do
        local dx = wx - s.x
        local dy = wy - s.y
        if (dx * dx + dy * dy) <= (s.radius * s.radius) then
            return true
        end
    end
    return false
end

function Grid:worldToTile(wx, wy)
    local tx = math.floor(wx / self.tileSize) + 1
    local ty = math.floor(wy / self.tileSize) + 1
    return tx, ty
end

function Grid:tileToWorldCenter(tx, ty)
    return Vec2.new((tx - 0.5) * self.tileSize, (ty - 0.5) * self.tileSize)
end

function Grid:inBounds(tx, ty)
    return tx >= 1 and tx <= self.cols and ty >= 1 and ty <= self.rows
end

function Grid:getTile(tx, ty)
    if not self:inBounds(tx, ty) then
        return 1
    end
    return self.tiles[ty][tx]
end

function Grid:isWalkable(tx, ty)
    local t = self:getTile(tx, ty)
    return t == 0 or t == 2
end

function Grid:blocksVision(tx, ty)
    local t = self:getTile(tx, ty)
    return t == 1 or t == 3
end

function Grid:getMoveCost(tx, ty)
    local t = self:getTile(tx, ty)
    if t == 0 then
        return 1.0
    elseif t == 2 then
        return 2.5
    end
    return math.huge
end

function Grid:toggleObstacleAtWorld(wx, wy)
    local tx, ty = self:worldToTile(wx, wy)
    if tx <= 1 or tx >= self.cols or ty <= 1 or ty >= self.rows then
        return false
    end
    local curr = self.tiles[ty][tx]
    if curr == 3 then
        self.tiles[ty][tx] = 0
    elseif curr == 0 or curr == 2 then
        self.tiles[ty][tx] = 3
    else
        return false
    end
    self.version = self.version + 1
    return true
end

function Grid:destroyObstacleAtWorld(wx, wy)
    local tx, ty = self:worldToTile(wx, wy)
    if self:inBounds(tx, ty) and self:getTile(tx, ty) == 3 then
        self.tiles[ty][tx] = 0
        self.version = self.version + 1
        return true
    end
    return false
end

function Grid:findRandomWalkableWorldPos()
    for _ = 1, 200 do
        local tx = math.random(2, self.cols - 1)
        local ty = math.random(2, self.rows - 1)
        if self:isWalkable(tx, ty) then
            return self:tileToWorldCenter(tx, ty)
        end
    end
    return self:tileToWorldCenter(2, 2)
end

function Grid:hasLineOfSight(p1, p2)
    local dist = p1:distTo(p2)
    local steps = math.max(1, math.ceil(dist / (self.tileSize * 0.35)))
    for i = 0, steps do
        local t = i / steps
        local x = p1.x + (p2.x - p1.x) * t
        local y = p1.y + (p2.y - p1.y) * t
        if self:isPointInSmoke(x, y) then
            return false, Vec2.new(x, y)
        end
        local tx, ty = self:worldToTile(x, y)
        if self:blocksVision(tx, ty) then
            return false, Vec2.new(x, y)
        end
    end
    return true, p2:clone()
end

function Grid:draw()
    for y = 1, self.rows do
        for x = 1, self.cols do
            local t = self.tiles[y][x]
            local px = (x - 1) * self.tileSize
            local py = (y - 1) * self.tileSize

            if t == 1 then
                love.graphics.setColor(0.14, 0.16, 0.21)
            elseif t == 2 then
                love.graphics.setColor(0.26, 0.22, 0.14)
            elseif t == 3 then
                love.graphics.setColor(0.45, 0.33, 0.18)
            else
                love.graphics.setColor(0.20, 0.23, 0.28)
            end
            love.graphics.rectangle("fill", px, py, self.tileSize - 1, self.tileSize - 1)
        end
    end

    for _, s in ipairs(self.smokeClouds) do
        love.graphics.setColor(0.75, 0.78, 0.82, 0.42)
        love.graphics.circle("fill", s.x, s.y, s.radius)
        love.graphics.setColor(0.9, 0.92, 0.95, 0.65)
        love.graphics.circle("line", s.x, s.y, s.radius)
    end
end

return Grid