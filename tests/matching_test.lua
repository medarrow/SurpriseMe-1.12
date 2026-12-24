-- Headless tests for Surprise Me! keyword matching modes and slash commands.
-- Run from the addon folder: lua50 tests/matching_test.lua

local passed, failed = 0, 0
local chat = {}
local invites = {}

if not string.gfind and string.gmatch then
    string.gfind = string.gmatch
end

local Frame = {}
Frame.__index = Frame
function Frame:RegisterEvent() end
function Frame:SetScript() end
function CreateFrame() return setmetatable({}, Frame) end
local group = { party = 1, raid = 0, leader = 1, officer = nil }
local whispers, clock = {}, 1000
function GetNumPartyMembers() return group.party end
function GetNumRaidMembers() return group.raid end
function IsPartyLeader() return group.leader end
function IsRaidLeader() return group.leader end
function IsRaidOfficer() return group.officer end
function GetTime() return clock end
function UnitName(unit) if unit == "player" then return "Leader" end end
function InviteByName(name) table.insert(invites, name) end
function SendChatMessage(text, kind, _, to) table.insert(whispers, { text = text, kind = kind, to = to }) end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(chat, msg) end }
SlashCmdList = {}

dofile("SurpriseMe-1.12.lua")

local function check(cond, message)
    if cond then
        passed = passed + 1
        print("  PASS  " .. message)
    else
        failed = failed + 1
        print("  FAIL  " .. message)
    end
end

local function matches(message)
    local keyword, mode = SurpriseMe:FindMatch(message)
    return keyword, mode
end

-- Fresh install gets defaults, with tables copied rather than shared.
SurpriseMeDB = nil
SurpriseMe:OnLoad()
check(SurpriseMeDB.keywords.inv == true, "defaults: partial list has 'inv'")
check(type(SurpriseMeDB.wordKeywords) == "table" and next(SurpriseMeDB.wordKeywords) == nil, "defaults: word list empty")
check(type(SurpriseMeDB.exactKeywords) == "table", "defaults: exact list exists")
SurpriseMeDB.keywords.extra = true
check(SurpriseMe.defaults.keywords.extra == nil, "defaults table is not shared with saved variables")

-- Old saved variables (partial only) keep working.
SurpriseMeDB = { enabled = true, keywords = { raid = true } }
SurpriseMe:OnLoad()
check(SurpriseMeDB.keywords.raid and not SurpriseMeDB.keywords.inv, "old saved keywords kept, not replaced by defaults")
check(type(SurpriseMeDB.exactKeywords) == "table", "old saved variables gain an exact list")

print("Partial")
SurpriseMeDB.keywords = { inv = true }
SurpriseMeDB.wordKeywords = {}
SurpriseMeDB.exactKeywords = {}
check(matches("inv pls") == "inv", "partial: 'inv pls'")
check(matches("INVISIBLE") == "inv", "partial: inside a word, any case")
check(not matches("hello"), "partial: no match")
SurpriseMeDB.keywords = { ["inv?"] = true, ["a.b"] = true }
check(not matches("in"), "partial: '?' is literal, not a pattern")
check(matches("can I get an inv?") == "inv?", "partial: literal '?' matches")
check(not matches("axb"), "partial: '.' is literal")

print("Whole word")
SurpriseMeDB.keywords = {}
SurpriseMeDB.wordKeywords = { inv = true, ["looking for group"] = true }
check(matches("inv pls") == "inv", "word: at start")
check(matches("can I get an inv?") == "inv", "word: at end before punctuation")
check(matches("INV") == "inv", "word: whole line, case")
check(matches("hey,inv,thanks") == "inv", "word: between commas")
check(not matches("invisible"), "word: not inside another word")
check(not matches("reinv"), "word: not at the end of another word")
check(matches("Looking   for group!") == "looking for group", "word: phrase with extra spaces and punctuation")
check(not matches("looking for groups"), "word: phrase must end on a word boundary")

print("Exact")
SurpriseMeDB.wordKeywords = {}
SurpriseMeDB.exactKeywords = { inv = true, ["inv please"] = true }
check(matches("inv") == "inv", "exact: same text")
check(matches("  INV ") == "inv", "exact: case and outer spaces ignored")
check(matches("inv   please") == "inv please", "exact: inner spaces collapse")
check(not matches("inv pls"), "exact: extra words do not match")
check(not matches("inv?"), "exact: punctuation counts")
check(not matches("can I get an inv"), "exact: keyword inside line does not match")

