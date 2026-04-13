-- Personal Hammerspoon Config
-- Hotkeys:
--   Ctrl+Opt+T        → SnapTile: tile all windows to fill screen (shuffle if already tiled)
--   Ctrl+Opt+Q        → SnapTile: 2x2 quad the frontmost 4 windows
--   Ctrl+Opt+Cmd+R    → Reload this config

-- ─── SnapTile: window tiling ───
-- Source: https://github.com/Jasper-Rowan/SnapTile.spoon (submodule at Spoons/SnapTile.spoon)
hs.loadSpoon("SnapTile")
spoon.SnapTile:bindHotkeys({
    tile = {{"ctrl", "alt"}, "T"},
    quad = {{"ctrl", "alt"}, "Q"},
})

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
