# Surprise Me! 1.12 - Auto-Invite Addon for TurtleWoW

[![Version](https://img.shields.io/badge/version-1.4-blue.svg)](https://github.com/cinos03/SurpriseMe-1.12)
[![WoW Version](https://img.shields.io/badge/WoW-1.12-orange.svg)](https://turtle-wow.org/)

**Surprise Me!** is a World of Warcraft 1.12 addon designed for TurtleWoW that automatically invites players to your group when they whisper specific keywords. Perfect for raid leaders, dungeon groups, or anyone who frequently forms groups!

## 🌟 Features

- **Automatic Invitations**: Instantly invite players who use one of your keywords
- **Keyword Management**: Add, remove, and customize trigger words
- **Three Match Types**: Partial (anywhere in the message), Whole word, or Exact (the entire message must be the keyword), each with its own keyword list
- **Chat Channels**: Tick boxes next to each keyword choose where it is listened for: Whisper (the default), Guild, Say and Yell
- **Whisper Responses**: Optionally send automatic responses when inviting players, or when you can't invite them
- **Group Only**: By default nobody is invited while you are alone, so a keyword never starts a new group
- **Smart Group Management**: Converts a party to a raid only when inviting a 6th player (a full 5-man dungeon group stays a party)
- **User-Friendly GUI**: Configuration window laid out like Turtle WoW's Game Options, with a page per match type and a box to test messages
- **Slash Commands**: Full command-line interface for power users
- **Duplicate Prevention**: Won't invite players already in your group
- **TurtleWoW Optimized**: Built specifically for the TurtleWoW 1.12 client

## 📦 Installation

1. Clone or download this repo. The addon folder **must** be named `SurpriseMe-1.12` (GitHub ZIP extracts as `SurpriseMe-1.12-main` — rename it).
2. Place that folder in your `Interface\AddOns\` directory
3. The path should look like: `Interface\AddOns\SurpriseMe-1.12\`
4. Confirm these files are inside that folder: `SurpriseMe-1.12.toc`, `SurpriseMe-1.12.lua`, `SurpriseMe-1.12-GUI.lua`
5. Restart World of Warcraft or reload your UI (`/reload`)

## 🚀 Quick Start

1. **Load the addon** - You'll see a message in chat when it's loaded
2. **Open settings** - Type `/surpriseme` or `/sm` to open the configuration GUI
3. **Enable the addon** - Check the "Enable Surprise Me!" checkbox
4. **Configure keywords** - The addon comes with default keywords: "invite", "inv", "raid"
5. **Start inviting** - Players who whisper any of your keywords (or say them in a channel you ticked) will be automatically invited!

## ⚙️ Configuration

### GUI Configuration
Open the configuration window with `/surpriseme` to access:

- **General**: Enable/disable, only invite while in a group, whisper response and its message, can't-invite whisper and its message, debug messages
- **Keywords > Partial match / Whole word / Exact match**: one page per match type to add and remove its keywords
- **Test box** (bottom): type a message to see from which channels it would get an invite
- **Defaults** resets the page you are on; **Cancel** undoes everything changed since the window opened; **Okay** (or Escape) keeps the changes

### Match Types
| Type | Invites when | `inv` matches | `inv` does not match |
|------|--------------|---------------|----------------------|
| Partial match | the keyword appears anywhere | `inv pls`, `invisible` | `hello` |
| Whole word | the keyword appears as whole word(s); punctuation ignored | `inv pls`, `can I get an inv?` | `invisible` |
| Exact match | the entire message is the keyword (case and extra spaces ignored) | `inv`, ` INV ` | `inv pls`, `inv?` |

A message gets an invite if it matches any keyword in any list, in a channel ticked for that keyword. New keywords, and keywords saved by older versions, listen to whispers only. A keyword with nothing ticked is greyed out and does nothing.

### Default Keywords
The addon comes pre-configured with these keywords:
- `invite`
- `inv` 
- `raid`

### Default Response Message
> "You have been invited to the group!"

### Default Can't Invite Message
> "Sorry, I can't add anyone to the group right now."

Sent to players who whisper a keyword while you lack invite permission or the group is full, at most once a minute per player. Keywords in guild chat, say or yell get no such reply, and nothing is sent while you are alone.

## 💬 Slash Commands

| Command | Description |
|---------|-------------|
| `/surpriseme` or `/sm` | Open configuration GUI |
| `/surpriseme toggle` | Enable/disable auto invite |
| `/surpriseme add [partial\|word\|exact] <keyword>` | Add a keyword or phrase (default: partial) |
| `/surpriseme remove [partial\|word\|exact] <keyword>` | Remove a keyword (default: from every match type) |
| `/surpriseme list` | List all keywords, grouped by match type |
| `/surpriseme test <text>` | Check from which channels a message would get an invite |
| `/surpriseme help` | Show available commands |

### Examples
```
/sm add lfg                    # Add "lfg" as a partial keyword
/sm add word inv               # "inv" as a whole word only (not "invisible")
/sm add exact inv please       # Only the exact message "inv please"
/sm remove inv                 # Remove "inv" from every match type
/sm toggle                     # Toggle addon on/off
/surpriseme add "looking for group"  # Add multi-word phrase
```

## 🛡️ Smart Features

### Automatic Raid Conversion
A 5-player party is left as a party (so Dungeon Finder groups keep working). The addon converts to a raid only when you invite a 6th player via a keyword, and only if you are the party leader and Dungeon Finder / meeting-stone queue is not active.

### Duplicate Protection
The addon checks if a player is already in your group before sending an invitation, preventing spam and errors.

### Case-Insensitive Matching
Keywords work regardless of capitalization - "INVITE", "invite", and "InViTe" all work the same. Characters such as `?` and `.` in keywords are matched literally.

### Keyword Flexibility
Add any keywords you want:
- Single words: `inv`, `raid`, `dungeon`
- Abbreviations: `lfg`, `lfm`, `lf1m`
- Phrases: `looking for group`, `need invite`

## 🔧 Technical Details

- **Compatible with**: World of Warcraft 1.12 (TurtleWoW)
- **Saved Variables**: Configuration persists between sessions
- **Memory Usage**: Lightweight and efficient
- **Event-Driven**: Only processes chat when addon is enabled

## 📋 Use Cases

### For Raid Leaders
- Set keywords like "raid", "mc", "bwl", "aq40"
- Enable whisper responses to acknowledge invitations
- Let the addon handle invites while you focus on organization

### For Dungeon Groups
- Use keywords like "sm", "scholo", "strat", "dm"
- Quickly fill groups without manual invitation management

### For Social Groups
- Keywords like "guild run", "social", "chill"
- Build communities with automatic group formation

## ⚠️ Important Notes

- **Leader/Assistant Required**: You must be party leader, raid leader or raid assistant to invite players. Without that, no invite and no "invited" whisper is sent
- **Chat Channels**: The addon responds to whispers, and to guild chat, say and yell for keywords you ticked them for; not to party, raid or numbered channels
- **Manual Override**: You can still invite players manually - the addon doesn't interfere
- **Privacy**: The addon only reads whispers, guild chat, say and yell, and only to look for your keywords

## 🐛 Troubleshooting

### Common Issues

**Addon not working?**
- Make sure it's enabled: `/surpriseme toggle`
- By default it only invites while you are in a group: untick "Only invite while in a group" to start groups with it
- Check if you're group leader or have assist
- Verify the addon loaded: Look for the load message in chat

**Keywords not triggering?**
- Check keyword list: `/surpriseme list`
- Ensure keywords are added correctly
- Try `/reload` to refresh the addon

**GUI not opening?**
- Type `/surpriseme` or `/sm`
- Wait a moment after login for addon to fully load
- Try `/reload` if the issue persists

### Debug Mode
For troubleshooting, tick **Show debug messages** on the General page. Chat then shows which keyword (and match type) triggered each invite.

## 🤝 Contributing

Found a bug or have a feature request? 

1. Check existing issues first
2. Create a detailed bug report or feature request
3. Include your WoW version and addon version
4. Provide steps to reproduce any issues

## 📄 License

This addon is provided as-is for the TurtleWoW community. Feel free to modify and redistribute while keeping credit to the original author.

## 🙏 Credits

- Built for the amazing TurtleWoW community
- Inspired by classic raid leading challenges
- Thanks to all beta testers and contributors

---

**Happy Raiding!** 🐢⚔️

*For support, updates, and community discussion, visit the TurtleWoW forums or discord.*
