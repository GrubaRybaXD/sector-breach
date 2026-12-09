local Grid = require("src.world.grid")
local Player = require("src.entities.player")
local Enemy = require("src.entities.enemy")
local Drone = require("src.entities.drone")
local SquadAI = require("src.ai.squad_ai")
local FlowField = require("src.ai.flow_field")
local Overlay = require("src.debug.overlay")

local TILE_SIZE = 24
local grid
local player
local enemies = {}
local drones = {}
local squads = {}
local soundEvents = {}
local projectiles = {}
local flowField
local extractionPos
local sectorIndex = 1
local debugEnabled = true
local aiTickAccumulator = 0
local AI_TICK_INTERVAL = 1 / 15

local function setupWorld(nextSector)
    if nextSector then
        sectorIndex = sectorIndex + 1
    end

    grid = Grid.new(53, 30, TILE_SIZE, os.time() + sectorIndex * 97)
    player = Player.new(grid:findRandomWalkableWorldPos())
    extractionPos = grid:findRandomWalkableWorldPos()
    while extractionPos:distTo(player.pos) < 260 do
        extractionPos = grid:findRandomWalkableWorldPos()
    end

    enemies = {}
    drones = {}
    squads = {}
    soundEvents = {}
    projectiles = {}
    flowField = FlowField.new(grid.cols, grid.rows)

    local numSquads = math.min(3, 1 + math.floor((sectorIndex + 1) / 2))
    for s = 1, numSquads do
        local members = {}
        for _ = 1, 3 do
            local pos = grid:findRandomWalkableWorldPos()
            while pos:distTo(player.pos) < 180 do
                pos = grid:findRandomWalkableWorldPos()
            end
            local e = Enemy.new(pos, grid, grid:findRandomWalkableWorldPos())
            table.insert(enemies, e)
            table.insert(members, e)
        end
        table.insert(squads, SquadAI.new(s, members))
    end

    local droneCount = 3 + sectorIndex
    for _ = 1, droneCount do
        local dpos = grid:findRandomWalkableWorldPos()
        while dpos:distTo(player.pos) < 200 do
            dpos = grid:findRandomWalkableWorldPos()
        end
        table.insert(drones, Drone.new(dpos))
    end
end

local function anyEnemyAlive()
    for _, e in ipairs(enemies) do
        if e.alive then
            return true
        end
    end
    for _, d in ipairs(drones) do
        if d.alive then
            return true
        end
    end
    return false
end

function love.load()
    setupWorld(false)
end

function love.keypressed(key)
    if key == "f1" then
        debugEnabled = not debugEnabled
    elseif key == "r" then
        sectorIndex = 1
        setupWorld(false)
    elseif key == "e" then
        player:throwSmoke(grid, soundEvents)
    elseif key == "q" then
        player:useMedkit()
    end
end

function love.mousepressed(x, y, button)
    if button == 2 then
        grid:toggleObstacleAtWorld(x, y)
    end
end

function love.update(dt)
    dt = math.min(dt, 0.05)
    grid:update(dt)

    local nextSounds = {}
    for _, ev in ipairs(soundEvents) do
        ev.ttl = (ev.ttl or 0.35) - dt
        if ev.ttl > 0 then
            table.insert(nextSounds, ev)
        end
    end
    soundEvents = nextSounds

    player:update(dt, grid, soundEvents, projectiles)

    -- Przejście do kolejnego sektora po oczyszczeniu i wejściu do strefy ewakuacji
    if player.hp > 0 and not anyEnemyAlive() and extractionPos and player.pos:distTo(extractionPos) <= 26 then
        setupWorld(true)
        return
    end

    aiTickAccumulator = aiTickAccumulator + dt
    if aiTickAccumulator >= AI_TICK_INTERVAL then
        local tickDt = aiTickAccumulator
        aiTickAccumulator = 0

        for _, e in ipairs(enemies) do
            e:updateAI(tickDt, grid, player, soundEvents)
        end

        for _, sq in ipairs(squads) do
            sq:update(tickDt, grid, player)
        end

        -- Aktualizacja Flow Field dla roju dronów (gdy gracz blisko lub jest alarm)
        local squadAlert = false
        for _, sq in ipairs(squads) do
            if sq.alertLevel == 2 and sq.sharedTargetPos then
                squadAlert = true
                if flowField:needsRebuild(grid, sq.sharedTargetPos) then
                    flowField:compute(grid, sq.sharedTargetPos)
                end
                break
            end
        end

        if not squadAlert and player.hp > 0 then
            for _, d in ipairs(drones) do
                if d.alive and d.pos:distTo(player.pos) <= d.detectRange * 1.2 then
                    if flowField:needsRebuild(grid, player.pos) then
                        flowField:compute(grid, player.pos)
                    end
                    break
                end
            end
        end
    end

    local allCombatUnits = {}
    for _, e in ipairs(enemies) do table.insert(allCombatUnits, e) end
    for _, d in ipairs(drones) do table.insert(allCombatUnits, d) end

    for _, e in ipairs(enemies) do
        e:updateMovement(dt, grid, allCombatUnits)
        e:updateCombat(dt, grid, player, projectiles, soundEvents)
    end

    for _, d in ipairs(drones) do
        d:update(dt, grid, flowField, player, allCombatUnits, projectiles, soundEvents)
    end

    local nextProjectiles = {}
    for _, p in ipairs(projectiles) do
        p:update(dt, grid, player, allCombatUnits)
        if p.active then
            table.insert(nextProjectiles, p)
        end
    end
    projectiles = nextProjectiles
end

function love.draw()
    grid:draw()

    if extractionPos then
        love.graphics.setColor(0.2, 0.85, 0.5, 0.25)
        love.graphics.circle("fill", extractionPos.x, extractionPos.y, 20)
        love.graphics.setColor(0.3, 1.0, 0.6, 0.85)
        love.graphics.circle("line", extractionPos.x, extractionPos.y, 20)
    end

    for _, p in ipairs(projectiles) do
        p:draw()
    end

    player:draw()

    for _, e in ipairs(enemies) do
        e:draw()
    end

    for _, d in ipairs(drones) do
        d:draw()
    end

    if debugEnabled then
        Overlay.draw(grid, player, enemies, drones, squads, soundEvents, flowField, extractionPos, sectorIndex)
    end

    if player.hp <= 0 then
        love.graphics.setColor(0, 0, 0, 0.78)
        love.graphics.rectangle("fill", 320, 320, 640, 70)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("PORAZKA - nacisnij R, aby zaczac od poczatku", 330, 346, 620, "center")
    elseif not anyEnemyAlive() then
        love.graphics.setColor(0, 0, 0, 0.78)
        love.graphics.rectangle("fill", 300, 320, 680, 70)
        love.graphics.setColor(0.4, 1.0, 0.7)
        love.graphics.printf("WROGOWIE WYELIMINOWANI - wejdz do strefy EWAKUACJI", 310, 346, 660, "center")
    end
end