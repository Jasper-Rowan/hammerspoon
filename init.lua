-- Hammerspoon Tiling Config
-- Hotkeys:
--   Ctrl+Opt+T        → Snap to nearest cell; if already snapped, randomly shuffle
--   Ctrl+Opt+Q        → Quad (2x2) with frontmost 4 windows
--   Ctrl+Opt+Cmd+R    → Reload this config

-- ─── Helper: get visible, standard windows on the focused screen ───
local function windowsOnCurrentScreen()
    local screen = hs.screen.mainScreen()
    local wins = {}
    for _, w in ipairs(hs.window.orderedWindows()) do
        if w:isStandard() and w:isVisible() and w:screen() == screen then
            table.insert(wins, w)
        end
    end
    return wins
end

-- ─── Build a uniform cols×rows grid of tile rects ───
local function buildGrid(cols, rows, sf)
    local tiles = {}
    local cellW = sf.w / cols
    local cellH = sf.h / rows
    for r = 0, rows - 1 do
        for c = 0, cols - 1 do
            table.insert(tiles, hs.geometry.rect(
                sf.x + c * cellW, sf.y + r * cellH, cellW, cellH
            ))
        end
    end
    return tiles
end

-- ─── Compute a list of tile rects that exactly cover the screen ───
-- Uses a uniform grid when count factors cleanly (2, 4, 6, 8, 9, 12, …);
-- otherwise falls back to a master-stack 2-column split (floor(n/2) | ceil(n/2)).
-- This guarantees zero unused screen space for any window count.
local function computeTiles(count, sf)
    if count <= 0 then return {} end
    if count == 1 then return buildGrid(1, 1, sf) end
    if count == 2 then return buildGrid(2, 1, sf) end

    local bestCols, bestRows, bestScore = nil, nil, math.huge
    for cols = 2, count do
        if count % cols == 0 then
            local rows = count / cols
            if rows >= 2 then
                local cellW = sf.w / cols
                local cellH = sf.h / rows
                local score = math.abs(math.log(cellW / cellH))
                if score < bestScore then
                    bestScore = score
                    bestCols, bestRows = cols, rows
                end
            end
        end
    end
    if bestCols then return buildGrid(bestCols, bestRows, sf) end

    local leftN = math.floor(count / 2)
    local rightN = count - leftN
    local halfW = sf.w / 2
    local tiles = {}
    local leftH = sf.h / leftN
    for i = 0, leftN - 1 do
        table.insert(tiles, hs.geometry.rect(sf.x, sf.y + i * leftH, halfW, leftH))
    end
    local rightH = sf.h / rightN
    for i = 0, rightN - 1 do
        table.insert(tiles, hs.geometry.rect(sf.x + halfW, sf.y + i * rightH, halfW, rightH))
    end
    return tiles
end

-- ─── Assign windows to nearest tile (by center) and resize ───
local function assignToTiles(wins, tiles)
    local winCenters = {}
    for i, w in ipairs(wins) do
        local f = w:frame()
        winCenters[i] = { win = w, cx = f.x + f.w / 2, cy = f.y + f.h / 2 }
    end
    table.sort(winCenters, function(a, b)
        if math.abs(a.cy - b.cy) > 50 then return a.cy < b.cy end
        return a.cx < b.cx
    end)

    local used = {}
    local result = {}
    for _, wc in ipairs(winCenters) do
        local bestIdx, bestDist = nil, math.huge
        for i, t in ipairs(tiles) do
            if not used[i] then
                local dx = wc.cx - (t.x + t.w / 2)
                local dy = wc.cy - (t.y + t.h / 2)
                local dist = dx * dx + dy * dy
                if dist < bestDist then
                    bestDist = dist
                    bestIdx = i
                end
            end
        end
        if bestIdx then
            used[bestIdx] = true
            local t = tiles[bestIdx]
            local frame = hs.geometry.rect(t.x, t.y, t.w, t.h)
            wc.win:setFrame(frame, 0)
            result[wc.win:id()] = frame
        end
    end
    return result
end

-- ─── Fisher-Yates shuffle ───
local function shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(i)
        t[i], t[j] = t[j], t[i]
    end
end

-- ─── Check if all windows are already at snapped positions (within 2px) ───
local function alreadySnapped(wins, lastSnap)
    if not lastSnap then return false end
    for _, w in ipairs(wins) do
        local saved = lastSnap[w:id()]
        if not saved then return false end
        local f = w:frame()
        if math.abs(f.x - saved.x) > 2 or math.abs(f.y - saved.y) > 2 then
            return false
        end
    end
    return true
end

-- ─── State: remember last snapped positions ───
local lastSnap = nil

-- ─── Ctrl+Opt+T: Tile to fill screen; shuffle if already tiled ───
hs.hotkey.bind({"ctrl", "alt"}, "T", function()
    local wins = windowsOnCurrentScreen()
    if #wins == 0 then
        hs.alert.show("No windows to tile")
        return
    end
    local screenFrame = hs.screen.mainScreen():frame()
    local tiles = computeTiles(#wins, screenFrame)

    if alreadySnapped(wins, lastSnap) then
        local order = {}
        for _, w in ipairs(wins) do table.insert(order, w) end
        shuffle(order)
        lastSnap = {}
        for i, w in ipairs(order) do
            local t = tiles[i]
            local frame = hs.geometry.rect(t.x, t.y, t.w, t.h)
            w:setFrame(frame, 0)
            lastSnap[w:id()] = frame
        end
        hs.alert.show("Shuffled " .. #wins .. " windows")
    else
        lastSnap = assignToTiles(wins, tiles)
        hs.alert.show("Snapped " .. #wins .. " windows")
    end
end)

-- ─── Ctrl+Opt+Q: Snap frontmost 4 windows to 2x2 quad ───
hs.hotkey.bind({"ctrl", "alt"}, "Q", function()
    local wins = windowsOnCurrentScreen()
    local quad = {}
    for i = 1, math.min(4, #wins) do
        table.insert(quad, wins[i])
    end
    if #quad == 0 then
        hs.alert.show("No windows to tile")
        return
    end
    local screenFrame = hs.screen.mainScreen():frame()
    assignToTiles(quad, buildGrid(2, 2, screenFrame))
    hs.alert.show("Quad: " .. #quad .. " windows")
end)

-- ─── Ctrl+Opt+Cmd+R: Reload config ───
hs.hotkey.bind({"ctrl", "alt", "cmd"}, "R", function()
    hs.reload()
end)

-- ─── SuperWhisper: BM307 side buttons → Ctrl+Space ───
-- BM307's side buttons both map to middle click (button 2) at the Bluetooth level.
-- Note: scroll wheel click (also button 2) will also trigger this.
local superwhisperWatcher = hs.eventtap.new(
    { hs.eventtap.event.types.otherMouseDown },
    function(event)
        local btn = event:getIntegerValueField(
            hs.eventtap.event.fields.mouseEventButtonNumber
        )
        if btn == 2 then
            hs.eventtap.keyStroke({"ctrl"}, "space")
            return true
        end
        return false
    end
)
superwhisperWatcher:start()

-- ─── Startup notification ───
hs.alert.show("Hammerspoon loaded ✓")
