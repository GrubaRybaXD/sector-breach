local Vec2 = require("src.math.vec2")
local Perception = require("src.ai.perception")
local Memory = require("src.ai.memory")
local FSM = require("src.ai.fsm")
local Steering = require("src.ai.steering")
local TacticalAI = require("src.ai.tactical_ai")
local Pathfinder = require("src.world.pathfinder")
local Projectile = require("src.entities.projectile")

local Enemy = {}
Enemy.__index = Enemy

function Enemy.new(pos, grid, patrolTarget)
    return setmetatable({
        pos = pos:clone(),
        vel = Vec2.new(0, 0),
        heading = math.random() * math.pi * 2,
        radius = 11,
        maxSpeed = 135,
        maxForce = 320,
        hp = 100,
        maxHp = 100,
        alive = true,

        viewRange = 260,
        fov = math.rad(105),

        fireCooldown = 0.4,
        aimTime = 0,

        state = "patrol",
        role = "vanguard",
        squad = nil,
        tacticalGoal = nil,

        patrolTarget = patrolTarget or grid:findRandomWalkableWorldPos(),
        currentGoal = nil,
        path = nil,
        pathIndex = 1,
        lastGridVersion = -1,
        aiTimer = math.random() * 0.1,

        memory = Memory.new(),
        lastPerception = { seesPlayer = false },
    }, Enemy)
end

function Enemy:setDestination(grid, goalPos)
    if not goalPos then
        return
    end
    local movedEnough = (not self.currentGoal) or (self.currentGoal:distTo(goalPos) > 28)
    local mapChanged = (self.lastGridVersion ~= grid.version)

    if movedEnough or mapChanged or not self.path then
        self.currentGoal = goalPos:clone()
        self.path = Pathfinder.findPath(grid, self.pos, goalPos)
        self.pathIndex = 1
        self.lastGridVersion = grid.version
    end
end

function Enemy:updateCombat(dt, grid, player, projectiles, soundEvents)
    if self.fireCooldown > 0 then
        self.fireCooldown = math.max(0, self.fireCooldown - dt)
    end

    local canShoot = self.lastPerception.seesPlayer
        and player.hp > 0
        and (self.state == "combat" or self.state == "flank")
        and self.pos:distTo(player.pos) <= self.viewRange * 0.95
        and grid:hasLineOfSight(self.pos, player.pos)

    if not canShoot then
        self.aimTime = 0
        return
    end

    local toPlayer = player.pos:sub(self.pos)
    self.heading = toPlayer:angle()
    self.aimTime = self.aimTime + dt

    if self.aimTime >= 0.35 and self.fireCooldown <= 0 then
        self.fireCooldown = 0.85
        self.aimTime = 0.15

        local aimDir = toPlayer:normalized()
        local muzzle = self.pos:add(aimDir:scale(self.radius + 8))
        local movePenalty = (self.vel:len() > 25) and 0.24 or 0.13
        table.insert(projectiles, Projectile.new(muzzle, aimDir, 430, 12, "enemy", movePenalty))
        table.insert(soundEvents, { pos = self.pos:clone(), radius = 260, kind = "enemy_shot" })
    end
end

function Enemy:updateAI(dt, grid, player, soundEvents)
    if not self.alive then return end

    local perc = Perception.evaluate(self, grid, player, soundEvents)
    self.lastPerception = perc
    self.memory:update(dt, perc)
    FSM.updateState(self, perc, self.memory)

    if self.state == "combat" then
        if perc.seesPlayer then
            local dist = self.pos:distTo(perc.playerPos)
            if dist > 150 then
                self:setDestination(grid, perc.playerPos)
            else
                self.path = nil
                self.heading = perc.playerPos:sub(self.pos):angle()
            end
        elseif self.squad and self.squad.sharedTargetPos then
            self:setDestination(grid, self.squad.sharedTargetPos)
        end
    elseif self.state == "flank" then
        local goal = self.tacticalGoal or (self.squad and self.squad.sharedTargetPos)
        if goal then
            self:setDestination(grid, goal)
        end
    elseif self.state == "take_cover" then
        local threat = perc.playerPos or (self.squad and self.squad.sharedTargetPos) or player.pos
        local coverPos = TacticalAI.findBestCover(grid, self.pos, threat, 5)
        self:setDestination(grid, coverPos or threat)
    elseif self.state == "investigate" then
        local targetPos = self.memory:getTargetOfInterest()
        if targetPos then
            self:setDestination(grid, targetPos)
            if self.pos:distTo(targetPos) < 22 and self.memory.timeSinceSeen > 2.5 then
                self.memory.lastKnownPlayerPos = nil
                self.memory.lastHeardPos = nil
            end
        end
    else -- patrol
        if self.pos:distTo(self.patrolTarget) < 24 then
            self.patrolTarget = grid:findRandomWalkableWorldPos()
        end
        self:setDestination(grid, self.patrolTarget)
    end
end

function Enemy:updateMovement(dt, grid, allEnemies)
    if not self.alive then return end

    local steer = Vec2.new(0, 0)
    if self.path and #self.path > 0 then
        steer = steer:add(Steering.followPath(self, grid, self.path, 14))
    elseif self.state == "patrol" then
        steer = steer:add(Steering.wander(self, dt))
    end

    steer = steer:add(Steering.separation(self, allEnemies, self.radius * 3.0))
    steer = steer:add(Steering.obstacleAvoidance(self, grid))

    Steering.integrate(self, steer, grid, dt)
end

function Enemy:draw()
    if not self.alive then return end

    if self.state == "combat" or self.state == "flank" then
        love.graphics.setColor(0.95, 0.30, 0.30)
    elseif self.state == "take_cover" then
        love.graphics.setColor(0.95, 0.72, 0.20)
    elseif self.state == "investigate" then
        love.graphics.setColor(0.85, 0.55, 0.95)
    else
        love.graphics.setColor(0.55, 0.85, 0.45)
    end

    love.graphics.circle("fill", self.pos.x, self.pos.y, self.radius)

    local tip = self.pos:add(Vec2.fromAngle(self.heading, self.radius + 8))
    love.graphics.setColor(1, 1, 1)
    love.graphics.line(self.pos.x, self.pos.y, tip.x, tip.y)

    if self.hp < self.maxHp then
        local bw, bh = 24, 3.5
        local bx, by = self.pos.x - bw * 0.5, self.pos.y - self.radius - 10
        love.graphics.setColor(0.15, 0.15, 0.15, 0.85)
        love.graphics.rectangle("fill", bx, by, bw, bh)
        love.graphics.setColor(0.95, 0.35, 0.35)
        love.graphics.rectangle("fill", bx, by, bw * (self.hp / self.maxHp), bh)
    end
end

return Enemy