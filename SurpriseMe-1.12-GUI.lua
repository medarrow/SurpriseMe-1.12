-- Surprise Me! GUI Module
-- Configuration window laid out like Turtle WoW's Game Options frame:
-- a category list on the left, the selected page on the right, a test box
-- where Game Options has its search box, and Defaults / Okay / Cancel.

SurpriseMeGUI = {}

local FRAME_WIDTH, FRAME_HEIGHT = 648, 520
local ROW_OFFSET = 34          -- spacing of option rows (Game Options: 34)
local ROW_WIDTH = 346          -- width of an option row (Game Options: 346)
local LIST_ROW_HEIGHT = 22     -- spacing of keyword rows
local LIST_WIDTH = 376         -- width of a keyword row
local REMOVE_WIDTH = 62        -- Remove button at the right end of the row
local CHANNEL_WIDTH = 44       -- one tick box column
local CATEGORY_STEP = 23       -- category button height (18) + gap (5)

local NORMAL_R, NORMAL_G, NORMAL_B = 1, 0.82, 0

-- Left-hand categories. Entries without a page are section headers.
local CATEGORIES = {
    { name = "Surprise Me!" },
    { name = "General", page = "general" },
    { name = "Keywords" },
    { name = "Partial match", page = "partial" },
    { name = "Whole word", page = "word" },
    { name = "Exact match", page = "exact" },
}

-- Text for each keyword page.
local MODE_INFO = {
    partial = {
        desc = "Invite when the keyword appears anywhere in the message, even inside another word.",
        example = "\"inv\" matches \"inv pls\", \"can I get an inv?\" and also \"invisible\".",
    },
    word = {
        desc = "Invite when the keyword appears as a whole word (or whole words, for a phrase). Punctuation and case are ignored.",
        example = "\"inv\" matches \"inv pls\" and \"can I get an inv?\" but not \"invisible\".",
    },
    exact = {
        desc = "Invite only when the entire message is the keyword, and nothing else. Case and extra spaces are ignored.",
        example = "\"inv\" matches \"inv\" and \"INV\" but not \"inv pls\" or \"inv?\".",
    },
}

-- Settings saved when the window opens, so Cancel can put them back.
local SNAPSHOT_KEYS = {
    "enabled", "onlyInGroup", "whisperResponse", "responseMessage",
    "cantInviteResponse", "cantInviteMessage", "debugMode",
    "keywords", "wordKeywords", "exactKeywords",
}

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function ShowTooltip(owner, text)
    if not text then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(text, nil, nil, nil, nil, 1)
    GameTooltip:Show()
end

local function CreateCheckBox(name, parent, size)
    local check = CreateFrame("CheckButton", name, parent)
    check:SetWidth(size)
    check:SetHeight(size)
    check:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    check:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    check:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight")
    check:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
    return check
end

local function PlayCheckSound(check)
    if check:GetChecked() then
        PlaySound("igMainMenuOptionCheckBoxOn")
    else
        PlaySound("igMainMenuOptionCheckBoxOff")
    end
end

-- One option row like OptionsCheckButtonTemplateEx: label on the left,
-- check box at the right end of a ROW_WIDTH-wide row.
local function CreateCheckRow(parent, name, label, tooltip, onClick)
    local row = CreateFrame("Frame", name, parent)
    row:SetWidth(ROW_WIDTH)
    row:SetHeight(18)
    row:EnableMouse(true)

    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label:SetWidth(280)
    row.label:SetJustifyH("LEFT")
    row.label:SetText(label)

    local check = CreateCheckBox(name .. "Control", row, 32)
    check:SetPoint("RIGHT", row, "RIGHT", 6, 0)
    row.control = check

    local function Enter()
        ShowTooltip(row, tooltip)
        if row.enabled ~= false then row.label:SetTextColor(1, 1, 1) end
    end
    local function Leave()
        GameTooltip:Hide()
        if row.enabled ~= false then row.label:SetTextColor(NORMAL_R, NORMAL_G, NORMAL_B) end
    end
    row:SetScript("OnEnter", Enter)
    row:SetScript("OnLeave", Leave)
    row:SetScript("OnMouseUp", function()
        if row.enabled ~= false then check:Click() end
    end)
    check:SetScript("OnEnter", Enter)
    check:SetScript("OnLeave", Leave)
    check:SetScript("OnClick", function()
        PlayCheckSound(this)
        onClick(this:GetChecked() and true or false)
    end)

    return row
