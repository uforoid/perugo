# PerUgo

> Perudo (Liar's Dice) multiplayer over the local network — named **PerUgo** as a joke on Ugo.

Multiplayer **Perudo** (Liar's Dice, the classic "Dudo / Calza / Palifico" game) for
Android and iOS. Devices find each other over the **local network**: one phone opens
a Personal Hotspot (or everyone joins the same Wi-Fi), one phone hosts the match,
the others join. No server, no internet.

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
    perudo_net/               pure Dart LAN transport (UDP discovery + WebSocket)
    perudo_protocol/          discovery packet + port constants
  test/                       Flutter widget tests
scripts/build_ios.sh          macOS build script → unsigned .ipa
.github/workflows/ios-build.yml   CI job that produces the .ipa on a macOS runner
tools/make_icon.py            regenerates the Android/iOS app icon
dist/                         built artifacts (APK)
```

## How the multiplayer works

| Step | Protocol |
|---|---|
| Find the host | client broadcasts `PERUDO-LAN/1-DISCOVER` on **UDP 47820**; the host answers unicast with `PERUDO-LAN/1\|host\|port\|name\|players` |
| Play | **WebSocket on TCP 47821**, JSON messages |
| Authority | the host phone owns the game state and redacts opponents' dice from every snapshot; clients only send intents |

Client → host: `join`, `bid{qty,face}`, `dudo`, `calza`, `ready`.
Host → client: `joined{you,state}`, `state{state}`, `error{msg}`.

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
- Tested on: Linux host (rules + sockets + Flutter widget tests), Android emulator (full match played
  against remote clients over a forwarded port). Not yet tested on physical phones — that is the
  first thing to try in a real hotspot, and the iOS build still has to be produced on macOS.

## Docs

- [`docs/IOS.md`](docs/IOS.md) — building/signing/installing on iPhone, step by step.
- `app/shared/perudo_net/tool/bot_client.dart` — headless bot used to test a real phone that hosts
  (`dart run tool/bot_client.dart <host> <port> <name> --auto`).
