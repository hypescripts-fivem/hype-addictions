<div align="center">

<img src=".github/assets/thumbnail-1920x1080.png" alt="hype-addictions" width="100%">

# hype-addictions

**Addictions, burner phones and street dealers for FiveM**

Players smoke, drink, vape and use cannabis, alcohol, nicotine, meth, cocaine and heroin, slowly get hooked and then live
with withdrawal, overdoses and recovery. Illegal goods are never sold over a counter: players text street dealers from a
burner phone, haggle and meet them face to face, while police test suspects and crack seized phones.
Every value can be changed live from an in-game admin panel, with no restart.

![FiveM](https://img.shields.io/badge/FiveM-cerulean-f40552?style=flat-square)
![Lua](https://img.shields.io/badge/Lua-5.4-2c2d72?style=flat-square&logo=lua)
![Frameworks](https://img.shields.io/badge/ESX%20·%20QB%20·%20QBX-auto%20detected-3b82f6?style=flat-square)
![Version](https://img.shields.io/badge/version-1.0.0-22c55e?style=flat-square)
![License](https://img.shields.io/badge/license-GPL--3.0-eab308?style=flat-square)

[Features](#features) · [Screenshots](#screenshots) · [Installation](#installation) · [Configuration](#configuration) · [Controls](#controls) · [Developers](#developers)

</div>

---

## Support

This project is free and will stay that way. If it saved you some time and you'd like to say thanks, you can buy me a coffee. Most of what comes in is passed on to stray animals, children fighting cancer and women affected by violence, so even a small coffee goes a long way.

<a href="https://buymeacoffee.com/vezironidev"><img src=".github/assets/bmc-button.svg" alt="Buy me a coffee" height="48"></a>

## Features

| | |
| --- | --- |
| **6 substances, 40+ items** | Joints, glass pipes, six bongs, four vapes, a grinder, edibles, drinks and gummies for cannabis. Beer, wine, whiskey and vodka for alcohol. Cigarettes, packs and cigars for nicotine. Meth pipes, cocaine and heroin syringes for the hard drugs. Item images and inventory guides are included. |
| **Use sessions** | Take a puff or a sip with one key and drop the joint or bottle with another. Pipes, bongs and vapes are kept and use one bag of weed per session, edibles kick in after a delay, and every product has its own animation and props. `bzzz_weeditems` props are used when installed, GTA props otherwise. |
| **Addiction & withdrawal** | Every substance has its own bar that drains over online time. Withdrawal gets worse over three stages: drunk or hunched walk, camera shake, colour filters, screen effects, coughing, scratching, vomiting and falls. Meth ends in a seizure and heroin nods players off. |
| **Overdoses & purity** | Using too much at once builds up an overdose with blurred vision and stumbling until the player passes out. Dealer drugs come in batches with a purity percentage: better stuff satisfies more, cut stuff causes coughing, nausea and faster overdoses. |
| **Treatment** | Pharmacy treatments, nicotine patches and methadone work over several doses across online time. Underground cleanses from a hidden doctor cure in one dose but can have side effects. The wrong medicine makes players sick. |
| **Burner phone** | A phone item with its own setup flow, PIN lock screen, wallpapers, messages, calls, maps, wallet, HSChat, VPN and settings. Sold without a battery or SIM card; the battery drains while the screen is on and a power bank charges it. Players can walk and drive while it is open. |
| **Dealers** | Four dealers out of the box, each with their own area, working hours, patience, products, purity range and rating. Players type orders and offers or pick ready replies. Dealers counter, get insulted by lowball offers and stop answering if pushed too far. |
| **Face to face meetings** | The dealer waits at the meet point with up to four armed guards, synced for every player. Pay, haggle again or ask questions in a cinematic subtitle dialog. Insult him, aim at him or shoot one of his crew and the whole crew opens fire, with an optional dispatch alert. |
| **Earned contacts** | New phones only know one cheap street dealer. Better dealers are unlocked through deals and referrals; the hidden doctor's number comes from heavy withdrawal, pharmacy visits or a trusted dealer. Players rate dealers after each deal. |
| **HSChat** | An underground chat app with public rooms, player owned rooms, trade listings and direct messages. Signing up needs a referral code bought from an NPC, who also hands out new dealer numbers. |
| **SIM cards, VPN & police risk** | Messages, calls and deals wear the SIM card down from fresh to used to burned, and a worn SIM makes a police tip-off more likely. A paid VPN subscription removes the risk. |
| **Talking shopkeepers** | A liquor store, a pharmacy and a phone shop. The phone shop keeper and the pharmacist haggle in the same dialog as the dealers; the pharmacist examines the player before selling a treatment and can hand over the wrong one. |
| **Breathalyzer & drug test** | Police and EMS can test a player who agrees with a reusable breathalyzer and a single-use saliva test, each with its own animated device screen. Blood alcohol rises with every sip and clears over time. |
| **HYPE OS phone forensics** | Officers crack a seized phone's PIN on a forensic laptop, typing bypass keys against the clock in a terminal drawn on the in-game screen. Wrong keys cost lives, failed attempts lock the phone for a while and suspiciously fast cracks are rejected. |
| **Admin panel** | Overview of addicted, online, withdrawing and treated players and phone / deal stats. Search online and offline players and edit their bars, counters and treatments. Substances, products, medicines, shops, dealers, HSChat and general settings apply instantly, and every tab can be reset to the config defaults. |
| **Built-in bridges** | Framework, inventory, money, target, text UI, notification and voice bridges ship inside the resource, no extra core resource needed. Dealers can be paid in cash, bank, black money or any item. |
| **Server-authoritative** | Purchases, deals, prices, distances, test results and phone cracks are validated on the server. Dealers carry no goods, and only the player who made a deal can complete it. |

## Screenshots

<table>
  <tr>
    <td width="25%"><img src=".github/assets/screenshots/01-phone-home.png" alt="Phone home" width="100%"></td>
    <td width="25%"><img src=".github/assets/screenshots/02-phone-dealer-chat.png" alt="Dealer chat" width="100%"></td>
    <td width="25%"><img src=".github/assets/screenshots/03-phone-maps.png" alt="Maps" width="100%"></td>
    <td width="25%"><img src=".github/assets/screenshots/04-phone-contacts.png" alt="Contacts" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Burner phone</sub></td>
    <td align="center"><sub>Haggling with a dealer</sub></td>
    <td align="center"><sub>Meet point on the map</sub></td>
    <td align="center"><sub>Earned contacts</sub></td>
  </tr>
  <tr>
    <td width="25%"><img src=".github/assets/screenshots/05-phone-hschat.png" alt="HSChat" width="100%"></td>
    <td width="25%"><img src=".github/assets/screenshots/06-phone-vpn.png" alt="VPN" width="100%"></td>
    <td width="25%"><img src=".github/assets/screenshots/07-phone-wallet.png" alt="Wallet" width="100%"></td>
    <td width="25%"><img src=".github/assets/screenshots/08-phone-locked.png" alt="Lock screen" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>HSChat underground network</sub></td>
    <td align="center"><sub>VPN subscription</sub></td>
    <td align="center"><sub>Wallet</sub></td>
    <td align="center"><sub>PIN lock screen</sub></td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%"><img src=".github/assets/screenshots/09-meet-haggle.png" alt="Meeting dialog" width="100%"></td>
    <td width="50%"><img src=".github/assets/screenshots/10-npc-referral.png" alt="Referral NPC" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Haggling face to face at the meet point</sub></td>
    <td align="center"><sub>Buying an HSChat referral code</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src=".github/assets/screenshots/11-breathalyzer.png" alt="Breathalyzer" width="100%"></td>
    <td width="50%"><img src=".github/assets/screenshots/12-drug-test.png" alt="Drug test" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Breathalyzer</sub></td>
    <td align="center"><sub>Saliva drug test</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src=".github/assets/screenshots/13-hackos.png" alt="HYPE OS" width="100%"></td>
    <td width="50%"><img src=".github/assets/screenshots/14-shop.png" alt="Shop" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Cracking a seized phone in HYPE OS</sub></td>
    <td align="center"><sub>Talking shopkeeper</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src=".github/assets/screenshots/15-admin-overview.png" alt="Admin overview" width="100%"></td>
    <td width="50%"><img src=".github/assets/screenshots/16-admin-players.png" alt="Admin players" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Admin overview</sub></td>
    <td align="center"><sub>Player management</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src=".github/assets/screenshots/17-admin-effects.png" alt="Effect editor" width="100%"></td>
    <td width="50%" align="center"><img src=".github/assets/screenshots/18-hud.png" alt="Addiction HUD" width="70%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Withdrawal effect editor with live preview</sub></td>
    <td align="center"><sub>Addiction HUD</sub></td>
  </tr>
</table>

## Requirements

| Type | Supported | Notes |
| --- | --- | --- |
| Required | [`ox_lib`](https://github.com/overextended/ox_lib/releases/latest), [`oxmysql`](https://github.com/overextended/oxmysql/releases/latest) | Hard dependencies |
| Server | OneSync, artifact 7290+ | Must be enabled |
| Database | MySQL 8.0+ or MariaDB 10.2+ | |
| Framework | `qbx_core`, `qb-core`, `es_extended` | Detected in this order |
| Inventory | `ox_inventory`, `ps-inventory`, `jpr-inventory`, `qb-inventory` | Detected in this order. qb style inventories need `qb-core` or `qbx_core` |
| Target | `ox_target`, `qb-target` | Optional, text UI is used otherwise |
| Text UI | `jg-textui`, `okokTextUI`, `ps-ui`, `ox_lib`, `qb-core` | Picks the first one running, else `ox_lib` |
| Notifications | `okokNotify`, `ps-ui`, `ox_lib` | Picks the first one running, else `ox_lib` |
| Voice | `pma-voice`, `saltychat` | Needed for phone calls |
| Props | `bzzz_weeditems` | Optional, for the weed props and animations |

## Installation

> [!IMPORTANT]
> The resource folder **must** be named `hype-addictions`, otherwise the item exports and NUI callbacks will not resolve.

**1. Download** or clone this repository and place it in your `resources` folder.

**2. Start it** in `server.cfg`, after its dependencies:

```cfg
ensure ox_lib
ensure oxmysql
ensure qbx_core          # or qb-core / es_extended
ensure ox_inventory      # or your inventory
ensure ox_target         # or qb-target (optional)
ensure hype-addictions
```

**3. Add the items** for your inventory (only one of them):

<details>
<summary><b>ox_inventory</b></summary>

Add the content of [`INSTALL/ox_inventory.md`](INSTALL/ox_inventory.md) to the `return { ... }` table in `ox_inventory/data/items.lua`.
Every usable item needs `consume = 0` and the `server.export` line, also items added later in the admin panel:

```lua
['hype_joint'] = {
    label = 'Joint',
    weight = 10,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Rolled and ready. 10 puffs.',
},
```

Copy `INSTALL/item-images/*.png` to `ox_inventory/web/images/`.

</details>

<details>
<summary><b>qb-inventory / ps-inventory / jpr-inventory</b></summary>

Add the content of [`INSTALL/qb_inventory.md`](INSTALL/qb_inventory.md) to `qb-core/shared/items.lua`. Usable items are registered through the framework.

```lua
hype_joint = { name = 'hype_joint', label = 'Joint', weight = 10, type = 'item', image = 'hype_joint.png', unique = false, useable = true, shouldClose = true, description = 'Rolled and ready. 10 puffs.' },
```

Copy `INSTALL/item-images/*.png` to your inventory's image folder.

</details>

**4. Database:** the tables are created on start from [`INSTALL/install.sql`](INSTALL/install.sql) while `AutoRunSQL = true`.
Run the file yourself if the database user has no `CREATE` permission.

**5. Set the language** (`en` and `tr` included, add more in `locales/`):

```cfg
setr ox:locale "en"
```

## Configuration

Everything lives in [`config/`](config). Values marked *live* are only defaults: the admin panel (`/addictionsadmin`) overrides them in the database and applies changes to all players instantly.

| File | Description |
| --- | --- |
| [`config.lua`](config/config.lua) | Bridges (`Framework`, `Inventory`, `Notifications`, `TextUI`), commands, keys, session rules, tick and save intervals, test kits and phone forensics (*live*, except the bridges, `Debug`, `AutoRunSQL` and `Commands`) |
| [`substances.lua`](config/substances.lua) | Bars, drain, withdrawal stages and overdose limits per substance (*live*) |
| [`products.lua`](config/products.lua) | Usable items: substance, amount per use, puffs / sips, animations and props (*live*) |
| [`medicines.lua`](config/medicines.lua) | Treatments, doses and side effects (*live*) |
| [`shops.lua`](config/shops.lua) | Liquor store, pharmacy and phone shop: location, ped and items (*live*) |
| [`dealers.lua`](config/dealers.lua) | Phone items, SIM wear, VPN, payment, dealers, meet points, purity and haggling (*live*) |
| [`chat.lua`](config/chat.lua) | HSChat rooms, listings and referral NPC (*live*) |
| [`effect_presets.lua`](config/effect_presets.lua) | Visual presets used by withdrawal and overdose stages |
| [`dispatch.lua`](config/dispatch.lua) | Your dispatch call for shots fired and intercepted messages, with ps-dispatch and cd_dispatch examples |
| [`server/logs.lua`](config/server/logs.lua) | Discord webhook for admin actions (server only) |

<details>
<summary><b>Example: dispatch</b></summary>

```lua
-- config/dispatch.lua, runs on the buyer's client when Dealers -> dispatch is on
return function(kind, coords)
    if kind == "messaging" then
        exports['ps-dispatch']:SuspiciousActivity()
        return
    end

    exports['ps-dispatch']:Shooting()
end
```

`kind` is `"shots"` when a dealer's crew opened fire and `"messaging"` when a message or deal without VPN got picked up.

</details>

## Controls

| Key / command | Action |
| --- | --- |
| Use an item | Start a session (smoke, drink, vape, inject, eat) or open the phone |
| <kbd>E</kbd> | Take a puff / sip |
| <kbd>X</kbd> | Drop the joint, bottle or cigarette |
| <kbd>F7</kbd> / `/addictions` | Show every addiction bar for a few seconds |
| `/addictionsadmin` | Open the admin panel (`group.admin`) |
| Target / TextUI | Talk to shopkeepers, the referral NPC and the forensic laptop |

<kbd>F7</kbd> is a key mapping players can rebind under *Settings → Key Bindings → FiveM*. The session keys are set in `General.keys`.

## Developers

| Export | Side | Description |
| --- | --- | --- |
| `useItem(event, item, inventory, slot)` | server | Item use handler for ox_inventory's `server.export` |

The bridges are open so you can adapt them to your server:

| Path | Description |
| --- | --- |
| [`frameworks/main.lua`](frameworks/main.lua) | Framework detection |
| `frameworks/<name>/sv-main.lua` | Identifier, name, job, money accounts, admin check and usable items per framework |
| `frameworks/<name>/cl-main.lua` | Dead / downed state and load, unload and job events per framework |
| [`modules/inventory/main.lua`](modules/inventory/main.lua) | Inventory detection |
| `modules/inventory/<name>/sv-main.lua` | Item count, add, remove, slots and metadata per inventory |
| `modules/target/` | ox_target / qb-target |
| `modules/textui/`, `modules/notify/`, `modules/voice/` | Text UI, notifications and phone call voice |

<details>
<summary><b>Structure</b></summary>

```
config/                  substances, products, medicines, shops, dealers, chat, dispatch, logs
shared/logic/            addiction, effects, negotiation, purity and treatment math
frameworks/              framework detection and qbx_core / qb-core / es_extended bridges
modules/                 inventory, target, text UI, notify and voice bridges
client/                  sessions, effects, HUD, phone, calls, meetings, shops, tests, HYPE OS, admin
server/                  state, sessions, dealers, phone, calls, HSChat, shops, medicine, tests, admin, validation
INSTALL/                 ox_inventory and qb-core item definitions, item images, SQL
locales/*.json           all texts (Lua and UI share the same files)
web/                     Vue 3 + TypeScript + Pinia + Tailwind (Vite)
```

</details>

<details>
<summary><b>Building the UI</b></summary>

The interface ships prebuilt in `web/dist`. To modify it, edit the Vue source in `web/` and rebuild:

```bash
cd web
pnpm install
pnpm build
```

</details>

## License

Free and open source, released under the [GNU General Public License v3.0](LICENSE).

<div align="center">
<sub>Made by <b>HypeScripts</b></sub>
</div>