end

local function SetRowEnabled(row, enabled)
    row.enabled = enabled
    if enabled then
        row.label:SetTextColor(NORMAL_R, NORMAL_G, NORMAL_B)
        if row.control then row.control:Enable() end
    else
        row.label:SetTextColor(GRAY_FONT_COLOR.r, GRAY_FONT_COLOR.g, GRAY_FONT_COLOR.b)
        if row.control then row.control:Disable() end
    end
end

local function CreateInputBox(name, parent, width)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetWidth(width)
    box:SetHeight(20)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", function() this:ClearFocus() end)
    return box
end

local function CreateButton(name, parent, text, width, height, template)
    local button = CreateFrame("Button", name, parent, template or "UIPanelButtonTemplate")
    button:SetWidth(width)
    button:SetHeight(height or 22)
    button:SetText(text)
    return button
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

-- Background art of the Game Options frame. Returns false when the client
-- lacks Turtle WoW's OptionsFrame textures, so the caller can fall back.
local function CreateOptionsArt(frame)
    local path = "Interface\\OptionsFrame\\UI-OptionsFrame-"

    local tl = frame:CreateTexture(nil, "BACKGROUND")
    if not tl:SetTexture(path .. "TopLeft") then
        return false
    end
    tl:SetWidth(256); tl:SetHeight(256)
    tl:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)

    local tr = frame:CreateTexture(nil, "BACKGROUND")
    tr:SetTexture(path .. "TopRight")
    tr:SetWidth(256); tr:SetHeight(256)
    tr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 128, 0)

    local t = frame:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(path .. "Top")
    t:SetHeight(256)
    t:SetPoint("TOPLEFT", tl, "TOPRIGHT", 0, 0)
    t:SetPoint("TOPRIGHT", tr, "TOPLEFT", 0, 0)

    local bl = frame:CreateTexture(nil, "BACKGROUND")
    bl:SetTexture(path .. "BotLeft")
    bl:SetWidth(256); bl:SetHeight(256)
    bl:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 8)

    local br = frame:CreateTexture(nil, "BACKGROUND")
    br:SetTexture(path .. "BotRight")
    br:SetWidth(256); br:SetHeight(256)
    br:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 128, 8)

    local b = frame:CreateTexture(nil, "BACKGROUND")
    b:SetTexture(path .. "Bot")
    b:SetHeight(256)
    b:SetPoint("TOPLEFT", bl, "TOPRIGHT", 0, 0)
    b:SetPoint("TOPRIGHT", br, "TOPLEFT", 0, 0)

    return true
end

-- Plain dialog look for clients without the Game Options art.
local function CreateFallbackArt(frame)
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
    local panelBackdrop = {
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    }
    local list = CreateFrame("Frame", nil, frame)
    list:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -40)
    list:SetPoint("BOTTOMRIGHT", frame, "TOPLEFT", 214, -466)
    list:SetBackdrop(panelBackdrop)
    list:SetBackdropColor(0, 0, 0, 0.5)
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", 216, -40)
    content:SetPoint("BOTTOMRIGHT", frame, "TOPLEFT", 650, -444)
    content:SetBackdrop(panelBackdrop)
    content:SetBackdropColor(0, 0, 0, 0.7)
end