print("Order and invites")
SurpriseMeDB.keywords = { inv = true }
SurpriseMeDB.exactKeywords = { inv = true }
local keyword, mode = matches("inv")
check(mode == "exact", "exact is reported before partial")
invites = {}
SurpriseMe:HandleMessage("inv", "Alice", "whisper")
check(invites[1] == "Alice", "whisper matching exact sends invite")
invites = {}
SurpriseMeDB.keywords = {}
SurpriseMe:HandleMessage("inv now", "Bob", "whisper")
check(invites[1] == nil, "exact-only keyword ignores longer whisper")

print("Channels")
local function say(eventName, text, who)
    invites = {}
    event, arg1, arg2 = eventName, text, who
    SurpriseMe:OnEvent(eventName)
    return invites[1]
end
SurpriseMeDB.enabled = true
SurpriseMeDB.exactKeywords = {}
SurpriseMeDB.keywords = { inv = true, lfg = true }
check(say("CHAT_MSG_WHISPER", "inv", "Ann") == "Ann", "whisper is on by default")
check(not say("CHAT_MSG_GUILD", "inv", "Ann"), "guild is off by default")
check(not say("CHAT_MSG_SAY", "inv", "Ann") and not say("CHAT_MSG_YELL", "inv", "Ann"), "say and yell are off by default")
SurpriseMe:SetKeywordChannel("partial", "inv", "guild", 1)
check(say("CHAT_MSG_GUILD", "inv", "Ann") == "Ann", "guild invites once ticked")
check(say("CHAT_MSG_WHISPER", "inv", "Ann") == "Ann", "whisper stays on when guild is ticked")
check(not say("CHAT_MSG_GUILD", "lfg", "Ann"), "ticking is per keyword")
check(not say("CHAT_MSG_GUILD", "inv", "Leader"), "own guild message ignored")
SurpriseMe:SetKeywordChannel("partial", "inv", "yell", 1)
SurpriseMe:SetKeywordChannel("partial", "inv", "say", 1)
check(say("CHAT_MSG_YELL", "inv", "Ann") and say("CHAT_MSG_SAY", "inv", "Ann"), "yell and say invite once ticked")
SurpriseMe:SetKeywordChannel("partial", "inv", "whisper", nil)
check(not say("CHAT_MSG_WHISPER", "inv", "Ann"), "whisper can be unticked")
check(SurpriseMe:GetChannelNames(SurpriseMeDB.keywords.inv) == "Guild, Say, Yell", "channel names in order")
for _, c in ipairs(SurpriseMe.CHANNELS) do SurpriseMe:SetKeywordChannel("partial", "inv", c.key, nil) end
check(SurpriseMeDB.keywords.inv and SurpriseMe:GetSortedKeywords("partial")[1] == "inv", "keyword with nothing ticked stays listed")
check(not say("CHAT_MSG_WHISPER", "inv", "Ann"), "keyword with nothing ticked never matches")
SurpriseMe:SetKeywordChannel("partial", "lfg", "guild", 1)
SurpriseMeDB.enabled = false
check(not say("CHAT_MSG_GUILD", "lfg", "Ann"), "disabled addon ignores guild chat")
SurpriseMeDB.enabled = true

print("Group and invite permission")
SurpriseMeDB.keywords = { inv = { whisper = true, guild = true } }
SurpriseMeDB.whisperResponse = true
SurpriseMeDB.responseMessage = "welcome"
check(SurpriseMeDB.onlyInGroup == true and SurpriseMeDB.cantInviteResponse == true, "old saved variables gain the new options, on")
local cant = SurpriseMeDB.cantInviteMessage
check(not SurpriseMe:FindMatch(cant) and not string.find(string.lower(cant), "inv", 1, true) and not string.find(string.lower(cant), "raid", 1, true), "default can't-invite text has no default keyword")
-- Who gets invited and what is whispered, for one group state
local function try(state, who, channel)
    group = state
    whispers = {}
    local invited = say(channel or "CHAT_MSG_WHISPER", "inv", who)
    return invited, whispers[1] and whispers[1].text, whispers[1] and whispers[1].to
