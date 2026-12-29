<div align="center">

# Puppetmaster

**Run your whole bot party from one window.**

A control panel for [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk) [mod-playerbots](https://github.com/mod-playerbots/mod-playerbots) on WoW 3.3.5a.

[![Latest release](https://img.shields.io/github/v/release/weebz-slayer/puppetmaster?style=flat-square&label=release)](https://github.com/weebz-slayer/puppetmaster/releases/latest)
![WoW 3.3.5a](https://img.shields.io/badge/WoW-3.3.5a-c8aa6e?style=flat-square)
[![License: GPL v2](https://img.shields.io/badge/license-GPL--2.0-blue?style=flat-square)](LICENSE)

**[Download](https://github.com/weebz-slayer/puppetmaster/releases/latest)** · [Features](#features) · [Install](#install) · [Controls](#controls)

<br>

<img width="560" alt="Puppetmaster main panel" src="https://github.com/user-attachments/assets/b3e81993-279b-4f07-b7d6-5f91da2d5d0b" />

</div>

---

## Features

<table>
<tr>
<td width="50%" valign="top">

### Roster
Your bots, group, guild and friends in one list. Log them in, invite them, or fill a party or raid.

</td>
<td width="50%" valign="top">

### Overview
Every bot's spec, gear score, durability, bags, gold and XP in a sortable table. Search their bags to see who holds an item.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### Bot
Strategies, commands, bags and bank, spells, talents and glyphs. Save a strategy setup and reuse it across a class.

</td>
<td width="50%" valign="top">

### Orders
Attack, follow, pull, formations, raid icons and loot, sent to everyone or to one role or class. Add your own buttons.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### Raid
Click a name, then a slot. Save 10 presets with strategies and formation, and rebuild one in a click.

</td>
<td width="50%" valign="top">

### Quests
Share or abandon quests for the group, have bots accept them, or send them off to complete one.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### PvP
Rules for attacking players and duels, combat style, focus fire, and honor and arena stats.

</td>
<td width="50%" valign="top">

### Recruit
Create class bots, re-gear and level them, add an account's characters, or turn on selfbot.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### Settings
Chat hiding, auto release, stat polling, reward picker, minimap button and linked accounts.

</td>
<td width="50%" valign="top">

### GM tools
Items, icons, graveyards and teleport helpers. Shown to GM accounts only.

</td>
</tr>
</table>

---

## Mini pad

A small window for combat: pick who listens, then give the order. Your own buttons appear there too.

<div align="center">

<img width="355" alt="Puppetmaster mini pad" src="https://github.com/user-attachments/assets/5073c68d-d939-45ab-896a-698154dd5444" />

</div>

---

## Install

1. Download the `Puppetmaster` zip from the [latest release](https://github.com/weebz-slayer/puppetmaster/releases/latest).
2. Unzip it into `Interface\AddOns\`.
3. Restart the client and type `/puppet`.

You need a 3.3.5a client and an AzerothCore server running mod-playerbots. The command set is checked against module commit `43b4ac6` (15 December 2026).

---

## Controls

| Command | What it does |
|---|---|
| `/puppet` or `/puppetmaster` | Open or close the window |
| `/puppet mini` | Show the mini pad |
| `/puppet full` | Show the full window |
| `/puppet reset` | Restore size and position |
| `/puppet stop` | Cancel queued messages |

**Minimap button:** left-click for the window, right-click for the mini pad.

<div align="center">
  
<img width="307" alt="Puppetmaster icon" src="https://github.com/user-attachments/assets/83b333e9-7fb6-4248-a3a5-cda81ac0ae2d" />

</div>

**Key bindings:** open or close, attack, follow, stay, flee, pull, tank attack, summon and revive. Set them under *Game Menu → Key Bindings → Puppetmaster*.

**Window size:** use the width and height sliders, or drag the bottom right corner.

---

## Good to know

<details>
<summary><b>Server settings and limits</b></summary>
<br>

- `autogear`, `maintenance`, `addclass`, selfbot and account linking depend on your `playerbots.conf`.
- Re-gear, level up and randomize work only on `addclass` bots, out of combat.
- The module wiki lists quality re-gear (`init=green` and so on) as unreliable. The Autogear buttons on the Bot page work on any bot.
- Buying and selling need a vendor nearby, and bank actions need a banker. The guild bank is deposit only.
- **Bots: do quest** only sends bots that have the quest in their log.
- The interface is in English. Class detection works on every client language.
- Find item matches English item names. Shift-clicking an item works in any language.

</details>

<details>
<summary><b>Uninviting and logging out</b></summary>
<br>

The addon never logs a bot out on its own. A bot that leaves your group stays logged in and, by default, stays where it is until you invite it again. It is only disconnected if you press a **Log out** button (which asks first) or type `.playerbots bot remove <name>`. The server itself may log your bots out when you leave the game.

</details>

<details>
<summary><b>PvP behaviour</b></summary>
<br>

Bots in your group join a battleground when you queue as a group, accept arena team invites by themselves and switch to battleground tactics once inside. The module's `bg` strategy is meant for bots without a real player as master, so it is not offered here. "Attack players" and "Duels" are on by default in the module.

</details>

---

## License

Copyright (C) 2026 weebz-slayer. GNU General Public License v2 (see [`LICENSE`](LICENSE)).

Item and graveyard data are generated from the [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk) world database, which is licensed under the GPL.
