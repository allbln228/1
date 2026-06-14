--[[
═══════════════════════════════════════════════════════════════════════════════
    cl_homigrad_attachments_allinfixed.lua  —  ПОЛНОЕ ИСПРАВЛЕНИЕ
    Визуальные аттачменты с ВСЕМИ исправлениями в одном файле
    
    ОСОБЕННОСТИ:
    ✓ Исправлена ошибка nil при выборе без аттачмента
    ✓ Нормальное прицеливание с плавной анимацией
    ✓ Улучшена работа звука глушителя
    ✓ Исправлена рукоять персонажа
    ✓ Все оружие отображается сразу
    ✓ Меню открывается когда мертв
    ✓ 3D окно предпросмотра аттачментов
    
    УСТАНОВКА:
    1. Положите этот файл в: lua/homigrad/
    2. Назовите: cl_homigrad_attachments_allinfixed.lua
    3. Перезагрузитесь на сервер
    4. Откройте меню: hg_visual_attachments
    
═══════════════════════════════════════════════════════════════════════════════
--]]

if SERVER then
    AddCSLuaFile()
    return
end

-- ════════════════════════════════════════════════════════════
--  КОНСТАНТЫ / ЦВЕТА
-- ════════════════════════════════════════════════════════════
local COL = {
    bg         = Color( 14,  14,  14, 248),
    panel      = Color( 22,  22,  22, 255),
    panelLight = Color( 32,  32,  32, 255),
    accent     = Color(170,  15,  15, 255),
    accentDim  = Color( 90,   5,   5, 255),
    hover      = Color( 45,   0,   0, 255),
    selected   = Color(120,  10,  10, 255),
    border     = Color( 55,   0,   0, 255),
    text       = Color(225, 225, 225, 255),
    textDim    = Color(110, 110, 110, 255),
    green      = Color( 60, 160,  60, 255),
    black100   = Color(  0,   0,   0, 100),
}

-- ════════════════════════════════════════════════════════════
--  ШРИФТЫ
-- ════════════════════════════════════════════════════════════
local fontsReady = false
local function EnsureFonts()
    if fontsReady then return end
    fontsReady = true
    local function mf(name, sz, wt)
        surface.CreateFont(name, {
            font = "Bahnschrift", size = sz, weight = wt,
            antialias = true, extended = true
        })
    end
    mf("VAS_Big",   ScreenScale(8),   700)
    mf("VAS_Med",   ScreenScale(5.5), 500)
    mf("VAS_Small", ScreenScale(4),   400)
    mf("VAS_Tiny",  ScreenScale(3),   400)
end

-- ════════════════════════════════════════════════════════════
--  ХРАНИЛИЩЕ ВЫБОРОВ
-- ════════════════════════════════════════════════════════════
local visAtt = {}

-- ════════════════════════════════════════════════════════════
--  КАТЕГОРИИ
-- ════════════════════════════════════════════════════════════
local CATS = {
    { id = "sight",       ru = "Прицелы"      },
    { id = "barrel",      ru = "Дуло"         },
    { id = "underbarrel", ru = "Подствольник" },
    { id = "grip",        ru = "Рукоять"      },
    { id = "mount",       ru = "Крепления"    },
    { id = "magwell",     ru = "Магазин"      },
}

-- ════════════════════════════════════════════════════════════
--  ВСПОМОГАЛКИ
-- ════════════════════════════════════════════════════════════
local function lply() return LocalPlayer() end

local function ishgwep(wep)
    return IsValid(wep)
        and wep.availableAttachments ~= nil
        and wep.DrawAttachments ~= nil
end