function SurpriseMeGUI:CreateFrame()
    if self.frame then return end

    if not SurpriseMeDB then
        SurpriseMe:Print("Surprise Me! not yet loaded. Please wait a moment and try again.")
        return
    end

    local frame = CreateFrame("Frame", "SurpriseMeConfigFrame", UIParent)
    frame:SetWidth(FRAME_WIDTH)
    frame:SetHeight(FRAME_HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    frame:Hide()
    self.frame = frame

    -- Escape closes the window, keeping changes (same as Okay).
    table.insert(UISpecialFrames, "SurpriseMeConfigFrame")

    self.hasOptionsArt = CreateOptionsArt(frame)
    if not self.hasOptionsArt then
        CreateFallbackArt(frame)
    end

    -- Header with the title; drag it (or the frame) to move the window.
    local header = CreateFrame("Frame", "SurpriseMeConfigFrameHeader", frame)
    header:SetWidth(300)
    header:SetHeight(68)
    header:SetPoint("TOP", frame, "TOP", 0, 12)
    local headerTexture = header:CreateTexture(nil, "ARTWORK")
    headerTexture:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
    headerTexture:SetAllPoints(header)
    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", header, "TOP", 0, -14)
    title:SetText("Surprise Me!")

    local function StartMove() frame:StartMoving() end
    local function StopMove() frame:StopMovingOrSizing() end
    for _, mover in ipairs({ frame, header }) do
        mover:EnableMouse(true)
        mover:RegisterForDrag("LeftButton")
        mover:SetScript("OnDragStart", StartMove)
        mover:SetScript("OnDragStop", StopMove)
    end

    self:CreateCategoryList()
    self:CreateContent()
    self:CreateGeneralPage()
    for _, mode in ipairs(SurpriseMe.MATCH_MODES) do
        self:CreateKeywordPage(mode.key)
    end
    self:CreateBottomBar()

    frame:SetScript("OnHide", function()
        SurpriseMeGUI.snapshot = nil
    end)

    self:SelectPage("general")
end

---------------------------------------------------------------------------
-- Category list (left)
---------------------------------------------------------------------------

function SurpriseMeGUI:CreateCategoryList()
    local list = CreateFrame("Frame", "SurpriseMeConfigFrameCategoryList", self.frame)
    list:SetWidth(198)
    list:SetHeight(428)
    list:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 22, -40)
    self.categoryList = list

    -- Marks the selected category (Game Options uses the same texture).
    local selected = list:CreateTexture(nil, "ARTWORK")
    selected:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
    selected:SetBlendMode("ADD")
    selected:SetVertexColor(1.0, 0.8, 0.0)
    selected:SetWidth(180)
    selected:SetHeight(18)
    selected:Hide()
    self.categoryHighlight = selected

    self.categoryButtons = {}
    for i, category in ipairs(CATEGORIES) do
        local button = CreateFrame("Button", "SurpriseMeConfigFrameCategory" .. i, list)
        button:SetWidth(172)
        button:SetHeight(18)
        button:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -4 - (i - 1) * CATEGORY_STEP)

        local text = button:CreateFontString(nil, "OVERLAY")
        text:SetWidth(158)
        text:SetHeight(18)
        text:SetJustifyH("LEFT")
        button.text = text

        if category.page then
            text:SetFontObject(GameFontHighlight)
            text:SetPoint("LEFT", button, "LEFT", 24, 0)
            button.page = category.page

            local hover = button:CreateTexture(nil, "HIGHLIGHT")
            hover:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
            hover:SetBlendMode("ADD")
            hover:SetVertexColor(1.0, 0.8, 0.0)
            hover:SetWidth(180)
            hover:SetHeight(18)
            hover:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 0)

            button:SetScript("OnClick", function()
                PlaySound("igMainMenuOptionCheckBoxOff")
                SurpriseMeGUI:SelectPage(this.page)
            end)
        else
            text:SetFontObject(GameFontNormal)
            text:SetPoint("LEFT", button, "LEFT", 12, 0)
            button:EnableMouse(false)

            local bar = button:CreateTexture(nil, "BACKGROUND")
            bar:SetTexture("Interface\\BattlefieldFrame\\UI-Battlefield-Bar")
            bar:SetWidth(314)
            bar:SetHeight(52)
            bar:SetPoint("TOPLEFT", button, "TOPLEFT", -10, 4)
        end

        text:SetText(category.name)
        button.baseName = category.name
        self.categoryButtons[i] = button
    end
end

-- Category names show how many keywords each match type has.
function SurpriseMeGUI:UpdateCategoryNames()
    for _, button in ipairs(self.categoryButtons) do
        if button.page and SurpriseMe:GetMode(button.page) then
            local count = table.getn(SurpriseMe:GetSortedKeywords(button.page))
            button.text:SetText(button.baseName .. "  |cff808080(" .. count .. ")|r")
        end
    end
end

---------------------------------------------------------------------------
-- Content area (right)
---------------------------------------------------------------------------

function SurpriseMeGUI:CreateContent()
    -- Same rectangle as Game Options' content pane.
    local content = CreateFrame("Frame", "SurpriseMeConfigFrameContent", self.frame)
    content:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 216, -72)
    content:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -22, 48)
    self.content = content

    local scroll = CreateFrame("ScrollFrame", "SurpriseMeConfigFrameScroll", content, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 28)
    scroll:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -3, 30)
    self.scroll = scroll

    local child = CreateFrame("Frame", "SurpriseMeConfigFrameScrollChild", scroll)
    child:SetWidth(FRAME_WIDTH - 216 - 22 - 3)
    child:SetHeight(1)
    scroll:SetScrollChild(child)
    self.scrollChild = child

    self.pages = {}
