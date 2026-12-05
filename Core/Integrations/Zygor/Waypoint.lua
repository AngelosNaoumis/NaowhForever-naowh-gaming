-- Waypoint.lua: an optional guide destination feed for the Waypoint Pin, from Zygor.
local ns = _G.NaowhForever

local ADDON = "ZygorGuidesViewerForever"
local PERCENT = 100
local TEXT_GUIDE = ns.L("Guide destination")

local active, queued, settingsHooked
local hookedPointer, hookedArrows, events
local lastMap, lastX, lastY, lastStep, details

local function Viewer()
    local viewer = _G.ZygorGuidesViewer
    local pointer = type(viewer) == "table" and viewer.Pointer
    if type(pointer) == "table" and type(pointer.ShowArrow) == "function"
        and type(pointer.HideArrow) == "function" and type(pointer.SetupArrow) == "function" then
        return viewer, pointer
    end
end

function ns.ZygorFollowable()
    return Viewer() ~= nil
end

local function Stop()
    if details then ns.ClearGuideWaypoint(details) end
    lastMap, lastX, lastY, lastStep, details = nil, nil, nil, nil, nil
end

local function Plain(text)
    if not canaccessvalue(text) or type(text) ~= "string" then return end
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$")
    if text ~= "" then return ns.PlainText(text) end
end

local function Title(waypoint)
    if type(waypoint.GetArrowTitle) == "function" then
        local ok, text = pcall(waypoint.GetArrowTitle, waypoint)
        local title = ok and Plain(text)
        if title then return title end
    end
    return Plain(waypoint.title) or TEXT_GUIDE
end

local function Number(value)
    if not canaccessvalue(value) then return end
    local n = tonumber(value)
    if n and n == n then return n end
end

local function Sync()
    queued = false
    if not active then return end
    local viewer, pointer = Viewer()
    local arrow = pointer and pointer.ArrowFrame
    if not (arrow and type(arrow.IsShown) == "function") then Stop() return end
    local ok, shown = pcall(arrow.IsShown, arrow)
    local waypoint = ok and canaccessvalue(shown) and shown and arrow.waypoint
    if not canaccessvalue(waypoint) or type(waypoint) ~= "table" then Stop() return end
    local map, x, y = Number(waypoint.m), Number(waypoint.x), Number(waypoint.y)
    if not (map and map > 0 and map % 1 == 0 and x and x >= 0 and x <= 1 and y and y >= 0 and y <= 1) then
        Stop()
        return
    end
    local step = viewer.CurrentStep
    local title = Title(waypoint)
    if map == lastMap and x == lastX and y == lastY and step == lastStep then
        if title == details.title then return end
        local placed = ns.placedWaypoint
        if placed and placed.details == details and placed.title == details.title then placed.title = title end
        details.title = title
        if ns.RefreshWaypointPin then ns.RefreshWaypointPin() end
        return
    end
    local replacement = { guide = true, title = title }
    if not ns.SetGuideWaypoint(title, map, x * PERCENT, y * PERCENT, replacement) then Stop() return end
    lastMap, lastX, lastY, lastStep, details = map, x, y, step, replacement
end

local function Queue()
    if not active or queued then return end
    queued = true
    C_Timer.After(0, Sync)
end

local function HookArrow(pointer)
    if not active then return end
    local arrow = pointer.ArrowFrame
    if arrow and type(arrow.HookScript) == "function" and not hookedArrows[arrow] then
        hookedArrows[arrow] = true
        arrow:HookScript("OnShow", Queue)
        arrow:HookScript("OnHide", Queue)
    end
    Queue()
end

local function Follow()
    local _, pointer = Viewer()
    if not pointer then return end
    if pointer ~= hookedPointer then
        hookedPointer = pointer
        hookedArrows = setmetatable({}, { __mode = "k" })
        hooksecurefunc(pointer, "ShowArrow", Queue)
        hooksecurefunc(pointer, "HideArrow", Queue)
        hooksecurefunc(pointer, "SetupArrow", HookArrow)
    end
    HookArrow(pointer)
    return true
end

local function OnAddonLoaded(self, _, name)
    if name == ADDON and Follow() then self:UnregisterEvent("ADDON_LOADED") end
end

local Apply

local function OnSetting(key)
    if key == "enabled" or key == "waypoints" or key == "waypointZygor" then Apply() end
end

function Apply()
    local S = ns.QoLSettings
    if S and not settingsHooked then
        settingsHooked = true
        hooksecurefunc(S, "Set", OnSetting)
    end
    local on = S and S.Get("enabled") and S.Get("waypoints") and S.Get("waypointZygor")
        and ns.WaypointPinOn and ns.WaypointPinOn()
    if not on then
        if events then events:UnregisterEvent("ADDON_LOADED") end
        if active then Stop() end
        active = false
        return
    end
    active = true
    if Follow() then
        if events then events:UnregisterEvent("ADDON_LOADED") end
    else
        if not events then
            events = CreateFrame("Frame")
            events:SetScript("OnEvent", OnAddonLoaded)
        end
        events:RegisterEvent("ADDON_LOADED")
    end
end

ns.OnApply(Apply)
