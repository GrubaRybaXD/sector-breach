local Memory = {}
Memory.__index = Memory

function Memory.new()
    return setmetatable({
        lastKnownPlayerPos = nil,
        lastHeardPos = nil,
        timeSinceSeen = math.huge,
        timeSinceHeard = math.huge,
        suspicion = 0.0, -- 0.0 do 1.0
    }, Memory)
end

function Memory:update(dt, perception)
    if perception.seesPlayer then
        self.lastKnownPlayerPos = perception.playerPos:clone()
        self.timeSinceSeen = 0
        self.suspicion = 1.0
    else
        self.timeSinceSeen = self.timeSinceSeen + dt
    end

    if perception.heardPos then
        self.lastHeardPos = perception.heardPos:clone()
        self.timeSinceHeard = 0
        self.suspicion = math.max(self.suspicion, 0.65)
    else
        self.timeSinceHeard = self.timeSinceHeard + dt
    end

    -- Powolne wygasanie podejrzliwości
    if not perception.seesPlayer then
        self.suspicion = math.max(0, self.suspicion - dt * 0.12)
    end
end

function Memory:getTargetOfInterest()
    if self.timeSinceSeen < 5.0 and self.lastKnownPlayerPos then
        return self.lastKnownPlayerPos, "seen"
    end
    if self.timeSinceHeard < 6.0 and self.lastHeardPos then
        return self.lastHeardPos, "heard"
    end
    return nil, nil
end

return Memory