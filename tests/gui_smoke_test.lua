-- Smoke test for the configuration window with a permissive frame mock.
-- It catches Lua errors (nil globals, bad arithmetic, wrong call flow), not
-- layout problems; check those in game.
-- Run from the addon folder: lua50 tests/gui_smoke_test.lua

local passed, failed = 0, 0
local function check(cond, message)
    if cond then
        passed = passed + 1
        print("  PASS  " .. message)
    else
        failed = failed + 1
        print("  FAIL  " .. message)
    end
end

if not string.gfind and string.gmatch then string.gfind = string.gmatch end

local named = {}
local Widget = {}
local function NewWidget(kind, name, parent)
    local w = { kind = kind, name = name, parent = parent, scripts = {}, shown = true, text = "", height = 12 }
    setmetatable(w, Widget)
    if name then named[name] = w; setglobal(name, w) end
    return w
end
-- Fields the mock or the addon store on widgets: missing ones read as nil.
local DATA = { kind = 1, name = 1, parent = 1, scripts = 1, shown = 1, text = 1,
    height = 1, width = 1, checked = 1 }
local function NoOp() end
Widget.__index = function(self, key)
    local explicit = rawget(Widget, key)
    if explicit then return explicit end
    if DATA[key] then return nil end
    -- Capitalized keys are API methods: no-ops. Lowercase keys are fields
    -- the addon sets (row.label, page.rows, ...): nil until set.
    if string.find(key, "^%u") then return NoOp end
    return nil
end
function Widget:SetScript(k, fn) self.scripts[k] = fn end
function Widget:GetScript(k) return self.scripts[k] end
function Widget:Show() self.shown = true end
function Widget:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then this = self; self.scripts.OnHide() end
end
function Widget:IsShown() return self.shown end
function Widget:IsVisible()
    local w = self
    while w do
        if not w.shown then return false end
        w = w.parent
    end
    return true
end
function Widget:SetText(t)
    self.text = t or ""
    if self.kind == "EditBox" and self.scripts.OnTextChanged then
        local old = this; this = self; self.scripts.OnTextChanged(); this = old
    end
end
function Widget:GetText() return self.text end
function Widget:SetChecked(v) self.checked = v and 1 or nil end
function Widget:GetChecked() return self.checked end
function Widget:GetHeight() return self.height end
function Widget:SetHeight(h) self.height = h end
function Widget:GetWidth() return self.width or 100 end
function Widget:SetWidth(w) self.width = w end
function Widget:GetParent() return self.parent end
function Widget:GetName() return self.name end
function Widget:SetTexture() return 1 end
function Widget:CreateTexture() return NewWidget("Texture", nil, self) end
function Widget:CreateFontString() return NewWidget("FontString", nil, self) end
function Widget:Click()
    if self.kind == "CheckButton" then self.checked = (not self.checked) and 1 or nil end
    if self.scripts.OnClick then local old = this; this = self; self.scripts.OnClick(); this = old end
end

function setglobal(k, v) _G[k] = v end
function getglobal(k) return _G[k] end
function CreateFrame(kind, name, parent) return NewWidget(kind, name, parent) end
UIParent = NewWidget("Frame", "UIParent")
GameTooltip = NewWidget("GameTooltip", "GameTooltip")
GameFontNormal, GameFontHighlight = {}, {}
GRAY_FONT_COLOR = { r = 0.5, g = 0.5, b = 0.5 }
UISpecialFrames = {}
StaticPopupDialogs = {}
local popupShown
function StaticPopup_Show(name, a) popupShown = { name = name, arg = a } end
function PlaySound() end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
function GetNumPartyMembers() return 0 end
function GetNumRaidMembers() return 0 end
function UnitName() return "Leader" end

dofile("SurpriseMe-1.12.lua")
dofile("SurpriseMe-1.12-GUI.lua")

SurpriseMeDB = nil
SurpriseMe:OnLoad()

local ok, err = pcall(function() SurpriseMe:SlashCommand("") end)
check(ok, "window opens: " .. tostring(err))
check(SurpriseMeGUI.frame and SurpriseMeGUI.frame:IsShown(), "frame shown")
check(SurpriseMeGUI.currentPage == "general", "general page selected first")
check(named.SurpriseMeConfigEnableControl:GetChecked(), "enable box reflects DB")
check(named.SurpriseMeConfigResponseInput:GetText() == SurpriseMeDB.responseMessage, "response text shown")

-- Uncheck enable via the row
named.SurpriseMeConfigEnableControl:Click()
check(SurpriseMeDB.enabled == false, "enable check box writes DB")

-- Type a response
named.SurpriseMeConfigResponseInput:SetText("hi there")
check(SurpriseMeDB.responseMessage == "hi there", "response edit writes DB")

-- Group and can't-invite options
check(named.SurpriseMeConfigGroupControl:GetChecked() and named.SurpriseMeConfigCantControl:GetChecked(), "new options start ticked")
check(named.SurpriseMeConfigCantInput:GetText() == SurpriseMeDB.cantInviteMessage, "can't-invite text shown")
named.SurpriseMeConfigGroupControl:Click()
check(SurpriseMeDB.onlyInGroup == false, "group box writes DB")
named.SurpriseMeConfigCantControl:Click()
check(SurpriseMeDB.cantInviteResponse == false, "can't-invite box writes DB")
named.SurpriseMeConfigCantInput:SetText("no room")
check(SurpriseMeDB.cantInviteMessage == "no room" and SurpriseMeDB.responseMessage == "hi there", "each message box writes its own text")
SurpriseMeGUI:ResetCurrentPage()
check(SurpriseMeDB.onlyInGroup == true and SurpriseMeDB.cantInviteResponse == true and SurpriseMeDB.cantInviteMessage == SurpriseMe.defaults.cantInviteMessage, "Defaults resets the new options")