end

function SurpriseMeGUI:CreatePage(key)
    local page = CreateFrame("Frame", nil, self.scrollChild)
    page:SetPoint("TOPLEFT", self.scrollChild, "TOPLEFT", 0, 0)
    page:SetWidth(self.scrollChild:GetWidth())
    page:SetHeight(1)
    page:Hide()
    self.pages[key] = page
    return page
end

function SurpriseMeGUI:SelectPage(key)
    if not self.pages[key] then return end
    if self.currentPage ~= key then
        self.scroll:SetVerticalScroll(0)
    end
    self.currentPage = key

    for pageKey, page in pairs(self.pages) do
        if pageKey == key then page:Show() else page:Hide() end
    end

    for _, button in ipairs(self.categoryButtons) do
        if button.page == key then
            self.categoryHighlight:ClearAllPoints()
            self.categoryHighlight:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 0)
            self.categoryHighlight:Show()
            button:EnableMouse(false)
        elseif button.page then
            button:EnableMouse(true)
        end
    end

    self:RefreshKeywordList()
end

function SurpriseMeGUI:SetPageHeight(page, height)
    page:SetHeight(height)
    if page:IsShown() then
        self.scrollChild:SetHeight(height)
        self.scroll:UpdateScrollChildRect()
    end
end

---------------------------------------------------------------------------
-- General page
---------------------------------------------------------------------------

-- A message to edit, saved as SurpriseMeDB[dbKey]. It depends on the check box
-- row above it, so it is indented like Game Options does.
local function CreateMessageBox(page, name, label, dbKey, y)
    local text = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    text:SetPoint("TOPLEFT", page, "TOPLEFT", 40, y)
    text:SetText(label)

    local input = CreateInputBox(name, page, ROW_WIDTH - 16)
    input:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 6, -4)
    input:SetMaxLetters(255)
    input:SetScript("OnTextChanged", function()
        if SurpriseMeDB and not SurpriseMeGUI.updating then
            SurpriseMeDB[dbKey] = this:GetText()
        end
    end)
    input:SetScript("OnEnterPressed", function() this:ClearFocus() end)
    input.label = text
    input.dbKey = dbKey
    return input
end

local function SetMessageBoxEnabled(input, enabled)
    if enabled then
        input.label:SetTextColor(NORMAL_R, NORMAL_G, NORMAL_B)
        input:EnableMouse(true)
        input:SetTextColor(1, 1, 1)
    else
        input.label:SetTextColor(GRAY_FONT_COLOR.r, GRAY_FONT_COLOR.g, GRAY_FONT_COLOR.b)
        input:ClearFocus()
        input:EnableMouse(false)
        input:SetTextColor(GRAY_FONT_COLOR.r, GRAY_FONT_COLOR.g, GRAY_FONT_COLOR.b)
    end
end

local function RefreshMessageBox(input)
    local text = SurpriseMeDB[input.dbKey] or ""
    if not input:IsVisible() or input:GetText() ~= text then
        input:SetText(text)
    end
end

