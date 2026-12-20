local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- What a page of the open book really shows (1.4 fix round 1, package F2).
-- The tests and the self-check once said "drawn" while the reader saw a
-- blank page: a piece can be made, measured and marked shown and still not
-- be seen (a parent hidden, an alpha of 0, a level under the book's paper,
-- a size of nothing). These two readers ask the game itself, the same way
-- for every place on the book (My Journey, Adventures, Companions, Bring in
-- a story, Options):
--   UI.pageProof.Chain(frame, top)  the first reason the frame is not seen,
--                                   walking up to `top` (nil when seen)
--   UI.pageProof.Count(frame)       how many readable pieces it shows: a
--                                   word that is set, or a picture, on a
--                                   frame that is seen, with alpha over 0
--   UI.pageProof.Px(frame)          its real size in pixels, "WxH px"
-- Nothing here changes a frame; it only reads.
-- =========================================================
local PP = {}
UI.pageProof = PP

local function N(v) return tonumber(v) or 0 end
local function Name(fr)
    local n = fr and fr.GetName and fr:GetName()
    if type(n) == "string" and n ~= "" then return n end
    return fr and (fr.proofName or fr.pageName or fr.hostKey and ("host " .. tostring(fr.hostKey))) or "a frame"
end
PP.Name = Name

local function Alpha(fr)
    if fr.GetEffectiveAlpha then
        local ok, a = pcall(fr.GetEffectiveAlpha, fr)
        if ok and tonumber(a) then return tonumber(a) end
    end
    local ok, a = pcall(fr.GetAlpha, fr)
    return ok and tonumber(a) or 1
end

-- the first reason `frame` is not seen, from itself up to `top` (or the
-- top of its parents): "hidden", "alpha 0", "no size"; nil when seen
function PP.Chain(frame, top)
    local fr, depth = frame, 0
    while fr and depth < 30 do
        local okS, shown = pcall(fr.IsShown, fr)
        if okS and not shown then return Name(fr) .. " hidden" end
        local okA, a = pcall(fr.GetAlpha, fr)
        if okA and tonumber(a) and tonumber(a) < 0.05 then return Name(fr) .. " alpha 0" end
        if fr == top then break end
        local okP, p = pcall(fr.GetParent, fr)
        if not okP or not p or p == fr or type(p) ~= "table" or not p.IsShown then break end
        fr, depth = p, depth + 1
    end
    if frame and frame.GetWidth then
        local w, h = N(frame:GetWidth()), N(frame:GetHeight())
        if w < 1 or h < 1 then return Name(frame) .. " no size" end
    end
    return nil
end

local function Seen(r)
    local okS, shown = pcall(r.IsShown, r)
    if okS and not shown then return false end
    local okA, a = pcall(r.GetAlpha, r)
    if okA and tonumber(a) and tonumber(a) < 0.05 then return false end
    return true
end

local function Readable(r)
    local kind = r.GetObjectType and r:GetObjectType()
    if kind == "FontString" then
        local ok, t = pcall(r.GetText, r)
        return ok and type(t) == "string" and t:match("%S") ~= nil
    end
    if kind == "Texture" then
        local okT, t = pcall(function() return r.GetTexture and r:GetTexture() end)
        if okT and t ~= nil and t ~= "" then return true end
        local okA, at = pcall(function() return r.GetAtlas and r:GetAtlas() end)
        if okA and type(at) == "string" and at ~= "" then return true end
        -- (the harness keeps what was set here)
        if rawget(r, "_tex") ~= nil or rawget(r, "_color") ~= nil then return true end
    end
    return false
end

-- readable pieces of `frame` and its children that are seen (frames that
-- are hidden or at alpha 0 are not walked into; their pieces do not count)
function PP.Count(frame, depth)
    depth = depth or 0
    if not frame or depth > 12 or not Seen(frame) then return 0 end
    local n = 0
    if frame.GetRegions then
        for _, r in ipairs({ frame:GetRegions() }) do
            if type(r) == "table" and Seen(r) and Readable(r) then n = n + 1 end
        end
    end
    if frame.GetChildren then
        for _, c in ipairs({ frame:GetChildren() }) do
            if type(c) == "table" then n = n + PP.Count(c, depth + 1) end
        end
    end
    return n
end

function PP.Px(fr)
    if not (fr and fr.GetWidth) then return "none" end
    local ok, w, h, es = pcall(function() return fr:GetWidth(), fr:GetHeight(), fr:GetEffectiveScale() end)
    if not ok then return "unread" end
    es = N(es) > 0 and N(es) or 1
    return string.format("%dx%d px", math.floor(N(w) * es + 0.5), math.floor(N(h) * es + 0.5))
end

function PP.Level(fr)
    local ok, l = pcall(function() return fr:GetFrameLevel() end)
    return ok and N(l) or 0
end

function PP.Alpha(fr) return Alpha(fr) end
