-- Surprise Me! Core Module
-- Handles auto-inviting functionality for TurtleWoW

SurpriseMe = {}
SurpriseMe.version = "1.4"
SurpriseMe.pendingInvite = nil
SurpriseMe.pendingElapsed = 0

-- Matching modes, checked in this order (most specific first).
--   exact:   the whole message must equal the keyword
--   word:    the keyword must appear as whole word(s), e.g. "inv" matches
--            "inv pls" but not "invisible"
--   partial: the keyword may appear anywhere, even inside another word
-- "keywords" keeps its old name so saved partial keywords carry over.
SurpriseMe.MATCH_MODES = {
    { key = "exact",   db = "exactKeywords", label = "Exact match" },
    { key = "word",    db = "wordKeywords",  label = "Whole word" },
    { key = "partial", db = "keywords",      label = "Partial match" },
}

-- Where a keyword can be listened for. A keyword's saved value is either true
-- (Whisper only: the default, and what older versions saved) or a table such as
-- { whisper = true, guild = true }. An empty table means nowhere.
SurpriseMe.CHANNELS = {
    { key = "whisper", label = "Whisper", event = "CHAT_MSG_WHISPER" },
    { key = "guild",   label = "Guild",   event = "CHAT_MSG_GUILD" },
    { key = "say",     label = "Say",     event = "CHAT_MSG_SAY" },
    { key = "yell",    label = "Yell",    event = "CHAT_MSG_YELL" },
}

-- Default configuration
local defaults = {
    enabled = true,
    keywords = {
        ["invite"] = true,
        ["inv"] = true,
        ["raid"] = true,
    },
    wordKeywords = {},
    exactKeywords = {},
    whisperResponse = true,
    responseMessage = "You have been invited to the group!",
    onlyInGroup = true,
    -- The default text avoids the default keywords, as another player's
    -- Surprise Me! could take it for an invite request.
    cantInviteResponse = true,
    cantInviteMessage = "Sorry, I can't add anyone to the group right now.",
    debugMode = false,
}
SurpriseMe.defaults = defaults

