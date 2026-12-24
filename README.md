# PerUgo

PerUgo is the dice game; the same app also ships a **Sala giochi** with more
party games built on one shared platform (LAN hotspot or online room, same
protocol for every game). See [docs/GAME_CONTRACT.md](docs/GAME_CONTRACT.md)
for how a game plugs in.

> Perudo (Liar's Dice) multiplayer, on the local network or over the internet — named **PerUgo** as a joke on Ugo.

Multiplayer **Perudo** (Liar's Dice, the classic "Dudo / Calza / Palifico" game) for
Android and iOS, with **two modes**:

- **LAN / hotspot** — one phone opens a Personal Hotspot (or everyone joins the same
  Wi-Fi), one phone hosts the match, the others join by discovery. No server, no internet.
- **Online** — every phone can be anywhere: matches run on a small room server, joined
  with a 5-letter room code. The host phone can be locked, no port forwarding, no router
  configuration.

## What is in this repo

```
app/                          Flutter application (Android + iOS)
  lib/
    main.dart                 app entry, dark theme
    screens/                  home, join/discovery, game board, rules
    widgets/                  die widget (Paco = star), bid picker sheet
    net/session.dart          UI <-> transport adapter
  shared/
    perudo_engine/            pure Dart rules engine (bids, dudo, calza, palifico)
    perudo_net/               pure Dart transport: LAN (UDP discovery + WebSocket),
                              online client, and the room server itself
    perudo_protocol/          discovery packet, ports, room-code alphabet, server URL
  test/                       Flutter widget tests
scripts/build_ios.sh          macOS build script → unsigned .ipa
.github/workflows/ios-build.yml   CI job that produces the .ipa on a macOS runner
tools/make_icon.py            regenerates the Android/iOS app icon
docs/ONLINE.md                online mode: protocol, server API, homelab deployment
dist/                         built artifacts (APK)
```

## La Sala giochi

L'app si apre sul **menù dei giochi** ("Scegli un gioco"): PerUdo per primo, poi
tutta la collezione. Ogni scheda ha un'immagine, e il pulsante **?** apre il
tutorial illustrato senza dover entrare in partita. Ogni gioco ha la sua copertina, le sue
regole/tutorial in app e si gioca in entrambe le modalità — hotspot (LAN) o
online con codice stanza.

| Gioco | Giocatori | Note |
|---|---|---|
| Skull & Roses | 3–6 | bluff e offerte sui sottobicchieri |
| Coup | 2–6 | sfide, blocchi, influenze da perdere |
| Love Letter | 2–4 | sedici carte, la lettera alla principessa |
| Hanabi | 2–5 | cooperativo, vedi le carte altrui |
| Spyfall | 4–8 | luoghi, timer, la spia da trovare |
| One Night Ultimate Werewolf | 3–10 | una notte, un voto |
| Avalon | 5–10 | missioni, voti, Merlino e l'Assassino |
| Secret Hitler | 5–10 | due fazioni, cinque leggi liberali |
| Wavelength | 3–8 | indizi su una scala, squadra cooperativa |
| Codenames | 4–8 | due squadre, un capitano che dà l'indizio |
| Dixit | 3–6 | un indizio, tante illustrazioni, il narratore da indovinare |

Tutti giocabili in hotspot **e** online, ognuno con tutorial illustrato in app
(copertina, riquadro "com'è fatto il tavolo", passi numerati con emoji,
consigli, "lo sapevi?" e le regole per esteso chiuse in fondo) e animazioni; il
motore di ogni gioco è un pacchetto Dart con la sua suite di test
(`shared/games/<id>/test/`).

Come è fatto:

```
shared/party_engine/     contratto PartyGame (deal / intent / publicView / privateView)
shared/party_net/        PartyHost (LAN), PartyClient, PartyDiscovery, PartyRoomServer (online)
shared/games/<gioco>/    regole pure-Dart + test + testo regole + bot da terminale
shared/party_catalog/    catalogo dei giochi + binario del server
app/lib/games/           viste Flutter (una per gioco) + kit grafico comune
```

## How the multiplayer works

### LAN mode

| Step | Protocol |
|---|---|
| Find the host | client broadcasts `PERUDO-LAN/1-DISCOVER` on **UDP 47820**; the host answers unicast with `PERUDO-LAN/1\|host\|port\|name\|players` |
| Play | **WebSocket on TCP 47821**, JSON messages |
| Authority | the host phone owns the game state and redacts opponents' dice from every snapshot; clients only send intents |

### Online mode

| Step | Protocol |
|---|---|
| Create a room | `POST https://perugo-uforoid.ddns.net/perudo/room` → `{"code":"KQZF"}` |
| Join a room | `GET /perudo/room/KQZF` (checks it exists), then **WebSocket** `/perudo/ws?code=KQZF` |
| Play | the *same* JSON messages as LAN mode |
| Authority | the room server owns a `PerudoGame` per room; the room owner (first phone in) starts the match |

Client → host: `join`, `bid{qty,face}`, `dudo`, `calza`, `ready`, and online `start`, `next`, `restart`.
Host → client: `joined{you,owner,state}`, `state{owner,state,ready}`, `error{msg}`, `closed{msg}`.

The rules engine is the same Dart package in both modes, so there is exactly one
implementation of Perudo to get right. Details: [docs/ONLINE.md](docs/ONLINE.md).

Each client receives only its own dice until a challenge is revealed, so the phone
physically cannot leak information the player should not have.

## Rules implemented (official Perudo)

- 2–6 players, 5 dice each; last player with dice wins.
- Bid = "at least N dice of face F". Raise = more dice (any face) or same count with a higher face.
- **Paco** (face 1) is wild; you cannot open a round with Paco (except in a Palifico round).
  Raising to Paco needs the previous quantity halved (rounded up); going back to numbers needs 2×+1.
- **Dudo**: reveal; if the bid held, the doubter loses a die, otherwise the bidder does.
- The player who lost a die opens the next round; if eliminated, the next alive player to the left.
- **Palifico**: when a player loses their 4th die (2 → 1), the next round is Palifico — Paco is not
  wild, only the quantity may be raised; a player who already had their Palifico round may change
  the face. Never applied with only 2 players left.
- **Calza** (advanced, optional): any player except the one whose turn it is may claim the bid is
  *exact*; correct → gains a die (max 5), wrong → loses one. Not in Palifico rounds, not with 2 players.
- Mid-game disconnect = that player is out, the match continues.
- **Grace period**: if a phone loses the connection (screen lock, wifi blip) the seat and its dice are
  kept for 45 s; the client retries automatically and, if it gets back in time, keeps playing. After
  the grace period the player is eliminated and the match continues.
- While a player is offline the turn skips them, so the table never stalls.
- After every reveal each player taps *Continua*; when everyone still in the game confirmed, the host
  deals the next round. The host device can always force the next round.

## Build & test

```bash
cd app
flutter pub get
flutter test                                  # 8 widget tests (UI)
(cd shared/perudo_engine && dart test)        # 22 rules-engine tests
(cd shared/perudo_net && dart test)           # 5 end-to-end tests on real sockets:
                                              #   UDP discovery, join, full 4-device match,
                                              #   disconnect handling, calza over the wire
flutter build apk --release --split-per-abi   # Android
flutter build ios --release --no-codesign     # iOS (macOS + Xcode only)
```

## Install

### Android
`dist/perugo-<ver>-arm64.apk` — copy it to the phone, allow "install unknown apps",
tap it. It is signed with the Flutter debug key, which is fine for sideloading; Play Store
distribution would need your own keystore.

### iOS
iOS binaries can only be compiled on macOS with Xcode (Apple requirement) — the Linux
build host cannot produce an `.ipa`. Two ways to get one:

1. **On a Mac**: `./scripts/build_ios.sh` → `app/build/perugo-unsigned.ipa`, then install
   with Sideloadly / AltStore (free Apple ID, 7-day refresh) or open
   `app/ios/Runner.xcworkspace` in Xcode, select your team and Archive (TestFlight).
2. **Without a Mac**: push the repo to GitHub and run the *Build iOS unsigned IPA* workflow
   (Actions tab) — the `.ipa` comes out as an artifact.

## Playing

### Online (anywhere)

1. Phone A: **Gioca online** → **Crea una stanza online** → a 5-letter code appears (e.g. `KQZFA`).
2. Phones B, C, D…: **Gioca online** → type the code → **Entra nella stanza**.
3. Phone A taps **Inizia la partita** (only the phone that opened the room can start).

Anyone can be on mobile data; nothing needs to be on the same network, no port forwarding,
and phone A can lock its screen without stopping the match.

### LAN / hotspot (no internet)

1. Phone A: enable **Personal Hotspot** (Android or iOS) — or connect every phone to the same Wi-Fi.
2. Phones B, C, D…: connect to that hotspot.
3. Phone A: **Crea una partita (host)**, type your name.
4. Phones B, C, D…: **Cerca partite sulla rete** → the room appears → **Entra**.
   If nothing shows up, the host screen displays its IP address (`192.168.x.x`); type it in
   the "Indirizzo IP dell'host" field and press **Entra**.
5. The host taps **Inizia la partita** once at least 2 players are in.

Ports 47820/UDP and 47821/TCP must not be blocked by the hotspot — on stock Android and iOS
hotspots they are open. Android asks nothing extra; iOS shows the "local network" permission
prompt the first time (`NSLocalNetworkUsageDescription` is set).

## Known limits

- No turn timer: an AFK player keeps the table waiting (the host can still force the round on the
  reveal screen, and an offline player is skipped automatically).
- Discovery uses UDP broadcast; hotspots that block broadcast need the manual IP field, which is
  always shown on the host screen. A second room on the same hotspot automatically takes the next
  free TCP port (47822, 47823, …) and announces it.
- Online mode needs the room server reachable: `https://perugo-uforoid.ddns.net/perudo/health`
  should answer `{"ok":true,...}`. If the home line is down, online rooms are gone but LAN mode
  still works.
- Online rooms live in memory: a server restart drops running matches (a LAN match is unaffected).
- Tested on: Linux host (rules + transport + room-server + Flutter widget tests), Android emulator
  (a full online match played against the deployed server through nginx+TLS, plus a LAN match
  against remote clients over a forwarded port), macOS runner (same suites + iOS build).
  Not yet played on physical phones — that is the first thing to try in a real hotspot/4G.

## Docs

- [`docs/IOS.md`](docs/IOS.md) — building/signing/installing on iPhone, step by step.
- `app/shared/perudo_net/tool/bot_client.dart` — headless bot used to test a real phone that hosts
  (`dart run tool/bot_client.dart <host> <port> <name> --auto`).
