-- GuildPride: Rückfragen und Eingaben im eigenen Aussehen (statt Blizzards grauem Kasten)
--   ns.Popup(name, text1, text2, data)   zeigt StaticPopupDialogs[name] – gleiche Felder, gleiche Aufrufe
--   ns.PopupHide(name)                   schließt sie wieder (ohne OnCancel)
-- Im Kampf oder wenn schon eine andere Rückfrage offen ist, übernimmt Blizzards Fenster.
-- Escape schließt nur die Rückfrage: Solange sie offen ist, gehört die Taste einem unsichtbaren Knopf.
-- UISpecialFrames ginge hier nicht, denn damit schlösse Escape auch das Gildenfenster oder das Auktionshaus.
local ADDON, ns = ...
local WIDTH, PAD = 420, 24
local dlg

local function ReleaseEscape()
    if not InCombatLockdown() then ClearOverrideBindings(dlg) end
end

-- reason: "clicked" = Knopf, "escape" = Taste
local function Cancel(reason)
    if not (dlg and dlg:IsShown()) then return end
    local info, data = dlg.info, dlg.data
    dlg:Hide()
    if info.OnCancel then info.OnCancel(dlg, data, reason) end
end

local function Accept()
    local info, serial = dlg.info, dlg.serial
    local stay = info.OnAccept and info.OnAccept(dlg, dlg.data)
    if not stay and dlg.serial == serial then dlg:Hide() end
end

local function Build()
    dlg = CreateFrame("Frame", "GuildPrideDialog", UIParent, "BackdropTemplate")
    dlg:SetSize(WIDTH, 160)
    dlg:SetPoint("TOP", 0, -150)
    dlg:SetFrameStrata("FULLSCREEN_DIALOG")
    dlg:SetToplevel(true)
    dlg:SetMovable(true); dlg:EnableMouse(true); dlg:SetClampedToScreen(true)
    dlg:RegisterForDrag("LeftButton")
    dlg:SetScript("OnDragStart", dlg.StartMoving)
    dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
    ns.SkinDialog(dlg)
    dlg.head = dlg:CreateFontString(nil, "OVERLAY", "GPFont_Large")
    dlg.head:SetPoint("TOP", 0, -14); dlg.head:SetText("GuildPride")
    dlg.text = dlg:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    dlg.text:SetPoint("TOP", 0, -40)
    dlg.text:SetWidth(WIDTH - 2 * PAD)
    dlg.text:SetJustifyH("CENTER"); dlg.text:SetSpacing(2)

    local eb = CreateFrame("EditBox", nil, dlg, "InputBoxTemplate")
    eb:SetSize(WIDTH - 4 * PAD, 24); eb:SetPoint("BOTTOM", 0, 52)
    eb:SetAutoFocus(false)
    ns.SkinEditBox(eb)
    eb:SetScript("OnEnterPressed", function(self)
        local fn = dlg.info.EditBoxOnEnterPressed
        if fn then fn(self, dlg.data) else Accept() end
    end)
    eb:SetScript("OnEscapePressed", function() Cancel("escape") end)
    eb:SetScript("OnTextChanged", function(self)
        local fn = dlg.info and dlg.info.EditBoxOnTextChanged
        if fn then fn(self, dlg.data) end
    end)
    dlg.editBox, dlg.EditBox = eb, eb

    dlg.yes = ns.Kit.Button(dlg, "", 130, Accept)
    dlg.no = ns.Kit.Button(dlg, "", 130, function() Cancel("clicked") end)
    dlg.esc = CreateFrame("Button", "GuildPrideDialogEsc", dlg)
    dlg.esc:SetSize(1, 1); dlg.esc:SetPoint("BOTTOMLEFT")
    dlg.esc:RegisterForClicks("AnyUp")
    dlg.esc:SetScript("OnClick", function() Cancel("escape") end)

    dlg:RegisterEvent("PLAYER_REGEN_DISABLED")   -- kommt kurz vor der Kampfsperre
    dlg:SetScript("OnEvent", ReleaseEscape)
    dlg:SetScript("OnHide", function() eb:ClearFocus(); ReleaseEscape() end)
    dlg:Hide()
end

local function Fit(button, text)
    button:SetText(text)
    local fs = button:GetFontString()
    button:SetWidth(math.max(130, (tonumber(fs and fs:GetStringWidth()) or 0) + 30))
end

function ns.Popup(which, text1, text2, data)
    local info = StaticPopupDialogs[which]
    if not info then return end
    if InCombatLockdown() or (dlg and dlg:IsShown() and dlg.which ~= which) then
        return StaticPopup_Show(which, text1, text2, data)
    end
    if not dlg then Build() end
    dlg:Hide()   -- dieselbe Rückfrage noch einmal: frisch aufbauen
    dlg.which, dlg.info, dlg.data, dlg.serial = which, info, data, (dlg.serial or 0) + 1
    dlg.text:SetText(tostring(info.text):format(text1 or "", text2 or ""))
    Fit(dlg.yes, info.button1 or OKAY)
    dlg.yes:ClearAllPoints()
    if info.button2 then
        Fit(dlg.no, info.button2)
        dlg.yes:SetPoint("BOTTOMRIGHT", dlg, "BOTTOM", -6, 16)
        dlg.no:ClearAllPoints(); dlg.no:SetPoint("BOTTOMLEFT", dlg, "BOTTOM", 6, 16)
    else
        dlg.yes:SetPoint("BOTTOM", dlg, "BOTTOM", 0, 16)
    end
    dlg.no:SetShown(info.button2 ~= nil)
    local edit = info.hasEditBox and true or false
    dlg.editBox:SetShown(edit)
    if edit then
        dlg.editBox:SetMaxLetters(info.maxLetters or 0)
        dlg.editBox:SetText("")
    end
    dlg:SetHeight(40 + (tonumber(dlg.text:GetStringHeight()) or 30) + (edit and 40 or 0) + 60)
    dlg:Show()
    SetOverrideBindingClick(dlg, true, "ESCAPE", "GuildPrideDialogEsc")
    if edit then dlg.editBox:SetFocus() end
    if info.OnShow then info.OnShow(dlg, data) end
    return dlg
end

function ns.PopupHide(which)
    if dlg and dlg:IsShown() and dlg.which == which then dlg:Hide() end
    StaticPopup_Hide(which)
end