end
local invited, text, to = try({ party = 0, raid = 0 }, "P1")
check(not invited and not text, "solo: no invite and no whisper")
SurpriseMeDB.onlyInGroup = false
invited, text = try({ party = 0, raid = 0 }, "P1")
check(invited == "P1" and text == "welcome", "solo with the option off: invites")
SurpriseMeDB.onlyInGroup = true
invited, text = try({ party = 2, raid = 0, leader = 1 }, "P2")
check(invited == "P2" and text == "welcome", "party leader invites")
invited, text, to = try({ party = 2, raid = 0 }, "P3")
check(not invited and text == cant and to == "P3", "party member: no invite, can't-invite whisper")
invited, text = try({ party = 4, raid = 10 }, "P4")
check(not invited and text == cant, "raid member: no invite, can't-invite whisper")
invited, text = try({ party = 4, raid = 10, officer = 1 }, "P5")
check(invited == "P5" and text == "welcome", "raid assistant invites")
invited, text = try({ party = 4, raid = 10, leader = 1 }, "P6")
check(invited == "P6" and text == "welcome", "raid leader invites")
invited, text = try({ party = 4, raid = 40, leader = 1 }, "P7")
check(not invited and text == cant, "full raid: no invite, can't-invite whisper")
invited, text = try({ party = 4, raid = 10 }, "P8", "CHAT_MSG_GUILD")
check(not invited and not text, "guild chat without permission: no whisper")
invited, text = try({ party = 4, raid = 10 }, "P4")
check(not text, "same player is not told twice in a minute")
clock = clock + 61
invited, text = try({ party = 4, raid = 10 }, "P4")
check(text == cant, "told again after a minute")
SurpriseMeDB.cantInviteResponse = false
invited, text = try({ party = 4, raid = 10 }, "P9")
check(not invited and not text, "can't-invite whisper can be turned off")
SurpriseMeDB.cantInviteResponse = true
SurpriseMeDB.cantInviteMessage = ""
invited, text = try({ party = 4, raid = 10 }, "P10")
check(not text, "empty message sends nothing")
SurpriseMeDB.cantInviteMessage = cant
chat = {}
SurpriseMe:SlashCommand("test inv")
check(string.find(chat[table.getn(chat)] or "", "not right now", 1, true), "/sm test says why it would not invite now")
group = { party = 1, raid = 0, leader = 1 }

print("Add / remove")
SurpriseMeDB.keywords = {}
SurpriseMeDB.wordKeywords = {}
SurpriseMeDB.exactKeywords = {}
check(SurpriseMe:AddKeyword("  inv  ", "exact") == true, "add exact")
check(SurpriseMeDB.exactKeywords.inv == true, "add trims the keyword")
check(SurpriseMe:AddKeyword("INV", "exact") == false, "add rejects case-insensitive duplicate")
check(SurpriseMe:AddKeyword("inv") == true, "add defaults to partial")
check(SurpriseMeDB.keywords.inv == true, "partial list has it")
check(SurpriseMe:AddKeyword("x", "bogus") == false, "unknown mode rejected")
check(SurpriseMe:RemoveKeyword("Inv", "exact") == true, "remove from one mode, any case")
check(SurpriseMeDB.exactKeywords.inv == nil and SurpriseMeDB.keywords.inv, "other mode untouched")
SurpriseMe:AddKeyword("inv", "word")
check(SurpriseMe:RemoveKeyword("inv") == true, "remove without mode")
check(SurpriseMeDB.keywords.inv == nil and SurpriseMeDB.wordKeywords.inv == nil, "removed from every mode")

print("Slash commands")
SurpriseMeDB.keywords = {}
SurpriseMeDB.wordKeywords = {}
SurpriseMeDB.exactKeywords = {}
SurpriseMe:SlashCommand("add exact inv please")
check(SurpriseMeDB.exactKeywords["inv please"], "/sm add exact <phrase>")
SurpriseMe:SlashCommand('add word "looking for group"')
check(SurpriseMeDB.wordKeywords["looking for group"], "/sm add word \"<phrase>\" strips quotes")
SurpriseMe:SlashCommand("add lfg run")
check(SurpriseMeDB.keywords["lfg run"], "/sm add <phrase> keeps all words as partial")
SurpriseMe:SlashCommand("add exact")
check(SurpriseMeDB.keywords.exact, "/sm add exact (alone) adds the word 'exact'")
SurpriseMe:SlashCommand("remove exact inv please")
check(SurpriseMeDB.exactKeywords["inv please"] == nil, "/sm remove exact <phrase>")
chat = {}
SurpriseMe:SlashCommand("test looking for group?")
check(string.find(chat[1] or "", "Would invite", 1, true), "/sm test reports a match")
chat = {}
SurpriseMe:SlashCommand("list")
local listed = table.concat(chat, "\n")
check(string.find(listed, "Whole word: looking for group", 1, true), "/sm list groups by match type")

print("")
print("Passed: " .. passed .. "  Failed: " .. failed)
if failed > 0 then os.exit(1) end