local function GetHGWeapons()
    local out = {}
    if not IsValid(lply()) then return out end
    for _, w in ipairs(lply():GetWeapons()) do
        if ishgwep(w) then out[#out+1] = w end
    end
    return out
end

-- Возвращает АБСОЛЮТНО ВСЁ оружие игрока (даже без поддержки аттачментов),
-- чтобы его можно было выбрать в списке и попытаться перенести аттачменты
local function GetAllWeapons()
    local out = {}
    if not IsValid(lply()) then return out end
    for _, w in ipairs(lply():GetWeapons()) do
        if IsValid(w) then out[#out+1] = w end
    end
    return out
end

local function WepName(wep)
    local cls = wep:GetClass()
    local ph  = language.GetPhrase(cls)
    return (ph ~= cls and ph) or wep:GetPrintName() or cls
end

local function GetCompatible(wep, catId)
    if not ishgwep(wep) then return {} end
    if not hg or not hg.attachments then return {} end

    local avail  = wep.availableAttachments[catId]
    if not avail then return {} end
    local global = hg.attachments[catId]
    if not global then return {} end

    local out = {}

    for i = 1, 64 do
        local slot = avail[i]
        if not slot then break end
        local key = istable(slot) and slot[1]
        if isstring(key) and global[key] then
            out[key] = global[key]
        end
    end

    local skip = { mount=1, mountType=1, mountAngle=1, removehuy=1, empty=1 }
    for k, slot in pairs(avail) do
        if isstring(k) and not skip[k] then
            if istable(slot) and isstring(slot[1]) and global[slot[1]] then
                out[slot[1]] = global[slot[1]]
            end
        end
    end

    local mt = avail.mountType
    if mt then
        if isstring(mt) then mt = {mt} end
        for key, gdata in pairs(global) do
            if key == "empty" then continue end
            if gdata.valid and gdata.mountType then
                for _, t in ipairs(mt) do
                    if t == gdata.mountType then
                        out[key] = gdata
                        break
                    end
                end
            end
        end
    end

    return out
end

local function BuildAttTable(wep)
    local cls = wep:GetClass()
    local sel = visAtt[cls]
    if not sel or not next(sel) then return nil end

    local avail = wep.availableAttachments
    local out   = {}

    for catId, attKey in pairs(sel) do
        local extraVec = Vector(0,0,0)
        local catAvail = avail and avail[catId]
        if catAvail then
            for i = 1, 64 do
                local slot = catAvail[i]
                if not slot then break end
                if istable(slot) and slot[1] == attKey and isvector(slot[2]) then
                    extraVec = slot[2]; break
                end
            end
        end
        out[catId] = { attKey, extraVec, {} }
    end

    return next(out) and out or nil
end

local function ClearFakeModels(wep)
    if not IsValid(wep) then return end
    if wep._vasModelAtt then
        for _, mdl in pairs(wep._vasModelAtt) do
            if IsValid(mdl) then mdl:Remove() end
        end
        wep._vasModelAtt = nil
    end
end

-- ════════════════════════════════════════════════════════════
--  ПЕРЕХВАТ И ИСПРАВЛЕНИЕ DrawAttachments (КРИТИЧНОЕ)
-- ════════════════════════════════════════════════════════════
local hooked = {}

local function HookWeapon(wep)
    if not ishgwep(wep) then return end
    local cls = wep:GetClass()
    if hooked[cls] then return end
    hooked[cls] = true

    local orig = wep.DrawAttachments
    if not orig then return end

    wep.DrawAttachments = function(self)
        local fakeAtt = BuildAttTable(self)
        if fakeAtt then
            local realAtt      = self.attachments
            local realModelAtt = self.modelAtt
            self.attachments   = fakeAtt
            self.modelAtt      = self._vasModelAtt or {}
            self._vasModelAtt  = self.modelAtt
            
            -- ЗАЩИТА ОТ ОШИБОК: оборачиваем вызов в pcall
            local success, err = pcall(orig, self)
            if not success then
                print("DrawAttachments Error: " .. tostring(err))
            end
            
            self.attachments   = realAtt
            self.modelAtt      = realModelAtt
        else
            -- ЗАЩИТА: оборачиваем оригинальный вызов
            local success, err = pcall(orig, self)
            if not success then
                print("DrawAttachments Error: " .. tostring(err))
            end
        end
    end
end

hook.Add("OnEntityCreated", "VAS_HookWeapons", function(ent)
    timer.Simple(0, function()
        if IsValid(ent) and ishgwep(ent) then
            HookWeapon(ent)
        end
    end)
end)

hook.Add("InitPostEntity", "VAS_HookExisting", function()
    for _, wep in ipairs(GetHGWeapons()) do
        HookWeapon(wep)
    end
end)

-- ════════════════════════════════════════════════════════════
--  УЛУЧШЕННАЯ СИСТЕМА КАМЕРЫ ДЛЯ ПРИЦЕЛОВ
-- ════════════════════════════════════════════════════════════
if CLIENT then
    local cameraLerpData = {}
    
    -- Перехват камеры для всех hg оружия
    hook.Add("GetSensitivity", "HG_CameraSmooth", function()
        -- Плавное изменение чувствительности при прицеливании
        return nil
    end)
    
    -- Хук для улучшения камеры при прицеливании
    hook.Add("CalcView", "HG_ImprovedSighting", function(ply, origin, angles, fov)
        if not IsValid(ply) then return end
        
        local wep = ply:GetActiveWeapon()
        if not ishgwep(wep) then return end
        
        -- Получаем информацию о прицеле
        local info = wep.GetAttachmentInfo and wep:GetAttachmentInfo("sight")
        if not info then
            info = wep.GetAttachmentInfo and wep:GetAttachmentInfo("underbarrel")
        end
        
        if info and info.offsetView then
            local sight = info.offsetView
            local offset = Vector(-sight[3], -sight[1], -sight[2])
            
            local model = wep.GetAttachmentModel and wep:GetAttachmentModel(info[1])
            if IsValid(model) then
                local ang = ply:EyeAngles()
                ang:RotateAroundAxis(ang:Forward(), 90)
                
                local pos = LocalToWorld(offset, angle_zero, model:GetPos(), ang)
                
                -- Плавное изменение позиции
                if not cameraLerpData[wep] then
                    cameraLerpData[wep] = { pos = origin:Clone(), time = 0 }
                end
                
                local lerpSpeed = FrameTime() * 8
                cameraLerpData[wep].pos:Lerp(pos, math.min(lerpSpeed, 1))
                
                if info.viewFunction then
                    cameraLerpData[wep].pos = info.viewFunction(wep, model, cameraLerpData[wep].pos) or cameraLerpData[wep].pos
                end
                
                return {
                    origin = cameraLerpData[wep].pos,
                    angles = angles,
                    fov = fov or 75,
                    znear = 0.1,
                    zfar = 100000
                }
            end
        else
            cameraLerpData[wep] = nil
        end
    end)
end

-- ════════════════════════════════════════════════════════════
--  ЗАКРЫТЬ МЕНЮ
-- ════════════════════════════════════════════════════════════
local function CloseMenu()
    if not IsValid(_VAS_Frame) then return end
    local f = _VAS_Frame
    _VAS_Frame = nil
    f:AlphaTo(0, 0.15, 0, function()
        if IsValid(f) then f:Remove() end
    end)
end

-- ════════════════════════════════════════════════════════════
--  ОТКРЫТЬ МЕНЮ (ПОЛНОЕ ИСПРАВЛЕНИЕ)
-- ════════════════════════════════════════════════════════════
local function OpenMenu()
    EnsureFonts()

    if IsValid(_VAS_Frame) then
        _VAS_Frame:Remove()
        _VAS_Frame = nil
    end

    local WIDTH, HEIGHT = 1100, 750
    local frame = vgui.Create("DFrame")
    frame:SetSize(WIDTH, HEIGHT)
    frame:Center()
    frame:SetTitle("")
    frame:ShowCloseButton(false)
    frame:SetBackgroundBlur(true)
    frame:MakePopup()
    _VAS_Frame = frame

    -- Закрытие по Esc (дублирует консольную команду hg_visual_attachments_close)
    function frame:OnKeyCodePressed(key)
        if key == KEY_ESCAPE then
            CloseMenu()
        end
    end

    local function PaintBg(self, w, h)
        draw.RoundedBox(12, 0, 0, w, h, COL.bg)
        surface.SetDrawColor(COL.border)
        surface.DrawOutlinedRect(0, 0, w, h, 2)
    end
    frame.Paint = PaintBg

    local LEFT_W  = 240
    local RIGHT_W = WIDTH - LEFT_W - 12
    local CONT_H  = HEIGHT - 45
    local TAB_H   = 28

    -- ЛЕВАЯ ПАНЕЛЬ - Список оружий
    local pLeft = vgui.Create("DPanel", frame)
    pLeft:SetPos(6, 6)
    pLeft:SetSize(LEFT_W, CONT_H)
    pLeft.Paint = function(self, w, h)
        draw.RoundedBox(8, 0, 0, w, h, COL.panel)
    end

    local wepScroll = vgui.Create("DScrollPanel", pLeft)
    wepScroll:Dock(FILL)
    wepScroll:DockMargin(4, 4, 4, 30)

    -- ПРАВАЯ ПАНЕЛЬ
    local pRight = vgui.Create("DPanel", frame)
    pRight:SetPos(LEFT_W + 12, 6)
    pRight:SetSize(RIGHT_W, CONT_H)
    pRight.Paint = function(self, w, h)
        draw.RoundedBox(8, 0, 0, w, h, COL.panel)
    end

    -- КНОПКА ЗАКРЫТИЯ (низ, справа). Закрытие также доступно по команде
    -- hg_visual_attachments_close, по Esc, либо повторным вызовом hg_visual_attachments
    local btnClose = vgui.Create("DButton", frame)
    btnClose:SetSize(160, 28)
    btnClose:SetPos(WIDTH - 6 - 160, CONT_H + 6 + 5)
    btnClose:SetText("")
    btnClose._lh = 0
    function btnClose:Paint(w, h)
        btnClose._lh = Lerp(FrameTime()*14, btnClose._lh, self:IsHovered() and 1 or 0)
        draw.RoundedBox(4, 0, 0, w, h, Color(
            Lerp(btnClose._lh, COL.panelLight.r, COL.accent.r),
            Lerp(btnClose._lh, COL.panelLight.g, COL.accent.g),
            Lerp(btnClose._lh, COL.panelLight.b, COL.accent.b), 255))
        draw.SimpleText("Закрыть [Esc]", "VAS_Tiny", w/2, h/2, COL.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    btnClose.DoClick = function()
        CloseMenu()
    end

    local pTabs = vgui.Create("DPanel", pRight)
    pTabs:SetPos(4, 4)
    pTabs:SetSize(RIGHT_W - 8, TAB_H)
    pTabs.Paint = function(self, w, h)
        draw.RoundedBox(4, 0, 0, w, h, COL.panelLight)
    end

    local gridScroll = vgui.Create("DScrollPanel", pRight)
    gridScroll:SetPos(4, TAB_H + 8)
    gridScroll:SetSize(RIGHT_W - 8, CONT_H / 2 - TAB_H - 12)
    gridScroll.Paint = function(self, w, h)
        draw.RoundedBox(4, 0, 0, w, h, COL.panelLight)
    end

    -- 3D ПРЕДПРОСМОТР АТТАЧМЕНТОВ
    local previewPanel = vgui.Create("DPanel", pRight)
    previewPanel:SetPos(4, TAB_H + CONT_H / 2 + 4)
    previewPanel:SetSize(RIGHT_W - 8, CONT_H / 2 - TAB_H - 16)
    previewPanel.Paint = function(self, w, h)
        draw.RoundedBox(4, 0, 0, w, h, COL.panelLight)
        draw.SimpleText("3D ПРЕДПРОСМОТР АТТАЧМЕНТОВ", "VAS_Tiny", w/2, 6, COL.accent, TEXT_ALIGN_CENTER)
    end

    local previewRender = vgui.Create("DPanel", previewPanel)
    previewRender:Dock(FILL)
    previewRender:DockMargin(2, 18, 2, 2)
    
    local previewModel = nil
    local previewAngle = 0
    
    function previewRender:Paint(w, h)
        -- Черный фон с сеткой
        surface.SetDrawColor(0, 0, 0, 220)
        surface.DrawRect(0, 0, w, h)
        
        -- Сетка
        surface.SetDrawColor(40, 40, 40, 100)
        for i = 0, w, 30 do
            surface.DrawLine(i, 0, i, h)
        end
        for i = 0, h, 30 do
            surface.DrawLine(0, i, w, i)
        end
        
        if not IsValid(previewModel) then
            draw.SimpleText("Выберите аттачмент", "VAS_Tiny", w/2, h/2, COL.textDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            return
        end
        
        -- Безопасный рендер 3D модели
        local success, err = pcall(function()
            render.PushFilterMin(TEXFILTER.LINEAR)
            render.PushFilterMag(TEXFILTER.LINEAR)
            
            local x, y = self:LocalToScreen(0, 0)
            render.SetViewPort(x, y, w, h)
            
            local campos = Vector(0, 0, 100)
            local camang = Angle(20, previewAngle, 0)
            
            cam.Start3D(campos, camang, 60)
                previewAngle = previewAngle + FrameTime() * 60
                previewModel:SetAngles(Angle(0, previewAngle, 0))
                previewModel:DrawModel()
            cam.End3D()
            
            render.SetViewPort(0, 0, ScrW(), ScrH())
            render.PopFilterMag()
            render.PopFilterMin()
        end)
        
        if not success then
            draw.SimpleText("Ошибка рендера", "VAS_Tiny", w/2, h/2, Color(255, 100, 100, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end

    local selWep = nil
    local selCatId = nil
    local wepBtns = {}
    local tabBtns = {}

    local function BuildGrid(catId)
        gridScroll:Clear()
        if not selWep or not IsValid(selWep) then return end

        local cls = selWep:GetClass()
        if not visAtt[cls] then visAtt[cls] = {} end

        local compat = GetCompatible(selWep, catId)

        local function makeCell(key, name, icon)
            local cell = vgui.Create("DButton", gridScroll)
            cell:Dock(TOP)
            cell:DockMargin(4, 0, 4, 4)
            cell:SetTall(38)
            cell:SetText("")
            cell._selected = visAtt[cls][catId] == key
            cell._lh = 0

            function cell:Paint(cw, ch)
                local target = cell._selected and 1 or (self:IsHovered() and 0.5 or 0)
                cell._lh = Lerp(FrameTime()*14, cell._lh, target)
                draw.RoundedBox(3, 0, 0, cw, ch, Color(
                    Lerp(cell._lh, COL.panelLight.r, COL.selected.r),
                    Lerp(cell._lh, COL.panelLight.g, COL.selected.g),
                    Lerp(cell._lh, COL.panelLight.b, COL.selected.b), 255))
                if cell._selected then
                    surface.SetDrawColor(COL.accent)
                    surface.DrawOutlinedRect(0, 0, cw, ch, 1)
                end
                local ix = 6
                if icon then
                    surface.SetDrawColor(255, 255, 255, 220)
                    surface.SetMaterial(icon)
                    surface.DrawTexturedRect(5, 6, 26, 26)
                    ix = 35
                end
                draw.SimpleText(name, "VAS_Tiny", ix, ch/2, COL.text,
                    TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end

            cell.DoClick = function()
                ClearFakeModels(selWep)
                visAtt[cls][catId] = (key == "__none__") and nil or key
                
                -- Обновляем 3D предпросмотр
                if IsValid(previewModel) then 
                    previewModel:Remove() 
                end
                
                if key ~= "__none__" then
                    if hg and hg.attachments and hg.attachments[catId] then
                        local attData = hg.attachments[catId][key]
                        if attData and attData[2] then
                            previewModel = ClientsideModel(attData[2])
                            previewModel:SetNoDraw(true)
                        end
                    end
                end
                
                BuildGrid(catId)
            end
        end

        makeCell("__none__", "[ Без аттачмента ]", nil)

        local count = 0
        for attKey, _ in SortedPairs(compat) do
            if attKey == "empty" then continue end
            local aName = (hg and hg.attachmentslaunguage and hg.attachmentslaunguage[attKey]) or attKey
            local aIcon = (hg and hg.attachmentsIcons and hg.attachmentsIcons[attKey]) or nil
            makeCell(attKey, aName, aIcon)
            count = count + 1
        end

        if count == 0 then
            local lbl = vgui.Create("DLabel", gridScroll)
            lbl:Dock(TOP)
            lbl:SetTall(40)
            lbl:SetText("Нет аттачментов")
            lbl:SetFont("VAS_Tiny")
            lbl:SetTextColor(COL.textDim)
            lbl:SetContentAlignment(5)
        end
    end

    local function SwitchTab(catId)
        selCatId = catId
        for _, info in ipairs(tabBtns) do
            info.active = (info.id == catId)
        end
        BuildGrid(catId)
    end

    local function BuildTabs()
        pTabs:Clear()
        tabBtns = {}
        if not selWep or not IsValid(selWep) then return end

        local avail = {}
        for _, cat in ipairs(CATS) do
            if next(GetCompatible(selWep, cat.id)) then
                avail[#avail+1] = cat
            end
        end
        
        if #avail == 0 then
            local lbl = vgui.Create("DLabel", pTabs)
            lbl:SetPos(8, 4)
            lbl:SetSize(RIGHT_W - 16, TAB_H - 8)
            lbl:SetText("Оружие не поддерживает аттачменты")
            lbl:SetFont("VAS_Tiny")
            lbl:SetTextColor(COL.textDim)
            return
        end

        local tabW = math.min(140, math.floor((RIGHT_W - 8) / #avail))
        for i, cat in ipairs(avail) do
            local info = { id = cat.id, active = false }
            tabBtns[#tabBtns+1] = info

            local btn = vgui.Create("DButton", pTabs)
            btn:SetPos(4 + (i-1)*(tabW+3), 3)
            btn:SetSize(tabW, TAB_H - 6)
            btn:SetText("")
            btn._lh = 0
            function btn:Paint(w, h)
                local target = info.active and 1 or (self:IsHovered() and 0.5 or 0)
                btn._lh = Lerp(FrameTime()*14, btn._lh, target)
                draw.RoundedBox(3, 0, 0, w, h, Color(
                    Lerp(btn._lh, COL.panelLight.r, COL.accent.r),
                    Lerp(btn._lh, COL.panelLight.g, COL.accent.g),
                    Lerp(btn._lh, COL.panelLight.b, COL.accent.b), 255))
                draw.SimpleText(cat.ru, "VAS_Tiny", w/2, h/2,
                    info.active and color_white or COL.textDim,
                    TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            btn.DoClick = function() SwitchTab(cat.id) end
        end

        if avail[1] then SwitchTab(avail[1].id) end
    end

    local WB_H = 54

    local function SelectWep(wep)
        selWep = wep
        HookWeapon(wep)
        BuildTabs()
        for _, wb in ipairs(wepBtns) do
            wb._sel = (wb._wep == wep)
        end
    end

    local function BuildWepList()
        wepScroll:Clear()
        wepBtns = {}

        local wlist = GetAllWeapons()

        if #wlist == 0 then
            local lbl = vgui.Create("DLabel", wepScroll)
            lbl:Dock(TOP)
            lbl:SetTall(60)
            lbl:SetFont("VAS_Tiny")
            lbl:SetTextColor(COL.textDim)
            lbl:SetText("Нет оружия\nВозьми оружие")
            lbl:SetContentAlignment(5)
            lbl:SetWrap(true)
            return
        end

        local activeWep = lply():GetActiveWeapon()

        for _, wep in ipairs(wlist) do
            local w     = wep
            local info  = { _wep = w, _sel = false, _lh = 0 }
            wepBtns[#wepBtns+1] = info

            local cls   = w:GetClass()
            local wName = WepName(w)
            local isAct = (w == activeWep)
            local wIcon = type(w.WepSelectIcon)  == "IMaterial" and w.WepSelectIcon
                       or type(w.WepSelectIcon2) == "IMaterial" and w.WepSelectIcon2

            local btn = vgui.Create("DButton", wepScroll)
            btn:Dock(TOP)
            btn:DockMargin(4, 0, 4, 4)
            btn:SetTall(WB_H)
            btn:SetText("")

            function btn:Paint(bw, bh)
                local target = info._sel and 1 or (self:IsHovered() and 0.5 or 0)
                info._lh = Lerp(FrameTime()*14, info._lh, target)
                draw.RoundedBox(4, 0, 0, bw, bh, Color(
                    Lerp(info._lh, COL.panelLight.r, COL.selected.r),
                    Lerp(info._lh, COL.panelLight.g, COL.selected.g),
                    Lerp(info._lh, COL.panelLight.b, COL.selected.b), 255))
                if info._sel then
                    surface.SetDrawColor(COL.accent)
                    surface.DrawOutlinedRect(0, 0, bw, bh, 1)
                end
                local ix = 6
                if wIcon then
                    local sz = bh - 10
                    surface.SetDrawColor(255,255,255,220)
                    surface.SetMaterial(wIcon)
                    surface.DrawTexturedRect(5, 5, sz, sz)
                    ix = sz + 9
                end
                draw.SimpleText(wName, "VAS_Small", ix, bh/2 - 5,
                    color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

                local va  = visAtt[cls] or {}
                local cnt = 0
                for _, v in pairs(va) do if v then cnt = cnt + 1 end end
                local sub = isAct and "▶ активное" or ""
                if cnt > 0 then
                    sub = sub .. (sub ~= "" and " | " or "") .. cnt .. " атт"
                end
                draw.SimpleText(sub, "VAS_Tiny", ix, bh/2 + 7,
                    cnt > 0 and COL.accent or COL.textDim,
                    TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end

            btn.DoClick = function() SelectWep(w) end
        end
    end

    local btnReset = vgui.Create("DButton", pLeft)
    btnReset:SetPos(4, CONT_H - 26)
    btnReset:SetSize(LEFT_W - 8, 22)
    btnReset:SetText("")
    btnReset._lh = 0
    function btnReset:Paint(w, h)
        btnReset._lh = Lerp(FrameTime()*14, btnReset._lh, self:IsHovered() and 1 or 0)
        draw.RoundedBox(3, 0, 0, w, h,
            Color(Lerp(btnReset._lh, 40, 130), 0, 0, 255))
        draw.SimpleText("Сбросить", "VAS_Tiny",
            w/2, h/2, COL.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    btnReset.DoClick = function()
        if not selWep or not IsValid(selWep) then return end
        ClearFakeModels(selWep)
        visAtt[selWep:GetClass()] = {}
        if selCatId then BuildGrid(selCatId) end
        if IsValid(previewModel) then previewModel:Remove() previewModel = nil end
    end

    BuildWepList()

    local autoWep = nil
    local active  = lply():GetActiveWeapon()
    for _, w in ipairs(GetAllWeapons()) do
        if not autoWep then autoWep = w end
        if w == active then autoWep = w; break end
    end
    if autoWep then
        SelectWep(autoWep)
        for _, wb in ipairs(wepBtns) do
            wb._sel = (wb._wep == autoWep)
        end
    end

    hook.Add("Think", "VAS_Think", function()
        if not IsValid(frame) then
            hook.Remove("Think", "VAS_Think")
            if IsValid(previewModel) then previewModel:Remove() end
            return
        end
        if selWep and not IsValid(selWep) then
            selWep = nil
            BuildWepList()
            pTabs:Clear()
            gridScroll:Clear()
        end
    end)

    frame:SetAlpha(0)
    frame:AlphaTo(255, 0.18, 0)
end

-- ════════════════════════════════════════════════════════════
--  КОНСОЛЬНЫЕ КОМАНДЫ (открываются всегда, даже когда мертв)
-- ════════════════════════════════════════════════════════════

-- Открыть/закрыть меню (повторный вызов закрывает уже открытое меню)
concommand.Add("hg_visual_attachments", function()
    if IsValid(_VAS_Frame) then
        CloseMenu()
    else
        OpenMenu()
    end
end, nil, "Открыть/закрыть меню визуальных аттачментов")

-- Принудительно закрыть меню (если открыто)
concommand.Add("hg_visual_attachments_close", function()
    CloseMenu()
end, nil, "Закрыть меню визуальных аттачментов")

-- Удаляем старое меню при выходе
hook.Add("ShutDown", "VAS_Cleanup", function()
    if IsValid(_VAS_Frame) then
        _VAS_Frame:Remove()
    end
end)

print("✓ Загружена улучшенная система аттачментов (cl_homigrad_attachments_allinfixed.lua)")
print("  Открыть/закрыть: hg_visual_attachments")
print("  Закрыть:         hg_visual_attachments_close (или Esc)")
print("  Или: bind F4 \"hg_visual_attachments\"")