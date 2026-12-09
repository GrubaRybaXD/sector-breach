local Cellular = {}

-- Typy kafelków:
-- 0 = podłoga (koszt 1.0)
-- 1 = ściana (brak przejścia, blokuje wzrok)
-- 2 = trudny teren / błoto (koszt 2.5)
-- 3 = osłona / skrzynia (przeszkoda lub niska osłona)

local function countWallNeighbors(map, cols, rows, cx, cy, ruleWall)
    local count = 0
    for dy = -1, 1 do
        for dx = -1, 1 do
            if not (dx == 0 and dy == 0) then
                local nx, ny = cx + dx, cy + dy
                if nx < 1 or nx > cols or ny < 1 or ny > rows then
                    count = count + 1
                elseif map[ny][nx] == ruleWall then
                    count = count + 1
                end
            end
        end
    end
    return count
end

local function floodFill(map, cols, rows, startX, startY, visited)
    local component = {}
    local queue = { { x = startX, y = startY } }
    visited[startY][startX] = true

    local head = 1
    while head <= #queue do
        local curr = queue[head]
        head = head + 1
        table.insert(component, curr)

        local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
        for _, d in ipairs(dirs) do
            local nx, ny = curr.x + d[1], curr.y + d[2]
            if nx >= 2 and nx <= cols - 1 and ny >= 2 and ny <= rows - 1 then
                if not visited[ny][nx] and map[ny][nx] ~= 1 then
                    visited[ny][nx] = true
                    table.insert(queue, { x = nx, y = ny })
                end
            end
        end
    end
    return component
end

local function carveCorridor(map, x1, y1, x2, y2)
    local cx, cy = x1, y1
    while cx ~= x2 do
        if map[cy] and map[cy][cx] then
            map[cy][cx] = 0
        end
        cx = cx + (x2 > cx and 1 or -1)
    end
    while cy ~= y2 do
        if map[cy] and map[cy][cx] then
            map[cy][cx] = 0
        end
        cy = cy + (y2 > cy and 1 or -1)
    end
    if map[y2] and map[y2][x2] then
        map[y2][x2] = 0
    end
end

function Cellular.generate(cols, rows, seed)
    if seed then
        math.randomseed(seed)
    end

    local map = {}
    local fillProb = 0.44

    for y = 1, rows do
        map[y] = {}
        for x = 1, cols do
            if x == 1 or x == cols or y == 1 or y == rows then
                map[y][x] = 1
            else
                map[y][x] = (math.random() < fillProb) and 1 or 0
            end
        end
    end

    -- 4 iteracje automatu komórkowego (reguła 5-4)
    for _ = 1, 4 do
        local nextMap = {}
        for y = 1, rows do
            nextMap[y] = {}
            for x = 1, cols do
                if x == 1 or x == cols or y == 1 or y == rows then
                    nextMap[y][x] = 1
                else
                    local walls = countWallNeighbors(map, cols, rows, x, y, 1)
                    if walls >= 5 then
                        nextMap[y][x] = 1
                    elseif walls <= 3 then
                        nextMap[y][x] = 0
                    else
                        nextMap[y][x] = map[y][x]
                    end
                end
            end
        end
        map = nextMap
    end

    -- Wyznaczanie spójnych obszarów podłogi i łączenie ich
    local visited = {}
    for y = 1, rows do
        visited[y] = {}
        for x = 1, cols do
            visited[y][x] = false
        end
    end

    local regions = {}
    for y = 2, rows - 1 do
        for x = 2, cols - 1 do
            if not visited[y][x] and map[y][x] == 0 then
                local comp = floodFill(map, cols, rows, x, y, visited)
                if #comp >= 8 then
                    table.insert(regions, comp)
                else
                    -- Zasyp małe izolowane kieszenie
                    for _, cell in ipairs(comp) do
                        map[cell.y][cell.x] = 1
                    end
                end
            end
        end
    end

    for i = 1, #regions - 1 do
        local a = regions[i][math.random(1, #regions[i])]
        local b = regions[i + 1][math.random(1, #regions[i + 1])]
        carveCorridor(map, a.x, a.y, b.x, b.y)
    end

    -- Dodanie trudnego terenu (2) oraz osłon (3)
    for y = 2, rows - 1 do
        for x = 2, cols - 1 do
            if map[y][x] == 0 then
                local r = math.random()
                if r < 0.08 then
                    map[y][x] = 2
                elseif r < 0.13 then
                    local walls = countWallNeighbors(map, cols, rows, x, y, 1)
                    if walls == 0 then
                        map[y][x] = 3
                    end
                end
            end
        end
    end

    return map
end

return Cellular