function SurpriseMeGUI:CreateGeneralPage()
    local page = self:CreatePage("general")
    local y = -14

    self.enableRow = CreateCheckRow(page, "SurpriseMeConfigEnable", "Enable auto-invite",
        "Invite players who use one of your keywords in a chat channel ticked for it.",
        function(checked)
            SurpriseMeDB.enabled = checked
        end)
    self.enableRow:SetPoint("TOPLEFT", page, "TOPLEFT", 30, y)
    y = y - ROW_OFFSET

    self.groupRow = CreateCheckRow(page, "SurpriseMeConfigGroup", "Only invite while in a group",
        "Do nothing while you are alone, so a keyword never starts a new group. Untick to also invite while you are solo.",
        function(checked)
            SurpriseMeDB.onlyInGroup = checked
        end)
    self.groupRow:SetPoint("TOPLEFT", page, "TOPLEFT", 30, y)
    y = y - ROW_OFFSET

    self.responseRow = CreateCheckRow(page, "SurpriseMeConfigResponse", "Send whisper response",
        "Whisper the message below to each player you invite. It is only sent when you are allowed to invite.",
        function(checked)
            SurpriseMeDB.whisperResponse = checked
            SurpriseMeGUI:UpdateGeneralDependencies()
        end)
    self.responseRow:SetPoint("TOPLEFT", page, "TOPLEFT", 30, y)
    y = y - ROW_OFFSET

    self.messageInput = CreateMessageBox(page, "SurpriseMeConfigResponseInput", "Response message", "responseMessage", y)
    y = y - ROW_OFFSET - 18

    self.cantRow = CreateCheckRow(page, "SurpriseMeConfigCant", "Send whisper when you can't invite",
        "Whisper the message below to players who whisper you a keyword while you are not the party leader, raid leader or a raid assistant, or while the group is full. At most once a minute per player, and never while you are alone.",
        function(checked)
            SurpriseMeDB.cantInviteResponse = checked
            SurpriseMeGUI:UpdateGeneralDependencies()
        end)
    self.cantRow:SetPoint("TOPLEFT", page, "TOPLEFT", 30, y)
    y = y - ROW_OFFSET

    self.cantInput = CreateMessageBox(page, "SurpriseMeConfigCantInput", "Can't invite message", "cantInviteMessage", y)
    y = y - ROW_OFFSET - 18

    self.debugRow = CreateCheckRow(page, "SurpriseMeConfigDebug", "Show debug messages",
        "Print which keyword matched, group sizes and raid conversion steps in chat.",
        function(checked)
            SurpriseMeDB.debugMode = checked
        end)
    self.debugRow:SetPoint("TOPLEFT", page, "TOPLEFT", 30, y)
    y = y - ROW_OFFSET - 6

    -- How the three keyword lists work together.
    local help = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    help:SetPoint("TOPLEFT", page, "TOPLEFT", 30, y)
    help:SetText("How keywords match")
    y = y - 18

    local helpText = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    helpText:SetPoint("TOPLEFT", page, "TOPLEFT", 30, y)
    helpText:SetWidth(ROW_WIDTH)
    helpText:SetJustifyH("LEFT")
    helpText:SetText(
        "Each match type has its own keyword list in the Keywords section. " ..
        "A message gets an invite if it matches any keyword in any list.\n\n" ..
        "|cffffd100Partial match|r: the keyword appears anywhere.\n" ..
        "|cffffd100Whole word|r: the keyword appears as whole word(s).\n" ..
        "|cffffd100Exact match|r: the whole message is the keyword.\n\n" ..
        "The boxes next to a keyword choose where it is listened for: whispers, guild chat, say and yell. " ..
        "New keywords start with only Whisper ticked.\n\n" ..
        "Use the test box below to check a message.")
    y = y - helpText:GetHeight() - 14

    self:SetPageHeight(page, -y)
end

function SurpriseMeGUI:UpdateGeneralDependencies()
    SetMessageBoxEnabled(self.messageInput, SurpriseMeDB.whisperResponse)
    SetMessageBoxEnabled(self.cantInput, SurpriseMeDB.cantInviteResponse)
end

function SurpriseMeGUI:RefreshGeneralPage()
    self.updating = true
    self.enableRow.control:SetChecked(SurpriseMeDB.enabled)
    self.responseRow.control:SetChecked(SurpriseMeDB.whisperResponse)
    self.groupRow.control:SetChecked(SurpriseMeDB.onlyInGroup)
    self.cantRow.control:SetChecked(SurpriseMeDB.cantInviteResponse)
    self.debugRow.control:SetChecked(SurpriseMeDB.debugMode)
    RefreshMessageBox(self.messageInput)
    RefreshMessageBox(self.cantInput)
    self.updating = false
    self:UpdateGeneralDependencies()
end

---------------------------------------------------------------------------
-- Keyword pages
---------------------------------------------------------------------------

