local Vec2 = require("src.math.vec2")

local Overlay = {}

function Overlay.draw(grid, player, enemies, drones, squads, soundEvents, flowField, extractionPos, sectorIndex)
    if flowField then
        flowField:draw(grid)
    end

    for _, e in ipairs(enemies) do
        if e.alive then
            local leftAng = e.heading - e.fov * 0.5
            local rightAng = e.heading + e.fov * 0.5
            local pLeft = e.pos:add(Vec2.fromAngle(leftAng, e.viewRange))
            local pRight = e.pos:add(Vec2.fromAngle(rightAng, e.viewRange))

            love.graphics.setColor(1, 1, 0.3, 0.12)
            love.graphics.polygon("fill", e.pos.x, e.pos.y, pLeft.x, pLeft.y, pRight.x, pRight.y)

            love.graphics.setColor(1, 1, 0.3, 0.5)
            love.graphics.line(e.pos.x, e.pos.y, pLeft.x, pLeft.y)
            love.graphics.line(e.pos.x, e.pos.y, pRight.x, pRight.y)

            if e.path and #e.path > 0 then
                love.graphics.setColor(0.2, 0.9, 1.0, 0.85)
                love.graphics.setLineWidth(2)
                local prev = e.pos
                for i = e.pathIndex or 1, #e.path do
                    local pt = e.path[i]
                    love.graphics.line(prev.x, prev.y, pt.x, pt.y)
                    prev = pt
                end
                love.graphics.setLineWidth(1)
            end

            if e.tacticalGoal then
                love.graphics.setColor(1, 0.65, 0.15, 0.85)
                love.graphics.circle("line", e.tacticalGoal.x, e.tacticalGoal.y, 6)
            end

            love.graphics.setColor(1, 1, 1, 0.95)
            local label = string.format("%s [%s]", e.state, e.role)
            love.graphics.print(label, e.pos.x - 28, e.pos.y - 24)
        end
    end

    for _, d in ipairs(drones or {}) do
        if d.alive then
            love.graphics.setColor(0.35, 1.0, 0.65, 0.7)
            love.graphics.print("drone", d.pos.x - 14, d.pos.y - 18)
        end
    end

    for _, ev in ipairs(soundEvents) do
        love.graphics.setColor(0.3, 0.7, 1.0, 0.35)
        love.graphics.circle("line", ev.pos.x, ev.pos.y, ev.radius)
    end

    for _, sq in ipairs(squads) do
        if sq.sharedTargetPos then
            love.graphics.setColor(1, 0.25, 0.25, 0.8)
            love.graphics.circle("line", sq.sharedTargetPos.x, sq.sharedTargetPos.y, 10)
            love.graphics.print("Squad " .. sq.id .. " alert=" .. sq.alertLevel, sq.sharedTargetPos.x + 12, sq.sharedTargetPos.y - 6)
        end
    end

    if extractionPos then
        love.graphics.setColor(0.25, 0.95, 0.55, 0.85)
        love.graphics.circle("line", extractionPos.x, extractionPos.y, 18)
        love.graphics.print("EWAKUACJA", extractionPos.x - 28, extractionPos.y - 28)
    end

    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", 8, 8, 720, 62)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("WASD: ruch | Shift: sprint | Ctrl: skradanie | LPM: strzal | PPM: oslona | E: dym | Q: apteczka", 16, 14)
    love.graphics.print("F1: debug AI | R: restart sektora", 16, 30)
    love.graphics.print(string.format("Sektor: %d | Dym: %d | Apteczki: %d", sectorIndex or 1, player.smokeCharges or 0, player.medkits or 0), 16, 46)
end

return Overlay