-- Go to the exact page and add a keyword from its input
ok, err = pcall(function()
    named.SurpriseMeConfigFrameCategory6:Click()
end)
check(ok, "select exact page: " .. tostring(err))
check(SurpriseMeGUI.currentPage == "exact", "exact page selected")
ok, err = pcall(function()
    local input = named.SurpriseMeConfigexactAddInput
    input:SetText("inv please")
    named.SurpriseMeConfigexactAddButton:Click()
end)
check(ok, "add via button: " .. tostring(err))
check(SurpriseMeDB.exactKeywords["inv please"], "exact keyword added from GUI")
check(named.SurpriseMeConfigexactAddInput:GetText() == "", "input cleared after add")
local page = SurpriseMeGUI.pages.exact
check(page.rows[1] and page.rows[1].shown and page.rows[1].text:GetText() == "inv please", "row shows keyword")
check(string.find(named.SurpriseMeConfigFrameCategory6.text:GetText(), "(1)", 1, true), "category shows count")

-- Test box
named.SurpriseMeConfigTestBox:SetText("INV please")
check(string.find(SurpriseMeGUI.testResult:GetText(), "from Whisper", 1, true), "test box reports the channel")
named.SurpriseMeConfigTestBox:SetText("inv please now")
check(string.find(SurpriseMeGUI.testResult:GetText(), "from Whisper", 1, true), "longer whisper falls through to the default partial 'inv'")
named.SurpriseMeConfigTestBox:SetText("hello")
check(string.find(SurpriseMeGUI.testResult:GetText(), "No invite", 1, true), "test box reports no match")

-- Channel tick boxes
check(named.SurpriseMeConfigexactWhisper1:GetChecked() and not named.SurpriseMeConfigexactGuild1:GetChecked(), "new keyword: only Whisper ticked")
named.SurpriseMeConfigexactGuild1:Click()
check(SurpriseMe:FindMatch("inv please", "guild") == "inv please", "Guild box writes DB")
named.SurpriseMeConfigTestBox:SetText("inv please")
check(string.find(SurpriseMeGUI.testResult:GetText(), "from Whisper, Guild", 1, true), "test box lists both channels")
SurpriseMeGUI:RefreshKeywordList()
check(named.SurpriseMeConfigexactGuild1:GetChecked(), "Guild box survives a refresh")

-- Remove via row button
ok, err = pcall(function() named.SurpriseMeConfigexactRemove1:Click() end)
check(ok, "remove via button: " .. tostring(err))
check(SurpriseMeDB.exactKeywords["inv please"] == nil, "keyword removed")
check(not page.rows[1].shown, "row hidden after removal")

-- Cancel restores the state from when the window opened
SurpriseMe:AddKeyword("zzz", "word")
named.SurpriseMeConfigCancel:Click()
check(not SurpriseMeGUI.frame:IsShown(), "cancel closes")
check(SurpriseMeDB.enabled == true, "cancel restored enabled")
check(SurpriseMeDB.responseMessage == "You have been invited to the group!", "cancel restored response")
check(SurpriseMeDB.wordKeywords.zzz == nil, "cancel removed keyword added while open")

-- Cancel also undoes tick boxes
SurpriseMeGUI:Show()
named.SurpriseMeConfigpartialYell1:Click()
check(SurpriseMe:FindMatch("inv", "yell"), "Yell box ticked")
named.SurpriseMeConfigCancel:Click()
check(not SurpriseMe:FindMatch("inv", "yell"), "cancel unticks Yell again")

-- Okay keeps changes
SurpriseMeGUI:Show()
SurpriseMe:AddKeyword("keep", "word")
named.SurpriseMeConfigOkay:Click()
check(SurpriseMeDB.wordKeywords.keep, "okay keeps changes")

-- Defaults on a keyword page
SurpriseMeGUI:Show()
named.SurpriseMeConfigFrameCategory4:Click()
SurpriseMeDB.keywords = { foo = true }
named.SurpriseMeConfigDefaults:Click()
check(popupShown and popupShown.name == "SURPRISEME_CONFIRM_DEFAULTS" and popupShown.arg == "Partial match", "defaults asks first")
StaticPopupDialogs.SURPRISEME_CONFIRM_DEFAULTS.OnAccept()
check(SurpriseMeDB.keywords.inv and not SurpriseMeDB.keywords.foo, "defaults reset partial list")
check(SurpriseMeDB.wordKeywords.keep, "defaults left other lists alone")

-- Slash toggle while open updates the check box
named.SurpriseMeConfigFrameCategory2:Click()
SurpriseMe:SlashCommand("toggle")
check(named.SurpriseMeConfigEnableControl:GetChecked() == (SurpriseMeDB.enabled and 1 or nil), "toggle refreshes open window")

print("")
print("Passed: " .. passed .. "  Failed: " .. failed)
if failed > 0 then os.exit(1) end