local function CopyValue(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for k, v in pairs(value) do
        copy[k] = CopyValue(v)
    end
    return copy
end
SurpriseMe.CopyValue = CopyValue

-- Initialize saved variables
function SurpriseMe:OnLoad()
    -- Initialize saved variables if they don't exist
    if not SurpriseMeDB then
        SurpriseMeDB = {}
    end

    -- Set defaults for missing values (tables are copied, never shared)
    for key, value in pairs(defaults) do
        if SurpriseMeDB[key] == nil then
            SurpriseMeDB[key] = CopyValue(value)
        end
    end
    
    if SurpriseMeDB.debugMode then
        DEFAULT_CHAT_FRAME:AddMessage("Surprise Me!: Addon loaded successfully!", 0, 1, 0)
    end
end

-- Handle events
function SurpriseMe:OnEvent(event)
    if event == "ADDON_LOADED" and arg1 == "SurpriseMe-1.12" then
        SurpriseMe:OnLoad()
        SurpriseMe:Print("Surprise Me! addon loaded! Type /surpriseme to open settings.")
        
    elseif event == "PARTY_MEMBERS_CHANGED" or event == "RAID_ROSTER_UPDATE" then
        -- Roster events fire on login, dungeon-finder group formation, and
        -- when finder promotes you to leader. Never auto-convert here.
        -- Only complete a pending invite after we converted for a 6th player.
        SurpriseMe:TrySendPendingInvite()

    elseif SurpriseMeDB and SurpriseMeDB.enabled then
        for _, channel in ipairs(SurpriseMe.CHANNELS) do
            if event == channel.event then
                SurpriseMe:HandleMessage(arg1, arg2, channel.key)
            end
        end
    end
end

-- Handle a chat message from one of the channels
function SurpriseMe:HandleMessage(message, sender, channelKey)
    if not message or not sender then return end
    -- Guild, say and yell also show us our own messages
    if sender == UnitName("player") then return end

    local keyword, mode = SurpriseMe:FindMatch(message, channelKey)
    if keyword then
        if SurpriseMeDB.debugMode then
            SurpriseMe:Print(sender .. " matched \"" .. keyword .. "\" (" .. SurpriseMe:GetModeLabel(mode) .. ", " .. channelKey .. ")")
        end
        SurpriseMe:InvitePlayer(sender, channelKey)
    end
end

-- Lowercase, trim, and collapse runs of whitespace to one space.
function SurpriseMe:NormalizeText(text)
    text = string.lower(text or "")
    text = string.gsub(text, "%s+", " ")
    text = string.gsub(text, "^ ", "")
    text = string.gsub(text, " $", "")
    return text
end

-- Like NormalizeText, but punctuation also separates words, and the result
-- is padded with spaces so " word " finds whole words with a plain search.
function SurpriseMe:WordText(text)
    text = string.gsub(string.lower(text or ""), "[^%w]+", " ")
    return " " .. SurpriseMe:NormalizeText(text) .. " "
end

function SurpriseMe:GetMode(modeKey)
    for _, mode in ipairs(SurpriseMe.MATCH_MODES) do
        if mode.key == modeKey then
            return mode
        end
    end
    return nil
end

function SurpriseMe:GetModeLabel(modeKey)
    local mode = SurpriseMe:GetMode(modeKey)
    return mode and mode.label or tostring(modeKey)
end

-- The keyword table for a mode, created on demand.
function SurpriseMe:GetKeywordList(modeKey)
    local mode = SurpriseMe:GetMode(modeKey)
    if not mode or not SurpriseMeDB then return nil end
    if type(SurpriseMeDB[mode.db]) ~= "table" then
        SurpriseMeDB[mode.db] = {}
    end
    return SurpriseMeDB[mode.db]
end

-- True when a keyword with this saved value is listened for in a channel.
function SurpriseMe:ValueHasChannel(value, channelKey)
    if type(value) == "table" then
        return value[channelKey] and true or false
    end
    return value and channelKey == "whisper" or false
end

function SurpriseMe:KeywordHasChannel(modeKey, keyword, channelKey)
    local list = SurpriseMe:GetKeywordList(modeKey)
    return list and SurpriseMe:ValueHasChannel(list[keyword], channelKey) or false
end

-- Tick or untick one channel of a keyword.
function SurpriseMe:SetKeywordChannel(modeKey, keyword, channelKey, on)
    local list = SurpriseMe:GetKeywordList(modeKey)
    if not list or not list[keyword] then return end

    local channels = {}
    for _, channel in ipairs(SurpriseMe.CHANNELS) do
        if SurpriseMe:ValueHasChannel(list[keyword], channel.key) then
            channels[channel.key] = true
        end
    end
    channels[channelKey] = on and true or nil
    list[keyword] = channels
end

-- "Whisper, Guild" for a keyword's saved value, "" when no channel is ticked.
function SurpriseMe:GetChannelNames(value)
    local names = {}
    for _, channel in ipairs(SurpriseMe.CHANNELS) do
        if SurpriseMe:ValueHasChannel(value, channel.key) then
            table.insert(names, channel.label)
        end
    end
    return table.concat(names, ", ")
end

-- True when a message matches one keyword under the given mode.
function SurpriseMe:KeywordMatches(message, keyword, modeKey)
    if modeKey == "exact" then
        local wanted = SurpriseMe:NormalizeText(keyword)
        return wanted ~= "" and SurpriseMe:NormalizeText(message) == wanted
    elseif modeKey == "word" then
        local wanted = SurpriseMe:WordText(keyword)
        if wanted == "  " then
            -- keyword is all punctuation: fall back to a whole-line match
            return SurpriseMe:KeywordMatches(message, keyword, "exact")
        end
        return string.find(SurpriseMe:WordText(message), wanted, 1, true) ~= nil
    else
        local wanted = string.lower(keyword)
        -- plain find: "?" or "." in a keyword are literal, not patterns
        return wanted ~= "" and string.find(string.lower(message), wanted, 1, true) ~= nil
    end
end

-- Returns keyword, modeKey for the first match in a channel (default: whisper), or nil.
function SurpriseMe:FindMatch(message, channelKey)
    if not message or not SurpriseMeDB then return nil end
    channelKey = channelKey or "whisper"
    for _, mode in ipairs(SurpriseMe.MATCH_MODES) do
        local list = SurpriseMeDB[mode.db]
        if type(list) == "table" then
            for keyword, value in pairs(list) do
                if SurpriseMe:ValueHasChannel(value, channelKey) and SurpriseMe:KeywordMatches(message, keyword, mode.key) then
                    return keyword, mode.key
                end
            end
        end
    end
    return nil
end

-- True when dungeon finder / LFG queue or an LFG party is active.
-- Covers vanilla meeting stones plus LFG APIs some 1.12 servers backport.
function SurpriseMe:IsDungeonFinderActive()
    if IsInMeetingStoneQueue then
        local ok, queued = pcall(IsInMeetingStoneQueue)
        if ok and queued then
            return true
        end
    end

    if GetLFGMode then
        local ok, mode = pcall(GetLFGMode)
        if ok and mode and mode ~= "" then
            return true
        end
    end

    if HasLFGRestrictions then
        local ok, restricted = pcall(HasLFGRestrictions)
        if ok and restricted then
            return true
        end
    end

    if IsPartyLFG then
        local ok, isLfg = pcall(IsPartyLFG)
        if ok and isLfg then
            return true
        end
    end

    if GetLFGQueueStats then
        local ok, hasData = pcall(GetLFGQueueStats)
        if ok and hasData then
            return true
        end
    end

    -- TurtleWoW Looking For Turtles addon
    if type(LFT) == "table" then
        if LFT.queued or LFT.inQueue or LFT.isQueued then
            return true
        end
    end

    return false
end

-- Convert only when inviting a 6th player into a full 5-man party.
-- GetNumPartyMembers() excludes the player, so 4 means a full party of 5.
function SurpriseMe:ShouldConvertToRaidForInvite()
    if not SurpriseMeDB or not SurpriseMeDB.enabled then
        return false
    end
    if GetNumRaidMembers() > 0 then
        return false
    end
    if GetNumPartyMembers() < 4 then
        return false
    end
    if not IsPartyLeader() then
        return false
    end
    if SurpriseMe:IsDungeonFinderActive() then
        return false
    end
    return true
end

function SurpriseMe:SendInvite(playerName)
    -- Send the invite (1.12 uses InviteByName instead of InviteUnit)
    InviteByName(playerName)

    if SurpriseMeDB.whisperResponse and SurpriseMeDB.responseMessage then
        SendChatMessage(SurpriseMeDB.responseMessage, "WHISPER", nil, playerName)
    end

    SurpriseMe:Print("Invited " .. playerName .. " to the group!")
end

function SurpriseMe:TrySendPendingInvite()
    if not SurpriseMe.pendingInvite then
        return true
    end
    if GetNumRaidMembers() > 0 then
        local playerName = SurpriseMe.pendingInvite
        SurpriseMe.pendingInvite = nil
        SurpriseMe:StopPendingInviteTimer()
        SurpriseMe:SendInvite(playerName)
        return true
    end
    return false
end

function SurpriseMe:StopPendingInviteTimer()
    SurpriseMe.pendingElapsed = 0
    if SurpriseMe.eventFrame then
        SurpriseMe.eventFrame:SetScript("OnUpdate", nil)
    end
end

function SurpriseMe:StartPendingInviteTimer()
    SurpriseMe.pendingElapsed = 0
    if SurpriseMe.eventFrame then
        SurpriseMe.eventFrame:SetScript("OnUpdate", function()
            SurpriseMe:OnUpdate(arg1)
        end)
    end
end

function SurpriseMe:OnUpdate(elapsed)
    SurpriseMe.pendingElapsed = (SurpriseMe.pendingElapsed or 0) + (elapsed or 0)
    if SurpriseMe:TrySendPendingInvite() then
        return
    end
    -- ConvertToRaid can apply on a later frame; retry briefly, then invite anyway.
    if SurpriseMe.pendingElapsed > 2 then
        local playerName = SurpriseMe.pendingInvite
        SurpriseMe.pendingInvite = nil
        SurpriseMe:StopPendingInviteTimer()
        if playerName then
            SurpriseMe:SendInvite(playerName)
        end
    end
end

-- Why an invite can't go out right now, or nil when it can.
-- Returns a code ("solo", "permission" or "full") and the reason as text.
function SurpriseMe:GetInviteBlock()
    local partySize = GetNumPartyMembers()
    local raidSize = GetNumRaidMembers()

    if raidSize > 0 then
        if not IsRaidLeader() and not IsRaidOfficer() then
            return "permission", "you are not the raid leader or an assistant"
        end
        if raidSize >= 40 then
            return "full", "the raid is full"
        end
    elseif partySize > 0 then
        if not IsPartyLeader() then
            return "permission", "you are not the party leader"
        end
        if partySize >= 4 and SurpriseMe:IsDungeonFinderActive() then
            return "full", "the party is full and Dungeon Finder is active"
        end
    elseif SurpriseMeDB.onlyInGroup then
        return "solo", "you are not in a group"
    end
    return nil
end

-- Tell a player we can't invite them, at most once a minute each: two players
-- with this addon could otherwise keep answering each other's replies.
function SurpriseMe:SendCantInvite(playerName)
    local message = SurpriseMeDB.cantInviteMessage
    if not SurpriseMeDB.cantInviteResponse or not message or message == "" then return end

    local now = GetTime()
    SurpriseMe.lastCantInvite = SurpriseMe.lastCantInvite or {}
    local last = SurpriseMe.lastCantInvite[playerName]
    if last and now - last < 60 then return end
    SurpriseMe.lastCantInvite[playerName] = now
    SendChatMessage(message, "WHISPER", nil, playerName)
end

-- Invite a player to the group. channelKey is where they asked, if they did.
function SurpriseMe:InvitePlayer(playerName, channelKey)
    if not playerName then return end
    
    -- Check if player is already in group
    local playerInGroup = false
    
    -- Check if it's the player themselves
    if playerName == UnitName("player") then
        playerInGroup = true
    end
    
    -- Check party members
    if not playerInGroup then
        for i = 1, GetNumPartyMembers() do
            if UnitName("party" .. i) == playerName then
                playerInGroup = true
                break
            end
        end
    end
    
    -- Check raid members
    if not playerInGroup then
        for i = 1, GetNumRaidMembers() do
            if UnitName("raid" .. i) == playerName then
                playerInGroup = true
                break
            end
        end
    end
    
    if playerInGroup then
        if SurpriseMeDB.debugMode then
            SurpriseMe:Print(playerName .. " is already in the group!")
        end
        return
    end
    
    local partySize = GetNumPartyMembers()
    local raidSize = GetNumRaidMembers()
    
    if SurpriseMeDB.debugMode then
        SurpriseMe:Print("Party size: " .. partySize .. ", Raid size: " .. raidSize)
    end
    
    local block, reason = SurpriseMe:GetInviteBlock()
    if block then
        if block == "full" or SurpriseMeDB.debugMode then
            SurpriseMe:Print("Cannot invite " .. playerName .. ": " .. reason .. ".")
        end
        -- Only answer people who whispered us: a word in guild chat, say or yell
        -- may not have been meant for us. While solo we stay silent.
        if block ~= "solo" and channelKey == "whisper" then
            SurpriseMe:SendCantInvite(playerName)
        end
        return
    end

    -- Full 5-man party: convert only to make room for this 6th invite.
    if SurpriseMe:ShouldConvertToRaidForInvite() then
        if SurpriseMeDB.debugMode then
            SurpriseMe:Print("Converting party to raid to invite a 6th player...")
        end

        SurpriseMe.pendingInvite = playerName
        ConvertToRaid()
        if not SurpriseMe:TrySendPendingInvite() then
            SurpriseMe:StartPendingInviteTimer()
        end
        return
    end

    SurpriseMe:SendInvite(playerName)
end

local function RefreshGUI()
    if SurpriseMeGUI and SurpriseMeGUI.frame and SurpriseMeGUI.frame:IsVisible() then
        SurpriseMeGUI:RefreshKeywordList()
    end
end

-- The stored key in a list that equals keyword, ignoring case.
local function FindStoredKeyword(list, keyword)
    local wanted = string.lower(keyword)
    for stored in pairs(list) do
        if string.lower(stored) == wanted then
            return stored
        end
    end
    return nil
end

-- Add a keyword (modeKey: "partial" (default), "word" or "exact")
function SurpriseMe:AddKeyword(keyword, modeKey)
    modeKey = modeKey or "partial"
    keyword = keyword and string.gsub(keyword, "^%s*(.-)%s*$", "%1")
    if not keyword or keyword == "" then
        SurpriseMe:Print("Please provide a keyword to add.")
        return false
    end

    local list = SurpriseMe:GetKeywordList(modeKey)
    if not list then
        SurpriseMe:Print("Unknown match type: " .. tostring(modeKey))
        return false
    end

    local label = SurpriseMe:GetModeLabel(modeKey)
    if FindStoredKeyword(list, keyword) then
        SurpriseMe:Print("Already a keyword (" .. label .. "): " .. keyword)
        return false
    end

    list[keyword] = true
    SurpriseMe:Print("Added keyword (" .. label .. "): " .. keyword)
    RefreshGUI()
    return true
end

-- Remove a keyword. Without modeKey, removes it from every match type.
function SurpriseMe:RemoveKeyword(keyword, modeKey)
    keyword = keyword and string.gsub(keyword, "^%s*(.-)%s*$", "%1")
    if not keyword or keyword == "" then
        SurpriseMe:Print("Please provide a keyword to remove.")
        return false
    end

    local removed = false
    for _, mode in ipairs(SurpriseMe.MATCH_MODES) do
        if not modeKey or modeKey == mode.key then
            local list = SurpriseMe:GetKeywordList(mode.key)
            local stored = list and FindStoredKeyword(list, keyword)
            if stored then
                list[stored] = nil
                removed = true
                SurpriseMe:Print("Removed keyword (" .. mode.label .. "): " .. stored)
            end
        end
    end

    if not removed then
        SurpriseMe:Print("Keyword not found: " .. keyword)
    end

    RefreshGUI()
    return removed
end

-- Sorted keyword names of one match type.
function SurpriseMe:GetSortedKeywords(modeKey)
    local result = {}
    local list = SurpriseMe:GetKeywordList(modeKey)
    if list then
        for keyword, enabled in pairs(list) do
            if enabled then
                table.insert(result, keyword)
            end
        end
    end
    table.sort(result, function(a, b) return string.lower(a) < string.lower(b) end)
    return result
end

-- Toggle addon on/off
function SurpriseMe:Toggle()
    SurpriseMeDB.enabled = not SurpriseMeDB.enabled
    local status = SurpriseMeDB.enabled and "enabled" or "disabled"
    SurpriseMe:Print("Surprise Me! is now " .. status)
    RefreshGUI()
end

-- Print message to chat
function SurpriseMe:Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[Surprise Me!]|r " .. message)
end

-- Slash command handler
function SurpriseMe:SlashCommand(msg)
    -- Ensure SurpriseMeDB is initialized
    if not SurpriseMeDB then
        SurpriseMe:OnLoad()
    end
    
    msg = msg or ""
    local _, _, command, rest = string.find(msg, "^%s*(%S*)%s*(.-)%s*$")
    command = string.lower(command or "")
    rest = rest or ""

    -- Optional match type after add/remove: "/sm add exact inv please"
    local modeKey
    local _, _, first, remainder = string.find(rest, "^(%S+)%s*(.-)$")
    if first then
        local alias = SurpriseMe.MODE_ALIASES[string.lower(first)]
        if alias and remainder ~= "" then
            modeKey = alias
            rest = remainder
        end
    end
    -- Quotes around a phrase are optional: /sm add "looking for group"
    rest = string.gsub(rest, '^"(.*)"$', "%1")

    if command == "" or command == "gui" or command == "config" then
        SurpriseMeGUI:Show()
    elseif command == "toggle" then
        SurpriseMe:Toggle()
    elseif command == "add" then
        if rest ~= "" then
            SurpriseMe:AddKeyword(rest, modeKey)
        else
            SurpriseMe:Print("Usage: /surpriseme add [partial|word|exact] <keyword or phrase>")
        end
    elseif command == "remove" or command == "del" then
        if rest ~= "" then
            SurpriseMe:RemoveKeyword(rest, modeKey)
        else
            SurpriseMe:Print("Usage: /surpriseme remove [partial|word|exact] <keyword or phrase>")
        end
    elseif command == "list" then
        SurpriseMe:ListKeywords()
    elseif command == "test" then
        if rest ~= "" then
            local found = false
            for _, channel in ipairs(SurpriseMe.CHANNELS) do
                local keyword, mode = SurpriseMe:FindMatch(rest, channel.key)
                if keyword then
                    found = true
                    SurpriseMe:Print("Would invite from " .. channel.label .. ": matches \"" .. keyword .. "\" (" .. SurpriseMe:GetModeLabel(mode) .. ")")
                end
            end
            local block, reason = SurpriseMe:GetInviteBlock()
            if not found then
                SurpriseMe:Print("Would not invite: no keyword matches.")
            elseif block then
                SurpriseMe:Print("But not right now: " .. reason .. ".")
            end
        else
            SurpriseMe:Print("Usage: /surpriseme test <message>")
        end
    elseif command == "help" then
        SurpriseMe:ShowHelp()
    else
        SurpriseMe:Print("Unknown command. Type '/surpriseme help' for available commands.")
    end
end

-- Words accepted for the match type in slash commands.
SurpriseMe.MODE_ALIASES = {
    partial = "partial", part = "partial", contains = "partial",
    word = "word", whole = "word", words = "word",
    exact = "exact", full = "exact", line = "exact", complete = "exact",
}

-- List all keywords
function SurpriseMe:ListKeywords()
    SurpriseMe:Print("Current keywords:")
    local count = 0
    for _, mode in ipairs(SurpriseMe.MATCH_MODES) do
        local keywords = SurpriseMe:GetSortedKeywords(mode.key)
        if table.getn(keywords) > 0 then
            local list, shown = SurpriseMe:GetKeywordList(mode.key), {}
            for i, keyword in ipairs(keywords) do
                local channels = SurpriseMe:GetChannelNames(list[keyword])
                if channels == "" then channels = "nowhere" end
                -- Whisper only is the default, so it is not spelled out
                shown[i] = channels == "Whisper" and keyword or keyword .. " [" .. channels .. "]"
            end
            SurpriseMe:Print("  " .. mode.label .. ": " .. table.concat(shown, ", "))
            count = count + table.getn(keywords)
        end
    end
    if count == 0 then
        SurpriseMe:Print("  No keywords configured.")
    end
end

-- Show help
function SurpriseMe:ShowHelp()
    SurpriseMe:Print("Available commands:")
    SurpriseMe:Print("  /surpriseme - Open configuration GUI")
    SurpriseMe:Print("  /surpriseme toggle - Enable/disable auto invite")
    SurpriseMe:Print("  /surpriseme add [partial|word|exact] <keyword> - Add a keyword (default: partial)")
    SurpriseMe:Print("  /surpriseme remove [partial|word|exact] <keyword> - Remove a keyword (default: every type)")
    SurpriseMe:Print("  /surpriseme list - List all keywords")
    SurpriseMe:Print("  /surpriseme test <text> - Check whether a message would get an invite")
    SurpriseMe:Print("  /surpriseme help - Show this help")
    SurpriseMe:Print("Match types: partial = anywhere in the message, word = as whole word(s), exact = the entire message.")
    SurpriseMe:Print("New keywords listen to whispers. Tick Guild, Say or Yell for them in the window.")
end

-- Register slash commands
SLASH_SURPRISEME1 = "/surpriseme"
SLASH_SURPRISEME2 = "/sm"
SlashCmdList["SURPRISEME"] = function(msg)
    SurpriseMe:SlashCommand(msg)
end

-- Create the main frame
local frame = CreateFrame("Frame", "SurpriseMeFrame")
SurpriseMe.eventFrame = frame
frame:RegisterEvent("ADDON_LOADED")
for _, channel in ipairs(SurpriseMe.CHANNELS) do
    frame:RegisterEvent(channel.event)
end
frame:RegisterEvent("PARTY_MEMBERS_CHANGED")
frame:RegisterEvent("RAID_ROSTER_UPDATE")
frame:SetScript("OnEvent", function() SurpriseMe:OnEvent(event) end)
