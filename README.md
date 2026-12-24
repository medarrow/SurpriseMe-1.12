# Surprise Me!

[![Version](https://img.shields.io/badge/version-1.4-blue)](https://github.com/medarrow/SurpriseMe-1.12)

Invites players to your group when they use one of your keywords, for **Turtle WoW** and other 1.12 clients. They whisper you "inv", they get an invite.

![The Whole word page: five keywords with Whisper, Guild, Say and Yell tick boxes, and the test box showing that "can I get an inv?" would get an invite from Whisper and Guild](screenshots/keywords.png)

<sup>Rendered from the addon's own code with the game's textures and fonts, not captured in game.</sup>

This is a fork of [cinos03/SurpriseMe-1.12](https://github.com/cinos03/SurpriseMe-1.12). It uses the same folder and saved settings, so your keywords carry over.

## What this fork changes

- **Match types**: a keyword can match anywhere in a message, only as a whole word, or only as the entire message.
- **Chat channels**: tick boxes for Whisper, Guild, Say and Yell next to every keyword.
- **Only invite while in a group** (on by default), so a keyword never starts a new group by accident.
- **Permission check**: no invite and no "You have been invited" whisper unless you're the party leader, raid leader or a raid assistant.
- **Can't-invite whisper**: tells players when you can't invite them.
- **New settings window**, laid out like Turtle's Game Options, with a box to test messages.

## Match types

| Type | Invites when | `inv` matches | `inv` doesn't match |
| --- | --- | --- | --- |
| Partial match | the keyword appears anywhere | `inv pls`, `invisible` | `hello` |
| Whole word | the keyword appears as a whole word or phrase | `inv pls`, `can I get an inv?` | `invisible` |
| Exact match | the entire message is the keyword | `inv`, ` INV ` | `inv pls`, `inv?` |

- Each type has its own keyword list. One match in any list is enough.
- Upper and lower case never matter.
- It starts with `invite`, `inv` and `raid` as partial keywords. Keywords from older versions are partial keywords too.
- New keywords, and those from older versions, only listen to whispers. A keyword with no channel ticked turns grey and does nothing.
- For Guild, Say and Yell, whole word or exact is safer: a partial `inv` also invites someone who says "invisible".

## Options

![The General page with the auto-invite, group, whisper response and can't-invite options](screenshots/general.png)

- **Only invite while in a group**: untick it to let a keyword start a new group.
- **Send whisper response**: whispers your message to each player you invite.
- **Send whisper when you can't invite**: whispers your message when you don't have invite permission or the group is full. It only answers whispers, at most once a minute per player, and never while you're alone.
- **Test a message** (bottom left): shows which channels a message would get an invite from.
- **Defaults** resets the page you're on. **Cancel** undoes everything since you opened the window. **Okay** or Esc keeps it.

If you change the can't-invite message, leave your keywords out of it. Another player's Surprise Me! could take it for a request.

### Raids

A full party is turned into a raid only when a keyword brings in a 6th player and you're the party leader. Dungeon Finder groups are never converted. Players already in your group are skipped.

## Slash commands

`/sm` and `/surpriseme` do the same.

| Command | Result |
| --- | --- |
| `/sm` | Open the settings window |
| `/sm toggle` | Turn auto-invite on or off |
| `/sm add [partial\|word\|exact] <keyword>` | Add a keyword or phrase (partial if you don't say) |
| `/sm remove [partial\|word\|exact] <keyword>` | Remove a keyword (from every list if you don't say) |
| `/sm list` | List your keywords and their channels |
| `/sm test <message>` | Check whether a message would get an invite, and why not |
| `/sm help` | List the commands |

For example, `/sm add word inv` or `/sm add exact inv please`.

## Installation

In the launcher, choose **Add Addon from Git** and use:

```text
https://github.com/medarrow/SurpriseMe-1.12.git
```

Or choose **Code → Download ZIP** and extract it into `Interface\AddOns\`. The folder must be named exactly `SurpriseMe-1.12` (GitHub ZIPs extract as `SurpriseMe-1.12-main`, so rename it). Then restart the game.

If you have the original, replace its folder with this one.

## Compatibility

- Turtle WoW and other 1.12 clients. Without Turtle's Game Options art, the window uses a plain dialog look.
- Plain Lua 5.0 and the stock 1.12 API: no ClassicAPI, SuperWoW or other DLL needed.

## Tests

The tests run outside the game with plain Lua, from the addon folder:

```powershell
lua50 tests\matching_test.lua
lua50 tests\gui_smoke_test.lua
lua50 tests\raid_conversion_test.lua
```

## Credits

- **[cinos03](https://github.com/cinos03)**: the original [Surprise Me!](https://github.com/cinos03/SurpriseMe-1.12), including the raid conversion and Dungeon Finder handling.
- **medarrow**: this fork.
- The settings window follows the layout of Turtle WoW's Game Options and uses the client's own art.

The original README is in [`docs/legacy`](docs/legacy/README.md). It allows changing and sharing the addon as long as the original author is credited.
