local Vec2 = {}
Vec2.__index = Vec2

function Vec2.new(x, y)
    return setmetatable({ x = x or 0, y = y or 0 }, Vec2)
end

function Vec2:clone()
    return Vec2.new(self.x, self.y)
end

function Vec2:add(v)
    return Vec2.new(self.x + v.x, self.y + v.y)
end

function Vec2:sub(v)
    return Vec2.new(self.x - v.x, self.y - v.y)
end

function Vec2:scale(s)
    return Vec2.new(self.x * s, self.y * s)
end

function Vec2:lenSq()
    return self.x * self.x + self.y * self.y
end

function Vec2:len()
    return math.sqrt(self.x * self.x + self.y * self.y)
end

function Vec2:normalized()
    local l = self:len()
    if l < 1e-6 then
        return Vec2.new(0, 0)
    end
    return Vec2.new(self.x / l, self.y / l)
end

function Vec2:limit(maxLen)
    local lSq = self:lenSq()
    if lSq > maxLen * maxLen then
        local n = self:normalized()
        return n:scale(maxLen)
    end
    return self:clone()
end

function Vec2:dot(v)
    return self.x * v.x + self.y * v.y
end

function Vec2:distTo(v)
    local dx = self.x - v.x
    local dy = self.y - v.y
    return math.sqrt(dx * dx + dy * dy)
end

function Vec2:angle()
    return math.atan2(self.y, self.x)
end

function Vec2.fromAngle(angle, mag)
    mag = mag or 1
    return Vec2.new(math.cos(angle) * mag, math.sin(angle) * mag)
end

return Vec2