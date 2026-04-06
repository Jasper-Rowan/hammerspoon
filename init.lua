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

-- ─── Grid dimensions based on window count ───
local function gridDims(count)
    if count == 1 then return 1, 1
    elseif count == 2 then return 2, 1
    elseif count <= 4 then return 2, 2
    elseif count <= 6 then return 3, 2
    elseif count <= 9 then return 3, 3
    else
        local cols = math.ceil(math.sqrt(count))
        return cols, math.ceil(count / cols)
    end
end

-- ─── Snap windows to nearest grid cell based on current position ───
-- Returns a table of { winId → {x,y,w,h} } representing where windows landed.
local function snapToGrid(wins, screenFrame, cols, rows)
    local cellW = screenFrame.w / cols
    local cellH = screenFrame.h / rows

    local cells = {}
    for r = 0, rows - 1 do
        for c = 0, cols - 1 do
            table.insert(cells, {
                col = c, row = r,
                cx = screenFrame.x + c * cellW + cellW / 2,
                cy = screenFrame.y + r * cellH + cellH / 2,
            })
        end
    end

    local winCenters = {}
    for i, w in ipairs(wins) do
        local f = w:frame()
        winCenters[i] = { win = w, cx = f.x + f.w / 2, cy = f.y + f.h / 2 }
    end

    table.sort(winCenters, function(a, b)
        local rowA = math.floor((a.cy - screenFrame.y) / cellH)
        local rowB = math.floor((b.cy - screenFrame.y) / cellH)
        if rowA ~= rowB then return rowA < rowB end
        return a.cx < b.cx
    end)

    local usedCells = {}
    local result = {}
    for _, wc in ipairs(winCenters) do
        local bestCell, bestDist = nil, math.huge
        for ci, cell in ipairs(cells) do
            if not usedCells[ci] then
                local dx = wc.cx - cell.cx
                local dy = wc.cy - cell.cy
                local dist = dx * dx + dy * dy
                if dist < bestDist then
                    bestDist = dist
                    bestCell = { idx = ci, col = cell.col, row = cell.row }
                end
            end
        end
        if bestCell then
            usedCells[bestCell.idx] = true
            local newFrame = hs.geometry.rect(
                screenFrame.x + bestCell.col * cellW,
                screenFrame.y + bestCell.row * cellH,
                cellW,
                cellH
            )
            wc.win:setFrame(newFrame, 0)
            result[wc.win:id()] = newFrame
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

-- ─── Ctrl+Opt+T: Snap to nearest cell; shuffle if already snapped ───
hs.hotkey.bind({"ctrl", "alt"}, "T", function()
    local wins = windowsOnCurrentScreen()
    if #wins == 0 then
        hs.alert.show("No windows to tile")
        return
    end
    local cols, rows = gridDims(#wins)
    local screenFrame = hs.screen.mainScreen():frame()
    local cellW = screenFrame.w / cols
    local cellH = screenFrame.h / rows

    if alreadySnapped(wins, lastSnap) then
        -- Already snapped — randomly shuffle
        local cells = {}
        for r = 0, rows - 1 do
            for c = 0, cols - 1 do
                table.insert(cells, { col = c, row = r })
            end
        end
        shuffle(cells)
        lastSnap = {}
        for i, w in ipairs(wins) do
            local cell = cells[i]
            local newFrame = hs.geometry.rect(
                screenFrame.x + cell.col * cellW,
                screenFrame.y + cell.row * cellH,
                cellW,
                cellH
            )
            w:setFrame(newFrame, 0)
            lastSnap[w:id()] = newFrame
        end
        hs.alert.show("Shuffled " .. #wins .. " windows")
    else
        -- Not snapped yet — snap to nearest cell
        lastSnap = snapToGrid(wins, screenFrame, cols, rows)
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
    snapToGrid(quad, screenFrame, 2, 2)
    hs.alert.show("Quad: " .. #quad .. " windows")
end)

-- ─── Ctrl+Opt+Cmd+R: Reload config ───
hs.hotkey.bind({"ctrl", "alt", "cmd"}, "R", function()
    hs.reload()
end)

-- ─── BM307 button diagnostic — 30-second timeout, other buttons only ───
-- Only watches "other" buttons (3+), never touches left/right click.
-- Auto-stops after 30 seconds.
local diagWatcher = hs.eventtap.new(
    { hs.eventtap.event.types.otherMouseDown },
    function(event)
        local btn = event:getIntegerValueField(
            hs.eventtap.event.fields.mouseEventButtonNumber
        )
        local msg = "BM307 button: " .. btn
        hs.alert.show(msg, 3)
        print(msg)
        return false
    end
)
diagWatcher:start()
hs.alert.show("BM307 diagnostic ON — click side/DPI buttons (30s)", 4)

hs.timer.doAfter(30, function()
    diagWatcher:stop()
    hs.alert.show("BM307 diagnostic OFF", 2)
    print("BM307 diagnostic stopped")
end)

-- ─── Startup notification ───
hs.alert.show("Hammerspoon tiling loaded ✓")
