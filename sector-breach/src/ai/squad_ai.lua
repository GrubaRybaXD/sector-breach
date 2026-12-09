local TacticalAI = require("src.ai.tactical_ai")

local SquadAI = {}
SquadAI.__index = SquadAI

function SquadAI.new(id, members)
    local self = setmetatable({
        id = id,
        members = members or {},
        alertLevel = 0, -- 0 = spokojny, 1 = czujny, 2 = bojowy
        sharedTargetPos = nil,
    }, SquadAI)
    self:assignRoles()
    return self
end

function SquadAI:assignRoles()
    local roles = { "vanguard", "flanker", "support" }
    for i, m in ipairs(self.members) do
        m.squad = self
        m.role = roles[((i - 1) % #roles) + 1]
    end
end

function SquadAI:update(dt, grid, player)
    local anySees = false
    local latestPos = nil

    for _, m in ipairs(self.members) do
        if m.alive and m.memory.timeSinceSeen < 1.0 and m.memory.lastKnownPlayerPos then
            anySees = true
            latestPos = m.memory.lastKnownPlayerPos
        elseif m.alive and m.memory.lastKnownPlayerPos and not latestPos then
            latestPos = m.memory.lastKnownPlayerPos
        end
    end

    if anySees and latestPos then
        self.alertLevel = 2
        self.sharedTargetPos = latestPos:clone()
    elseif latestPos and self.alertLevel >= 1 then
        self.sharedTargetPos = latestPos:clone()
    elseif self.alertLevel > 0 then
        self.alertLevel = math.max(0, self.alertLevel - dt * 0.15)
    end

    -- Przydzielanie celów taktycznych w zależności od roli w oddziale
    if self.alertLevel == 2 and self.sharedTargetPos then
        local flankSign = 1
        for _, m in ipairs(self.members) do
            if m.alive then
                if m.role == "flanker" then
                    m.tacticalGoal = TacticalAI.computeFlankPosition(grid, self.sharedTargetPos, player.heading, flankSign, 145)
                    flankSign = -flankSign
                elseif m.role == "support" then
                    local cover = TacticalAI.findBestCover(grid, m.pos, self.sharedTargetPos, 5)
                    m.tacticalGoal = cover or self.sharedTargetPos:clone()
                else
                    m.tacticalGoal = self.sharedTargetPos:clone()
                end
            end
        end
    end
end

return SquadAI