function SurpriseMeGUI:CreateKeywordPage(modeKey)
    local page = self:CreatePage(modeKey)
    local info = MODE_INFO[modeKey]
    local prefix = "SurpriseMeConfig" .. modeKey
    page.modeKey = modeKey
    page.rows = {}

    local desc = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", page, "TOPLEFT", 30, -14)
    desc:SetWidth(ROW_WIDTH)
    desc:SetJustifyH("LEFT")
    desc:SetText(info.desc)
    page.desc = desc

    local example = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    example:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -6)
    example:SetWidth(ROW_WIDTH)
    example:SetJustifyH("LEFT")
    example:SetText(info.example)
    page.example = example

    local addLabel = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    addLabel:SetPoint("TOPLEFT", example, "BOTTOMLEFT", 0, -16)
    addLabel:SetText("Add keyword or phrase")

    local input = CreateInputBox(prefix .. "AddInput", page, ROW_WIDTH - 96)
    input:SetPoint("TOPLEFT", addLabel, "BOTTOMLEFT", 6, -4)
    page.input = input

    local function AddFromInput()
        local text = input:GetText()
        if text and string.gsub(text, "%s", "") ~= "" then
            if SurpriseMe:AddKeyword(text, modeKey) then
                input:SetText("")
            end
        end
    end
    input:SetScript("OnEnterPressed", AddFromInput)

    local addButton = CreateButton(prefix .. "AddButton", page, "Add", 80)
    addButton:SetPoint("LEFT", input, "RIGHT", 8, 0)
    addButton:SetScript("OnClick", function()
        AddFromInput()
        input:ClearFocus()
    end)

    local listLabel = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    listLabel:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -6, -16)
    page.listLabel = listLabel

    -- Column titles above the tick boxes
    for i, channel in ipairs(SurpriseMe.CHANNELS) do
        local columnTitle = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        columnTitle:SetPoint("CENTER", listLabel, "LEFT", SurpriseMeGUI:GetChannelX(i) - 10, 0)
        columnTitle:SetText(channel.label)
    end

    local empty = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", listLabel, "BOTTOMLEFT", 10, -8)
    empty:SetText("No keywords of this type yet.")
    page.empty = empty
end

-- Centre of a tick box column, from the left edge of a keyword row.
function SurpriseMeGUI:GetChannelX(index)
    local first = LIST_WIDTH - REMOVE_WIDTH - 6 - table.getn(SurpriseMe.CHANNELS) * CHANNEL_WIDTH
    return first + (index - 0.5) * CHANNEL_WIDTH
end

-- A keyword no channel is ticked for never matches, so it is greyed out.
local function UpdateRowColor(row, modeKey)
    local list = SurpriseMe:GetKeywordList(modeKey)
    row.off = SurpriseMe:GetChannelNames(list[row.keyword]) == ""
    if row.off then
        row.text:SetTextColor(GRAY_FONT_COLOR.r, GRAY_FONT_COLOR.g, GRAY_FONT_COLOR.b)
    else
        row.text:SetTextColor(1, 1, 1)
    end
end

-- A keyword row: the keyword, its channel tick boxes and a Remove button.
-- Rows are reused.
function SurpriseMeGUI:GetKeywordRow(page, index)
    local row = page.rows[index]
    if row then return row end

    row = CreateFrame("Frame", nil, page)
    row:SetWidth(LIST_WIDTH)
    row:SetHeight(LIST_ROW_HEIGHT)
    row:EnableMouse(true)

    local hover = row:CreateTexture(nil, "BACKGROUND")
    hover:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
    hover:SetBlendMode("ADD")
    hover:SetVertexColor(1.0, 0.8, 0.0, 0.35)
    hover:SetAllPoints(row)
    hover:Hide()
    local function Leave()
        hover:Hide()
        GameTooltip:Hide()
    end
    row:SetScript("OnEnter", function()
        hover:Show()
        -- The whole keyword, as a long one is cut off in the list
        local text = row.keyword
        if row.off then
            text = text .. "\n|cffff4040No chat channel is ticked, so this keyword does nothing.|r"
        end
        ShowTooltip(row, text)
    end)
    row:SetScript("OnLeave", Leave)

    row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.text:SetPoint("LEFT", row, "LEFT", 10, 0)
    row.text:SetWidth(self:GetChannelX(1) - CHANNEL_WIDTH / 2 - 14)
    row.text:SetHeight(LIST_ROW_HEIGHT)
    row.text:SetJustifyH("LEFT")

    row.checks = {}
    for i, channel in ipairs(SurpriseMe.CHANNELS) do
        local channelKey, channelLabel = channel.key, channel.label
        local check = CreateCheckBox("SurpriseMeConfig" .. page.modeKey .. channelLabel .. index, row, 24)
        check:SetPoint("CENTER", row, "LEFT", self:GetChannelX(i), 0)
        check:SetScript("OnClick", function()
            PlayCheckSound(this)
            SurpriseMe:SetKeywordChannel(page.modeKey, row.keyword, channelKey, this:GetChecked())
            UpdateRowColor(row, page.modeKey)
            SurpriseMeGUI:UpdateTestResult()
        end)
        check:SetScript("OnEnter", function()
            hover:Show()
            ShowTooltip(this, "Listen for \"" .. row.keyword .. "\" in " .. channelLabel .. ".")
        end)
        check:SetScript("OnLeave", Leave)
        row.checks[channelKey] = check
    end

    local remove = CreateButton("SurpriseMeConfig" .. page.modeKey .. "Remove" .. index, row, "Remove", REMOVE_WIDTH, 20)
    remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    remove:SetScript("OnClick", function()
        SurpriseMe:RemoveKeyword(this:GetParent().keyword, page.modeKey)
    end)
    remove:SetScript("OnEnter", function() hover:Show() end)
    remove:SetScript("OnLeave", Leave)

    page.rows[index] = row
    return row
