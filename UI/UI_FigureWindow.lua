local ADDON_NAME, ns = ...
-- The window of one figure or boss (0.8.0: split out of UI_Scenes.lua).
local UI = ns.UI
local F = UI.figures
local ApplyCam, BOSS_UNKNOWN, ClassRGB, ClearSlotModel, FIG_ASPECT, FitModel, Hex, MEDIA,
    NearUnit, SHADOW_TOP, SetBossModel, ShowReal, ShowStandIn, TEX_L, TEX_R =
    F.ApplyCam, F.BOSS_UNKNOWN, F.ClassRGB, F.ClearSlotModel, F.FIG_ASPECT, F.FitModel,
    F.Hex, F.MEDIA, F.NearUnit, F.SHADOW_TOP, F.SetBossModel, F.ShowReal, F.ShowStandIn,
    F.TEX_L, F.TEX_R

-- =========================================================
-- 0.6.4: click a figure and its own small window opens: the
-- figure enlarged (you or someone near you in 3D, drag to turn them;
-- everyone else as their shadow), who they were on this run, and their
-- items. Your own gear is known; other players' gear never is
-- (with Record party gear, inspected once per run), and what they won.
-- A boss shows its model and what it dropped.
-- 1.0.1 (the author 5 Dec): the short tale opens the same window, smaller, for
-- a person of the party: their figure, what the Companions book knows of
-- them, what they won, and a way to their page.
--   UI.OpenFigure(st, p, isYou, isBoss, opts)
--     opts = { about = { head, lines }, companion = key (their page),
--              compact = true (a shorter stage, no worn gear),
--              beside = frame (opens at its right edge) }
--   UI.HideFigure()
-- =========================================================
do
    local f, title, info, content, stage, fig, glow, bossModel, skull, page
    local rows = {}
    local STAGE_H, STAGE_SMALL = 250, 190
    local MAX_ITEMS = 12
    local FIG_H, TEXT_W = 232, 330 - 28
    -- 0.6.4: zoom with the wheel or the + and - buttons. It opens
    -- zoomed in a little, so the figure fills the stage.
    local ZOOM_START, ZOOM_MIN, ZOOM_MAX = 1.0, 0.6, 3.0
    local function ApplyZoom()
        local z = stage.zoom or ZOOM_START
        if fig.model and fig.model:IsShown() then
            -- the camera moves in and rises toward the face
            fig.camZoom = z
            fig.camPanX = stage.panX or 0
            fig.camPanZ = stage.panZ or 0
            ApplyCam(fig)
        end
        if fig.shadow:IsShown() then
            -- the cut-out grows, kept centered cleanly inside the viewport
            local fh = stage.figH or FIG_H
            fig:SetSize(fh * FIG_ASPECT * z, fh * z)
            fig:ClearAllPoints()
            fig:SetPoint("BOTTOM", stage, "BOTTOM", (stage.panX or 0) * 40, 6 + (stage.panZ or 0) * 40)
        end
        if bossModel and bossModel:IsShown() then
            if bossModel.SetCamDistanceScale then pcall(bossModel.SetCamDistanceScale, bossModel, 1 / z) end
            if bossModel.SetPosition then pcall(bossModel.SetPosition, bossModel, 0, -(stage.panX or 0) * 0.4, -(stage.panZ or 0) * 0.4) end
        end
    end
    local function Zoom(step)
        stage.zoom = math.max(ZOOM_MIN, math.min(ZOOM_MAX, (stage.zoom or ZOOM_START) + step))
        ApplyZoom()
    end
    local function RgbFromHex(hex)
        local h = tostring(hex or "ffffff")
        return (tonumber(h:sub(1, 2), 16) or 255) / 255,
               (tonumber(h:sub(3, 4), 16) or 255) / 255,
               (tonumber(h:sub(5, 6), 16) or 255) / 255
    end
    local function GetRow(idx)
        local row = rows[idx]
        if row then return row end
        row = CreateFrame("Frame", nil, content)
        local box = CreateFrame("Frame", nil, row)
        box:SetSize(16, 16)
        box:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        box.icon = box:CreateTexture(nil, "ARTWORK")
        box.icon:SetPoint("TOPLEFT", 1, -1)
        box.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        box.edges = {}
        local specs = {
            { "TOPLEFT", "TOPRIGHT", 0, 0, 0, 0, true, 1 },
            { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 0, 0, 0, true, 1 },
            { "TOPLEFT", "BOTTOMLEFT", 0, -1, 0, 1, false, 1 },
            { "TOPRIGHT", "BOTTOMRIGHT", 0, -1, 0, 1, false, 1 },
        }
        for i, sp in ipairs(specs) do
            local e = box:CreateTexture(nil, "OVERLAY")
            e:SetTexture(UI.SOLID_TEX)
            e:SetPoint(sp[1], box, sp[1], sp[3], sp[4])
            e:SetPoint(sp[2], box, sp[2], sp[5], sp[6])
            if sp[7] then e:SetHeight(sp[8]) else e:SetWidth(sp[8]) end
            box.edges[i] = e
        end
        box:Hide()
        row.iconBox = box
        row.text = UI.BookText(row, "OVERLAY", "body", 12)
        row.text:SetJustifyH("LEFT")
        row.text:SetJustifyV("TOP")
        row.text:SetWordWrap(true)
        rows[idx] = row
        return row
    end

    local function Make()
        f = CreateFrame("Frame", "RetoldFigureFrame", UIParent, UI.BACKDROP)
        ns.WatchFrame(f, "figure window")
        f:SetSize(330, 520)
        f:SetPoint("CENTER", UIParent, "CENTER", 260, 10)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetFrameLevel(60)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        UI.ApplyStoryTomeLook(f)
        if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldFigureFrame") end
        -- (0.8.3: the game's type, as the Journal writes a name)
        title = UI.BookText(f, "OVERLAY", "label", 16)
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetPoint("RIGHT", -36, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        local x = UI.CloseButton(f)
        x:SetPoint("TOPRIGHT", -8, -8)
        x.tipAnchor = "ANCHOR_BOTTOMLEFT"
        x:SetScript("OnClick", function() f:Hide() end)

        -- the figure, on the scenes' misty backdrop
        stage = CreateFrame("Frame", nil, f, UI.BACKDROP)
        stage:SetPoint("TOPLEFT", 12, -38)
        stage:SetPoint("TOPRIGHT", -12, -38)
        stage:SetHeight(STAGE_H)
        -- (1.4.0) the stage keeps dark glass under the 3D figure (buttons on it
        -- keep their brass), but warm: walnut leather, a brass edge
        UI.Skin(stage, "stage", { bg = { 0.16, 0.10, 0.05, 1 }, edge = { 0.62, 0.46, 0.18, 0.95 } })
        if stage.SetClipsChildren then pcall(stage.SetClipsChildren, stage, true) end
        local mist = stage:CreateTexture(nil, "BACKGROUND", nil, -6)
        mist:SetPoint("TOPLEFT", 1, -1)
        mist:SetPoint("BOTTOMRIGHT", -1, 1)
        mist:SetTexture(MEDIA .. "Scene\\mist.png")
        mist:SetVertexColor(1.0, 0.88, 0.68, 0.55)
        glow = stage:CreateTexture(nil, "BACKGROUND", nil, 2)
        glow:SetTexture(MEDIA .. "Scene\\glow.png")
        glow:SetBlendMode("BLEND")
        glow:SetPoint("CENTER", stage, "CENTER", 0, -6)
        fig = CreateFrame("Frame", nil, stage)
        fig.cardFrame = true
        fig:EnableMouse(false)
        if fig.EnableMouseWheel then pcall(fig.EnableMouseWheel, fig, false) end
        fig:SetSize(FIG_H * FIG_ASPECT, FIG_H)
        fig:SetPoint("BOTTOM", stage, "BOTTOM", 0, 6)
        fig.shadow = fig:CreateTexture(nil, "ARTWORK")
        fig.shadow:SetAllPoints(fig)
        fig.shadow:SetTexCoord(TEX_L, TEX_R, 0, 1)
        local okB, bm = pcall(CreateFrame, "PlayerModel", nil, stage)
        bossModel = okB and bm or nil
        if bossModel then
            bossModel:SetPoint("TOPLEFT", 4, -30)
            bossModel:SetPoint("BOTTOMRIGHT", -4, 4)
            bossModel:EnableMouse(false)
            if bossModel.EnableMouseWheel then pcall(bossModel.EnableMouseWheel, bossModel, false) end
            if bossModel.SetMouseClickEnabled then pcall(bossModel.SetMouseClickEnabled, bossModel, false) end
            if bossModel.SetMouseMotionEnabled then pcall(bossModel.SetMouseMotionEnabled, bossModel, false) end
        end
        skull = stage:CreateTexture(nil, "ARTWORK", nil, 1)
        skull:SetSize(80, 80)
        skull:SetPoint("CENTER", stage, "CENTER", 0, 10)
        skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        -- left-drag to rotate, scroll-wheel to zoom, right-drag to pan
        stage:EnableMouse(true)
        stage:EnableMouseWheel(true)
        stage:SetScript("OnMouseDown", function(self, button)
            if button == "LeftButton" then
                self.dragMode, self.dragBtn = "rotate", "LeftButton"
                self.dragX = GetCursorPosition()
                self.yaw0 = self.yaw or 0
            elseif button == "RightButton" then
                self.dragMode, self.dragBtn = "pan", "RightButton"
                self.dragX, self.dragY = GetCursorPosition()
                self.panX0, self.panZ0 = self.panX or 0, self.panZ or 0
            end
        end)
        stage:SetScript("OnMouseUp", function(self, button)
            if self.dragBtn == button then self.dragMode, self.dragBtn = nil, nil end
        end)
        stage:SetScript("OnHide", function(self) self.dragMode, self.dragBtn = nil, nil end)
        stage:SetScript("OnUpdate", function(self)
            if not self.dragMode then return end
            if IsMouseButtonDown and not IsMouseButtonDown(self.dragBtn) then
                self.dragMode, self.dragBtn = nil, nil
                return
            end
            local cx, cy = GetCursorPosition()
            local sc = self:GetEffectiveScale() or 1
            if sc <= 0 then sc = 1 end
            if self.dragMode == "rotate" then
                self.yaw = self.yaw0 + ((cx - self.dragX) / sc) * 0.015
                fig.camYaw = self.yaw
                if fig.model and fig.model.actor and fig.model:IsShown() then pcall(fig.model.actor.SetYaw, fig.model.actor, self.yaw) end
                if bossModel and bossModel:IsShown() then pcall(bossModel.SetFacing, bossModel, -0.5 + self.yaw) end
            elseif self.dragMode == "pan" then
                local z = self.zoom or ZOOM_START
                local k = 0.008 / math.max(0.5, z)
                self.panX = math.max(-1.5, math.min(1.5, self.panX0 - ((cx - self.dragX) / sc) * k))
                self.panZ = math.max(-1.5, math.min(1.5, self.panZ0 - ((cy - self.dragY) / sc) * k))
                ApplyZoom()
            end
        end)
        f.stage = stage
        stage:SetScript("OnMouseWheel", function(_, delta) Zoom(delta * 0.15) end)
        local zIn = UI.CreateSleekButton(stage, 22, 20, "+", "gold")
        zIn:SetPoint("TOPRIGHT", -6, -6)
        zIn:SetFrameLevel(stage:GetFrameLevel() + 10)
        zIn.tipAnchor = "ANCHOR_BOTTOMLEFT"
        zIn.tipTitle, zIn.tipText = "|cffffd100Zoom in|r", "Or the mouse wheel over the picture."
        zIn:SetScript("OnClick", function() Zoom(0.25) end)
        local zOut = UI.CreateSleekButton(stage, 22, 20, "-", "gold")
        zOut:SetPoint("RIGHT", zIn, "LEFT", -4, 0)
        zOut:SetFrameLevel(stage:GetFrameLevel() + 10)
        zOut.tipAnchor = "ANCHOR_BOTTOMLEFT"
        zOut.tipTitle, zOut.tipText = "|cffffd100Zoom out|r", zIn.tipText
        zOut:SetScript("OnClick", function() Zoom(-0.25) end)
        local hint = UI.BookText(stage, "OVERLAY", "body", 12)
        -- (1.0.1, the author 5 Dec: at the foot it ran over the figure's legs;
        -- the top left corner is clear, the figure sits cleanly below it)
        hint:SetPoint("TOPLEFT", 8, -8)
        hint:SetPoint("RIGHT", zOut, "LEFT", -6, 0)
        hint:SetJustifyH("LEFT")
        hint:SetJustifyV("TOP")
        hint:SetWordWrap(false)
        hint:SetShadowOffset(1, -1)
        f.hint = hint

        info = UI.BookText(f, "OVERLAY", "body", 12)
        info:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 2, -8)
        info:SetWidth(TEXT_W)
        info:SetJustifyH("LEFT")
        content = CreateFrame("Frame", nil, f)
        content:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -8)
        content:SetWidth(TEXT_W)
        content:SetHeight(1)
        f.rows = rows
        -- (1.0.1) the way to a companion's page in the Companions book
        page = UI.CreateSleekButton(f, 190, 22, "Their page in Companions", "gold")
        page:SetPoint("BOTTOM", 0, 12)
        page:Hide()
        f:SetScript("OnHide", function()
            local done = f.onHide
            f.onHide = nil
            if done then pcall(done) end
            if fig.model then ClearSlotModel(fig) end
            if bossModel then pcall(bossModel.ClearModel, bossModel) end
        end)
        f:Hide()
    end

    -- (1.4.0) PROOF of what the game shows: the window's skin, the stage's
    -- colour, the faces and sizes of its words, what is drawn on the stage
    local function Base(path)
        return tostring(path or "none"):match("([^\\/]+)$") or tostring(path)
    end
    local function Proof(isBoss, opts, nRows)
        local ok, err = pcall(function()
            local function Word(fs)
                if not (fs and fs.GetFont) then return "none" end
                local face, size = fs:GetFont()
                return Base(face) .. " " .. string.format("%.1f", tonumber(size) or 0)
            end
            local sr, sg, sb = 0, 0, 0
            if stage.GetBackdropColor then sr, sg, sb = stage:GetBackdropColor() end
            local er, eg, eb = 0, 0, 0
            if stage.GetBackdropBorderColor then er, eg, eb = stage:GetBackdropBorderColor() end
            local row1 = rows[1] and rows[1]:IsShown() and rows[1].text or nil
            sr, sg, sb, er, eg, eb = tonumber(sr) or 0, tonumber(sg) or 0, tonumber(sb) or 0, tonumber(er) or 0, tonumber(eg) or 0, tonumber(eb) or 0
            local line = string.format(
                "figure window look: window %s %dx%d %s, stage %s %.2f/%.2f/%.2f edge %.2f/%.2f/%.2f %dx%d, title [%s], body [%s], first row [%s], %s, %d rows, %s, %s",
                tostring(f.rpcSkin), math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5),
                f:IsShown() and "shown" or "hidden", tostring(stage.rpcSkin), sr, sg, sb,
                er, eg, eb, math.floor(stage:GetWidth() + 0.5), math.floor(stage:GetHeight() + 0.5),
                Word(title), Word(info), Word(row1),
                isBoss and ((bossModel and bossModel:IsShown()) and "boss model" or "skull") or
                    ((fig.model and fig.model:IsShown()) and "3D figure" or (fig.shadow:IsShown() and "ink figure" or "no figure")),
                nRows or 0, opts.compact and "compact" or "full",
                (page:IsShown() and "page button" or "no page button"))
            ns.Debug("ui", line)
            if ns.SelfCheckNote then ns.SelfCheckNote("figure window look", line) end
        end)
        if not ok then ns.Debug("error", "figure window proof: " .. tostring(err)) end
    end

    function UI.HideFigure() if f then f:Hide() end end
    function UI.FigureFrame() return f end

    function UI.OpenFigure(st, p, isYou, isBoss, opts)
        if type(st) ~= "table" or type(p) ~= "table" or not p.name then return end
        if not f then Make() end
        opts = type(opts) == "table" and opts or {}
        -- (the last opener's farewell runs if another opens it now)
        local prev = f.onHide
        f.onHide = nil
        if prev and prev ~= opts.onHide then pcall(prev) end
        f.onHide = opts.onHide
        local stageH = opts.compact and STAGE_SMALL or STAGE_H
        stage:SetHeight(stageH)
        for _, r in ipairs(rows) do r:Hide() end
        local nRows, y = 0, 0
        local function AddSpace(px) y = y + (px or 6) end
        local function AddText(txt)
            nRows = nRows + 1
            local row = GetRow(nRows)
            row.iconBox:Hide()
            row.text:ClearAllPoints()
            row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
            row.text:SetWidth(TEXT_W)
            row.text:SetText(txt)
            local rh = math.max(14, math.ceil(row.text:GetStringHeight() or 14))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            row:SetSize(TEXT_W, rh)
            row:Show()
            y = y + rh + 4
        end
        local function AddItem(it, extra)
            nRows = nRows + 1
            local row = GetRow(nRows)
            local q = tonumber(it.q) or 1
            local hex = ns.QUALITY_HEX[q] or "ffffff"
            if it.icon then
                local box = row.iconBox
                box.icon:SetTexture(tostring(it.icon))
                local r, g, b = RgbFromHex(hex)
                local a = q >= 2 and 1 or 0.75
                if q < 2 then r, g, b = 0.36, 0.23, 0.10 end
                for _, e in ipairs(box.edges) do
                    e:SetVertexColor(r, g, b, a)
                    e:Show()
                end
                box:Show()
                row.text:ClearAllPoints()
                row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 22, -1)
                row.text:SetWidth(TEXT_W - 22)
            else
                row.iconBox:Hide()
                row.text:ClearAllPoints()
                row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
                row.text:SetWidth(TEXT_W)
            end
            row.text:SetText("|cff" .. hex .. tostring(it.name) .. "|r" .. (extra and extra ~= "" and (" |cff7a6244" .. extra .. "|r") or ""))
            local rh = math.max(it.icon and 16 or 14, math.ceil(row.text:GetStringHeight() or 14) + (it.icon and 2 or 0))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            row:SetSize(TEXT_W, rh)
            row:Show()
            y = y + rh + 4
        end
        local function List(list, extraOf)
            for i, it in ipairs(list) do
                if i > MAX_ITEMS then
                    AddText("|cff7a6244and " .. (#list - MAX_ITEMS) .. " more|r")
                    break
                end
                AddItem(it, extraOf(it))
            end
        end
        local about = type(opts.about) == "table" and opts.about or nil
        if about and type(about.lines) == "table" and #about.lines > 0 then
            if about.head then AddText("|cffffd100" .. about.head .. "|r") end
            for _, l in ipairs(about.lines) do AddText("|cffd7c4a3" .. tostring(l) .. "|r") end
            AddSpace(6)
        end
        page:SetShown(opts.companion ~= nil and UI.OpenCompanion ~= nil)
        page:SetScript("OnClick", function()
            f:Hide()
            if opts.onPage then pcall(opts.onPage) end
            if UI.ShowCompanion then return UI.ShowCompanion(opts.companion, "figure window") end
            if UI.ShowSection then UI.ShowSection("PLAYERS") end
            UI.OpenCompanion(opts.companion)
        end)
        local items = ns.MemberItems(st, p.name, isBoss)
        stage.yaw, stage.zoom, stage.panX, stage.panZ = 0, ZOOM_START, 0, 0
        fig.camYaw, fig.camPanX, fig.camPanZ = 0, 0, 0
        local figH = math.max(100, math.min(FIG_H, stageH - 28))
        stage.figH = figH
        if fig.model then ClearSlotModel(fig) end
        fig.shadow:Hide()
        skull:Hide()
        if bossModel then bossModel:Hide() end
        if isBoss then
            title:SetText("|cffdc143c" .. tostring(p.name) .. "|r")
            glow:SetVertexColor(0.86, 0.08, 0.24, 0.9)
            glow:SetSize(300, 260)
            local shown = bossModel and SetBossModel(bossModel, st, p.name)
            if shown then bossModel:Show() else skull:Show() end
            f.hint:SetText(shown and "|cffe8d9b8Drag to turn, scroll to zoom|r" or "")
            info:SetText(shown and "|cffd7c4a3Boss|r" or ("|cffd7c4a3Boss.|r |cff7a6244" .. BOSS_UNKNOWN .. "|r"))
            AddText("|cffffd100Dropped|r")
            if #items.won > 0 then
                List(items.won, function(it) return it.from and it.from ~= "" and ("to " .. it.from) or nil end)
            else
                AddText("|cff7a6244No notable loot was recorded from it.|r")
            end
        else
            local rgb = ClassRGB(p)
            title:SetText("|cff" .. Hex(rgb) .. tostring(p.name) .. "|r")
            glow:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.85)
            glow:SetSize(260, 280)
            local unit = isYou and "player" or NearUnit(p.name, true)
            local key = tostring((ns.ShadowTexture(p.race, p.sex))):match("([%w_]+)%.png$")
            fig.fitTop = SHADOW_TOP[key or ""] or SHADOW_TOP.unknown
            fig.camZoom = ZOOM_START
            local real = unit and ShowReal(fig, unit, (isYou and st.gear) or (not isYou and p.gear) or nil)
            local stand = not real and not isBoss and ShowStandIn(fig, p)
            fig:SetSize(figH * FIG_ASPECT, figH)
            fig:ClearAllPoints()
            fig:SetPoint("BOTTOM", stage, "BOTTOM", 0, 4)
            if real or stand then
                FitModel(fig, fig:GetWidth(), fig:GetHeight())
                f.hint:SetText("|cffe8d9b8" .. (stand and "A likeness. " or "") .. "Drag to turn, scroll to zoom|r")
            else
                local tex, unknown = ns.ShadowTexture(p.race, p.sex)
                fig.shadow:SetTexture(tex)
                F.InkFigure(fig.shadow, unknown)
                fig.shadow:Show()
                f.hint:SetText(unknown and "|cffe8d9b8Race not recorded yet|r" or "|cffe8d9b8Shown as they are only when near you|r")
            end
            local looks = ns.LooksText(p)
            local who = {}
            if p.level and p.level ~= "" then table.insert(who, "Level " .. p.level) end
            if looks ~= "" then table.insert(who, looks) end
            if p.class and p.class ~= "" then table.insert(who, p.class) end
            info:SetText("|cffd7c4a3" .. (#who > 0 and table.concat(who, " ") or "Adventurer") .. "|r"
                .. (p.pet and ("\n|cff80cbc4with " .. tostring(p.pet) .. "|r") or ""))
            if not opts.compact then
                AddText("|cffffd100Wore on this run|r")
                if #items.worn > 0 then List(items.worn, function() return nil end)
                elseif isYou then AddText("|cff7a6244Not recorded for this run.|r")
                elseif ns.Get("partyGear") then
                    AddText("|cff7a6244Not recorded: they were never in Inspect range out of combat on this run (or it was recorded before 0.6.4).|r")
                else
                    AddText("|cff7a6244Not recorded: Record party gear is off (Options > Recording).|r")
                end
                AddSpace(6)
            end
            if #items.won > 0 or not opts.compact then
                AddText("|cffffd100Won on this run|r")
                if #items.won > 0 then List(items.won, function(it) return it.from end)
                else AddText("|cff7a6244No notable loot recorded.|r") end
            end
        end
        ApplyZoom()
        content:SetHeight(math.max(1, y))
        -- a line count backs up the measured heights (a FontString can
        -- report 0 before its first layout)
        local infoH = math.max(info:GetStringHeight() or 0, 16)
        local bodyH = math.max(y, (nRows + 1) * 16)
        local h = 38 + stageH + 8 + infoH + 8 + bodyH + 18 + (page:IsShown() and 30 or 0)
        f:SetHeight(math.max(opts.compact and 300 or 360, math.min(760, math.ceil(h))))
        if opts.beside then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", opts.beside, "TOPRIGHT", 8, 0)
        end
        f:Show()
        f:Raise()
        Proof(isBoss, opts, nRows)
    end
end
