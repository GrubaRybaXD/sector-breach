local Vec2 = require("src.math.vec2")
local Projectile = require("src.entities.projectile")

local Player = {}
Player.__index = Player

function Player.new(pos)
    return setmetatable({
        pos = pos:clone(),
        vel = Vec2.new(0, 0),
        heading = 0,
        radius = 12,
        speed = 175,
        hp = 100,
        maxHp = 100,
        shootCooldown = 0,
        smokeCharges = 3,
        medkits = 2,
    }, Player)
end

function Player:throwSmoke(grid, soundEvents)
    if self.smokeCharges <= 0 or self.hp <= 0 then return false end
    local mx, my = love.mouse.getPosition()
    local dist = math.min(240, self.pos:distTo(Vec2.new(mx, my)))
    local dir = Vec2.fromAngle(self.heading, 1)
    local target = self.pos:add(dir:scale(dist))
    grid:addSmoke(target.x, target.y, 74, 6.0)
    self.smokeCharges = self.smokeCharges - 1
    table.insert(soundEvents, { pos = target, radius = 210, kind = "smoke" })
    return true
end

function Player:useMedkit()
    if self.medkits <= 0 or self.hp <= 0 or self.hp >= self.maxHp then return false end
    self.hp = math.min(self.maxHp, self.hp + 40)
    self.medkits = self.medkits - 1
    return true
end

function Player:update(dt, grid, soundEvents, projectiles)
    if self.hp <= 0 then return end

    if self.shootCooldown > 0 then
        self.shootCooldown = math.max(0, self.shootCooldown - dt)
    end

    local move = Vec2.new(0, 0)
    if love.keyboard.isDown("w") then move.y = move.y - 1 end
    if love.keyboard.isDown("s") then move.y = move.y + 1 end
    if love.keyboard.isDown("a") then move.x = move.x - 1 end
    if love.keyboard.isDown("d") then move.x = move.x + 1 end

    local stealth = love.keyboard.isDown("lctrl") or love.keyboard.isDown("c")
    local sprint = love.keyboard.isDown("lshift") and not stealth

    local currentSpeed = self.speed
    if stealth then
        currentSpeed = self.speed * 0.55
    elseif sprint then
        currentSpeed = self.speed * 1.45
    end

    if move:lenSq() > 0 then
        move = move:normalized():scale(currentSpeed)
        local nextPos = self.pos:add(move:scale(dt))
        local tx, ty = grid:worldToTile(nextPos.x, nextPos.y)
        if grid:isWalkable(tx, ty) then
            self.pos = nextPos
            self.vel = move
        end

        if sprint and math.random() < 0.25 then
            table.insert(soundEvents, { pos = self.pos:clone(), radius = 150, kind = "step" })
        end
    else
        self.vel = Vec2.new(0, 0)
    end

    local mx, my = love.mouse.getPosition()
    self.heading = math.atan2(my - self.pos.y, mx - self.pos.x)

    if love.mouse.isDown(1) and self.shootCooldown <= 0 then
        self.shootCooldown = 0.22
        local aimDir = Vec2.fromAngle(self.heading, 1)
        local muzzle = self.pos:add(aimDir:scale(self.radius + 8))
        local spread = sprint and 0.14 or 0.04
        table.insert(projectiles, Projectile.new(muzzle, aimDir, 620, 25, "player", spread))
        table.insert(soundEvents, { pos = self.pos:clone(), radius = 340, kind = "gunshot" })
    end
end

function Player:draw()
    if self.hp <= 0 then return end

    love.graphics.setColor(0.25, 0.82, 0.95)
    love.graphics.circle("fill", self.pos.x, self.pos.y, self.radius)

    local tip = self.pos:add(Vec2.fromAngle(self.heading, self.radius + 10))
    love.graphics.setColor(0.95, 0.98, 1.0)
    love.graphics.setLineWidth(3)
    love.graphics.line(self.pos.x, self.pos.y, tip.x, tip.y)
    love.graphics.setLineWidth(1)

    local bw, bh = 28, 4
    local bx, by = self.pos.x - bw * 0.5, self.pos.y - self.radius - 12
    love.graphics.setColor(0.15, 0.15, 0.15, 0.85)
    love.graphics.rectangle("fill", bx, by, bw, bh)
    love.graphics.setColor(0.25, 0.9, 0.45)
    love.graphics.rectangle("fill", bx, by, bw * (self.hp / self.maxHp), bh)
end

return Player