end

function SurpriseMeGUI:RefreshKeywordPage(modeKey)
    local page = self.pages[modeKey]
    if not page then return end

    local keywords = SurpriseMe:GetSortedKeywords(modeKey)
    local count = table.getn(keywords)
    page.listLabel:SetText("Keywords (" .. count .. ")")

    for i, keyword in ipairs(keywords) do
        local row = self:GetKeywordRow(page, i)
        row.keyword = keyword
        row.text:SetText(keyword)
        for channelKey, check in pairs(row.checks) do
            check:SetChecked(SurpriseMe:KeywordHasChannel(modeKey, keyword, channelKey))
        end
        UpdateRowColor(row, modeKey)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", page.listLabel, "BOTTOMLEFT", -10, -4 - (i - 1) * LIST_ROW_HEIGHT)
        row:Show()
    end
    for i = count + 1, table.getn(page.rows) do
        page.rows[i]:Hide()
    end

    if count == 0 then page.empty:Show() else page.empty:Hide() end

    -- Page height, following the anchors in CreateKeywordPage.
    local height = 14 + page.desc:GetHeight() + 6 + page.example:GetHeight()
        + 16 + 12 + 4 + 20 + 16 + 12
        + 4 + math.max(count, 1) * LIST_ROW_HEIGHT + 14
    self:SetPageHeight(page, height)
end

-- Refreshes everything that shows saved settings. Called by the core module
-- after keywords or the enabled state change.
function SurpriseMeGUI:RefreshKeywordList()
    if not self.frame or not SurpriseMeDB then return end
    self:RefreshGeneralPage()
    for _, mode in ipairs(SurpriseMe.MATCH_MODES) do
        self:RefreshKeywordPage(mode.key)
    end
    self:UpdateCategoryNames()
    self:UpdateTestResult()

    local page = self.currentPage and self.pages[self.currentPage]
    if page then
        self.scrollChild:SetHeight(page:GetHeight())
        self.scroll:UpdateScrollChildRect()
    end
end

---------------------------------------------------------------------------
-- Bottom: test box (where Game Options has its search box) and buttons
---------------------------------------------------------------------------

function SurpriseMeGUI:CreateBottomBar()
    local frame = self.frame

    local test = CreateInputBox("SurpriseMeConfigTestBox", frame, 170)
    test:SetPoint("TOPLEFT", self.content, "BOTTOMLEFT", 14, 27)
    test:SetScript("OnTextChanged", function() SurpriseMeGUI:UpdateTestResult() end)
    test:SetScript("OnEnterPressed", function() this:ClearFocus() end)
    test:SetScript("OnEditFocusGained", function()
        SurpriseMeGUI.testFocused = true
        SurpriseMeGUI:UpdateTestResult()
    end)
    test:SetScript("OnEditFocusLost", function()
        SurpriseMeGUI.testFocused = false
        SurpriseMeGUI:UpdateTestResult()
    end)
    self.testBox = test

    local hint = test:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    hint:SetPoint("LEFT", test, "LEFT", 0, 0)
    hint:SetText("Test a message...")
    self.testHint = hint

    local result = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    result:SetPoint("LEFT", test, "RIGHT", 10, 0)
    result:SetWidth(220)
    result:SetHeight(12)
    result:SetJustifyH("LEFT")
    self.testResult = result

    -- Grey like in Game Options; that template comes with the same Turtle patch as the art.
    local defaultsButton = CreateButton("SurpriseMeConfigDefaults", frame, DEFAULTS or "Defaults", 96, 22,
        self.hasOptionsArt and "UIPanelButtonGrayTemplate" or nil)
    defaultsButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 30)
    defaultsButton:SetScript("OnClick", function()
        local name = SurpriseMeGUI:GetPageName(SurpriseMeGUI.currentPage)
        StaticPopup_Show("SURPRISEME_CONFIRM_DEFAULTS", name)
    end)

    local cancelButton = CreateButton("SurpriseMeConfigCancel", frame, CANCEL or "Cancel", 96)
    cancelButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 30)
    cancelButton:SetScript("OnClick", function()
        PlaySound("gsTitleOptionExit")
        SurpriseMeGUI:RevertChanges()
        SurpriseMeGUI:Hide()
    end)

    local okayButton = CreateButton("SurpriseMeConfigOkay", frame, OKAY or "Okay", 96)
    okayButton:SetPoint("BOTTOMRIGHT", cancelButton, "BOTTOMLEFT", 0, 0)
    okayButton:SetScript("OnClick", function()
        PlaySound("gsTitleOptionOK")
        SurpriseMeGUI:Hide()
    end)
