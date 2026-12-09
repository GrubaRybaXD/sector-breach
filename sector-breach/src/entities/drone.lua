local Vec2 = require("src.math.vec2")
local Steering = require("src.ai.steering")
local Projectile = require("src.entities.projectile")

local Drone = {}
Drone.__index = Drone

function Drone.new(pos)
    return setmetatable({
        pos = pos:clone(),
        vel = Vec2.new(0, 0),
        heading = math.random() * math.pi * 2,
        radius = 8,
        maxSpeed = 165,
        maxForce = 360,
        hp = 45,
        maxHp = 45,
        alive = true,
        detectRange = 230,
        fireCooldown = 0.6,
    }, Drone)
end

function Drone:update(dt, grid, flowField, player, allUnits, projectiles, soundEvents)
    if not self.alive then return end

    if self.fireCooldown > 0 then
        self.fireCooldown = math.max(0, self.fireCooldown - dt)
    end

    local flowDir = flowField:getFlowAtWorld(grid, self.pos.x, self.pos.y)
    local steer = Vec2.new(0, 0)

    if flowDir:lenSq() > 0.01 then
        local desired = flowDir:normalized():scale(self.maxSpeed)
        steer = steer:add(desired:sub(self.vel):limit(self.maxForce))
    else
        steer = steer:add(Steering.wander(self, dt))
    end

    steer = steer:add(Steering.separation(self, allUnits, self.radius * 3.4))
    steer = steer:add(Steering.obstacleAvoidance(self, grid))
    Steering.integrate(self, steer, grid, dt)

    -- Walka, gdy dron jest blisko i ma czystą linię strzału
    if player.hp > 0 and self.pos:distTo(player.pos) <= self.detectRange and grid:hasLineOfSight(self.pos, player.pos) then
        local toPlayer = player.pos:sub(self.pos)
        self.heading = toPlayer:angle()
        if self.fireCooldown <= 0 then
            self.fireCooldown = 0.95
            local dir = toPlayer:normalized()
            local muzzle = self.pos:add(dir:scale(self.radius + 6))
            table.insert(projectiles, Projectile.new(muzzle, dir, 460, 8, "enemy", 0.22))
            table.insert(soundEvents, { pos = self.pos:clone(), radius = 190, kind = "drone_shot" })
        end
    end
end

function Drone:draw()
    if not self.alive then return end

    love.graphics.setColor(0.95, 0.55, 0.20)
    love.graphics.circle("fill", self.pos.x, self.pos.y, self.radius)

    love.graphics.setColor(1, 0.95, 0.75)
    love.graphics.circle("line", self.pos.x, self.pos.y, self.radius + 2)

    local tip = self.pos:add(Vec2.fromAngle(self.heading, self.radius + 6))
    love.graphics.line(self.pos.x, self.pos.y, tip.x, tip.y)
end

return Drone