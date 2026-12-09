local Vec2 = require("src.math.vec2")

local Projectile = {}
Projectile.__index = Projectile

function Projectile.new(pos, dir, speed, damage, ownerType, spread)
    spread = spread or 0
    local angle = dir:angle() + (math.random() - 0.5) * spread
    local vel = Vec2.fromAngle(angle, speed)

    return setmetatable({
        pos = pos:clone(),
        vel = vel,
        damage = damage or 20,
        ownerType = ownerType or "player", -- "player" lub "enemy"
        radius = 3.5,
        life = 1.6,
        active = true,
    }, Projectile)
end

function Projectile:update(dt, grid, player, enemies)
    if not self.active then return end

    self.life = self.life - dt
    if self.life <= 0 then
        self.active = false
        return
    end

    local nextPos = self.pos:add(self.vel:scale(dt))

    -- Kolizja ze ścianą lub osłoną
    local tx, ty = grid:worldToTile(nextPos.x, nextPos.y)
    if not grid:inBounds(tx, ty) or grid:blocksVision(tx, ty) or grid:isPointInSmoke(nextPos.x, nextPos.y) then
        if grid:inBounds(tx, ty) and grid:getTile(tx, ty) == 3 and math.random() < 0.5 then
            grid:destroyObstacleAtWorld(nextPos.x, nextPos.y)
        end
        self.active = false
        return
    end

    -- Trafienie wrogów przez pocisk gracza
    if self.ownerType == "player" then
        for _, e in ipairs(enemies) do
            if e.alive and nextPos:distTo(e.pos) <= (e.radius + self.radius) then
                e.hp = math.max(0, e.hp - self.damage)
                if e.hp <= 0 then
                    e.alive = false
                end
                self.active = false
                return
            end
        end
    -- Trafienie gracza przez pocisk NPC
    elseif self.ownerType == "enemy" then
        if player.hp > 0 and nextPos:distTo(player.pos) <= (player.radius + self.radius) then
            player.hp = math.max(0, player.hp - self.damage)
            self.active = false
            return
        end
    end

    self.pos = nextPos
end

function Projectile:draw()
    if not self.active then return end
    if self.ownerType == "player" then
        love.graphics.setColor(0.35, 0.95, 1.0)
    else
        love.graphics.setColor(1.0, 0.45, 0.25)
    end
    love.graphics.circle("fill", self.pos.x, self.pos.y, self.radius)
end

return Projectile