end

function SurpriseMeGUI:UpdateTestResult()
    if not self.testBox then return end
    local text = self.testBox:GetText() or ""

    if text == "" then
        self.testResult:SetText("")
        if self.testFocused then
            self.testHint:Hide()
        else
            self.testHint:Show()
        end
        return
    end
    self.testHint:Hide()

    -- Every channel this message would get an invite from
    local channels = {}
    for _, channel in ipairs(SurpriseMe.CHANNELS) do
        if SurpriseMe:FindMatch(text, channel.key) then
            channels[channel.key] = true
        end
    end
    local names = SurpriseMe:GetChannelNames(channels)
    if names ~= "" then
        self.testResult:SetText("|cff20ff20Invite|r from " .. names)
    else
        self.testResult:SetText("|cffff4040No invite|r: no keyword matches")
    end
end

function SurpriseMeGUI:GetPageName(key)
    for _, category in ipairs(CATEGORIES) do
        if category.page == key then return category.name end
    end
    return tostring(key)
end

---------------------------------------------------------------------------
-- Defaults / Cancel
---------------------------------------------------------------------------

function SurpriseMeGUI:ResetCurrentPage()
    local defaults = SurpriseMe.defaults
    local key = self.currentPage
    if key == "general" then
        SurpriseMeDB.enabled = defaults.enabled
        SurpriseMeDB.whisperResponse = defaults.whisperResponse
        SurpriseMeDB.responseMessage = defaults.responseMessage
        SurpriseMeDB.onlyInGroup = defaults.onlyInGroup
        SurpriseMeDB.cantInviteResponse = defaults.cantInviteResponse
        SurpriseMeDB.cantInviteMessage = defaults.cantInviteMessage
        SurpriseMeDB.debugMode = defaults.debugMode
    else
        local mode = SurpriseMe:GetMode(key)
        if mode then
            SurpriseMeDB[mode.db] = SurpriseMe.CopyValue(defaults[mode.db])
        end
    end
    self:RefreshKeywordList()
end

function SurpriseMeGUI:TakeSnapshot()
    local snapshot = {}
    for _, key in ipairs(SNAPSHOT_KEYS) do
        snapshot[key] = SurpriseMe.CopyValue(SurpriseMeDB[key])
    end
    self.snapshot = snapshot
end

function SurpriseMeGUI:RevertChanges()
    if not self.snapshot then return end
    for _, key in ipairs(SNAPSHOT_KEYS) do
        SurpriseMeDB[key] = SurpriseMe.CopyValue(self.snapshot[key])
    end
    self:RefreshKeywordList()
end

StaticPopupDialogs["SURPRISEME_CONFIRM_DEFAULTS"] = {
    text = "Reset the \"%s\" settings of Surprise Me! to their defaults?",
    button1 = OKAY or "Okay",
    button2 = CANCEL or "Cancel",
    OnAccept = function()
        SurpriseMeGUI:ResetCurrentPage()
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

---------------------------------------------------------------------------
-- Show / hide
---------------------------------------------------------------------------

function SurpriseMeGUI:Show()
    if not self.frame then
        self:CreateFrame()
    end
    if not self.frame then return end

    self:TakeSnapshot()
    self.frame:Show()
    self:RefreshKeywordList()
end

function SurpriseMeGUI:Hide()
    if self.frame then
        self.frame:Hide()
    end
end

function SurpriseMeGUI:Toggle()
    if self.frame and self.frame:IsVisible() then
        self:Hide()
    else
        self:Show()
    end
end
