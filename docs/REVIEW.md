# Project review — PerUgo / Sala giochi

> **STATUS: every item below is FIXED** (version 1.5.0+7). Each section keeps the original
> finding and proof for the record; the fix is described at the end of the document under
> "What was done".

Date: 2026-12-24 · Scope: the whole repository (app, 12 game engines, transport,
the two online servers, nginx/systemd/DNS/TLS, Android and iOS packaging, CI).

**Method.** Source reading across ~39 k lines of Dart, plus proofs that were
actually executed:

- live probes against the deployed room server (`https://perugo-uforoid.ddns.net/party`);
- localhost probes on the real transport classes (real WebSockets, headless host);
- per-game fuzz/hostility suites (every legal and illegal intent, wrong types,
  100 k-char strings, ±Infinity, out-of-range ids, duplicate intents, lobby,
  post-match, unseated ids);
- random full-match simulations (400 Coup, 300 Love Letter, 200 Hanabi);
- inspection of the shipped artifacts (`apksigner`, `aapt2`), nginx, systemd.

Every finding below marked **PROVED** has an executed test or command behind it;
the rest are read-from-source and marked as such. Nothing was fixed: the repo is
byte-identical to commit `bd8d286` apart from this document.

---

## S1 — Critical: fix before the online server is used by anyone else

### 1.1 A stranger with the room code can take over any seat and read its secrets — **PROVED**

`app/shared/party_net/lib/src/party_host.dart:277-292` (same code in
`app/shared/perudo_net/lib/src/host_service.dart:235-250`).

Reconnecting is authorised by nothing but the seat id: `_onJoin` accepts
`{"t":"join","id":"<victim>"}` from any new socket while a match is running, then
does `_sockets[requestedId] = ws` and answers with `game.viewFor(requestedId)` —
the victim's private hand/role — while the real player is silently frozen out.

Seat ids are not secret: every broadcast carries `state.seats[]` with `id` and
`name`. Probe output (real WebSockets, 3-seat game, attacker joins late):

```
ATTACKER you=p1695  me={"secret":"SECRET-p1695"}     <- a seat it never owned
public seats: [anna, bruno, carla]                    <- ids are broadcast
victim inbox growth after the takeover: 0             <- the real player is cut off
```

**Fix.** Issue a random 128-bit `seatToken` on the first join, return it only in
that socket's `joined` message, store it host-side, and require it in the
reconnect branch (`if (requestedId && _tokens[requestedId] != token) reject`).
Client: keep the token in memory and send it in `_joinMessage()`. Do it in both
`party_host.dart` and `host_service.dart`.

### 1.2 Skull: the skull is public — **PROVED**

`app/shared/games/skull/lib/skull.dart:82-85` names the discs `'<seat>:f1..f3'`
and `'<seat>:s1'`, and `publicView()['pile']` (`:379-387`) ships `'id'` for every
face-down disc. Any player can tell which hidden coaster is the skull.

```
TRUTH [skull, flower, flower]
GUESS [skull, flower, flower]   <- from public pile ids [p0:s1, p1:f1, p2:f1]
```

**Fix.** Opaque per-match ids (`d0, d1, …` from a shuffled counter) or drop `id`
from the public pile and address entries by index in the `flip`/`discard` intents.

---

## S2 — High

### 2.1 Room codes are enumerable, and the WebSocket path is not throttled — **PROVED (live)**

`party_room_server.dart:205-219` looks the room up *before* checking
`isUpgradeRequest`, so a plain GET is a free oracle:
`/party/ws?code=BGNT` (exists) → **400**, `/party/ws?code=AAAA` → **404**.
Thirty bogus attempts returned thirty 404s and **no 429**: `_openSocket` never
consults `_probeHits`, only `_probeRoom` does.

24⁴ = 331 776 codes. Measured 6.7 req/s *sequential* over the internet from a
single thread, so parallel enumeration is a matter of tens of minutes. Chained
with 1.1 the sequence is: enumerate → join a live room → read any hand.

**Fix.** Apply the same throttle (or a stricter one) to `/ws`, count failures
there, and raise `kPartyRoomCodeLength` to 5–6 (24⁶ = 191 M) — or both.

### 2.2 The per-IP throttle is bypassable, and its bookkeeping leaks memory — **PROVED (live)**

nginx sends `X-Forwarded-For $proxy_add_x_forwarded_for` (appends the client
value) and `_clientIp` (`party_room_server.dart:223-228`) takes the **first**
entry, which is attacker-controlled. Live result:

```
fixed XFF, 24 creations:  201 ×20 then 429 ×4        <- the limit works
rotated XFF, 10 more:     201 ×10                    <- bypassed
```

`_createHits`/`_probeHits` (and `_miss`, which keys `'miss:$ip'` into
`_createHits`) never evict the map key, so spoofed IPs grow both maps for ever.

**Fix.** Use `X-Real-IP` (nginx sets it from `$remote_addr`) or the *last* XFF
entry; add an LRU/size cap and a periodic sweep of the throttle maps.

### 2.3 A disconnected player deadlocks most games — **PROVED for 8 engines**

The host eliminates a seat 45 s after its socket drops
(`party_host.dart:320-327`). Only **Coup, ONUW and Secret Hitler** override
`eliminate()`; the other nine engines ignore `PartySeat.out`, so when the seat
holding the turn is dropped the match stops for ever and the host keeps
broadcasting a dead table.

| game | proved state | consequence |
|---|---|---|
| Skull | `sub=placing turn=p0(out)` | nobody can place/bid/flip |
| Skull | `sub=flipping turn=p0 bidder=p0(out)` | the flip can never happen |
| Love Letter | `sub=turn turn=p0(out)` | frozen; fuzz: **184 problems / 92 of 300 matches never end** |
| Hanabi | `sub=turn turn=p0(out)` | frozen |
| Spyfall | `sub=voto`, all live seats voted | `_scrutina()` unreachable |
| Avalon | `sub=voto`, all live seats voted | vote never closes |
| Avalon | `sub=missione`, team member out | mission never closes |
| Dixit | `sub=scelta attesaScelte=1 (out)` | round never ends (same in `voto`) |
| Codenames | `sub=turno`, captain out | nobody may give a clue |
| Wavelength | `sub=stima`, all live seats estimated | round never resolves |
| Wavelength | `sub=indizio`, psychic out | clue can never be given |
| Secret Hitler | `sub=legislativa2 cancelliere(out)` | deadlock (see 2.9) |
| Secret Hitler | `sub=legislativa presidente(out)` | deadlock (see 2.9) |

**Fix (per engine, small):** override `eliminate(id)` → `super.eliminate(id)`
then re-run the phase's completion check and, if the dropped seat owned the
turn/role, advance it (Skull: cancel the open bid and pass the turn; Love Letter:
`_beginTurn(_nextActive(id))`; Hanabi: `turn = _nextSeat(id)`; Dixit: filter
`deveScegliere`/`_elettori` through `!s.out`; Codenames: promote another member
when the captain is out; Wavelength: `_tutteLeStime()` in `stima`, hand the clue
to a live seat in `indizio`; Spyfall/Avalon: re-run `_scrutina()`/`_chiudiVoto()`
and the mission check). A generic safety net also helps: the host could call a
new `PartyGame.onSeatLost(id)` hook with the same default.

### 2.4 In LAN mode any player can start or restart a running match — **PROVED**

`party_host.dart:228-244`: the guard is `ownerId != null && playerId != ownerId`,
but `ownerId` is only set in headless/online rooms (`_onJoin:298`), so on a LAN
everyone is allowed. `restart()` (`:351-355`) ignores the phase as well: a
non-owner guest reset a match in progress (`counter 1 → 0`, no error sent).

**Fix.** When `ownerId == null`, allow only `hostPlayerId` (the LAN host device);
refuse `restart` unless `game.phase == PartyPhase.over`. Mirror the rule in
`host_service.dart`.

### 2.5 The host deals matches below `minPlayers` — **PROVED**

`startGame()`/`restart()` call `game.deal()` with no `canStart` check
(`party_host.dart:345-355`): one seat alone made `phase = playing`
(`canStart=false`). Skull then throws a `StateError` on `seats.first`.

**Fix.** `if (!game.canStart) return;` in both, plus the same guard in
`host_service.dart`.

### 2.6 Spyfall: the secret location is handed to any id that is not seated — **PROVED**

`spyfall.dart:315-320` decides with `sonoSpia = playerId == spia` only, so an
unknown id falls through as `'giocatore'` and receives `luogo`
(`Actual: 'Ospedale'`). This is not theoretical: `party_session.dart:36` calls
`game.viewFor('host')` unconditionally, and `party_host.dart:63` only seats
`'host'` when `hostName != null` — so the host phone, often lying on the table,
displays the location.

**Fix.** `if (seat(playerId) == null) return const {};` at the top of
`privateView`.

### 2.7 Spyfall: the round clock freezes while a vote is open — **PROVED**

`spyfall.dart:131` returns unless `sub == 'turno'`; a player who never votes
freezes the timer (`after 1000 s: sub=voto timeLeft=360`). There is no vote
timeout.

**Fix.** Keep ticking in `voto`, or start a short vote deadline in `_accusa` and
resolve/forfeit on expiry.

### 2.8 One Night Ultimate Werewolf: the three centre cards are always villagers — **PROVED**

`onuw.dart:156-165` builds the deck with every special role first and villagers
last; `deal()` (`:187-189`) slices `sublist(0, n)` for the seats and `sublist(n)`
for the centre, so the centre is deterministic for every table size:

```
n=3 centri={villico,villico,villico} … n=10 centri={villico,villico,villico}
```

The Seer's centre peek and the Drunk's swap are therefore worthless.

**Fix.** `final mazzo = mazzoPer(seats.length)..shuffle(rng);` then slice.

### 2.9 Secret Hitler: the dead President/Chancellor blocks the legislative phase — **PROVED**

`secret_hitler.dart:548` handles the President in `legislativa` and `:557` the
Chancellor only in `legislativa2`; `eliminate` clears neither role, and `_promulga`
(`:293-300`) has no `out` check. Both paths end with `attesa` pointing at an
`out` seat and no legal move for anyone:

```
sub=legislativa2 cancelliere=p1 out=true attesa=p1   qualcunoPuoAgire → false
sub=legislativa  presidente=p0 out=true             qualcunoPuoAgire → false
```

**Fix.** In `eliminate`, clear the role and restart the election
(`voti.clear(); cancelliere = null; _prossimoPresidente(); sub = 'elezione';`)
for both `voto` and `legislativa`.

### 2.10 Avalon: the 4th mission ignores the two-fail rule — **PROVED**

`avalon.dart:297`: `fallita = votiMissione.values.any((v) => v)`. With 7+ seats
mission 4 needs **two** fail cards; the engine fails it on one (7 seats, one evil
voter → `esito: fallita`, expected `riuscita`).

**Fix.** `final serveDue = missione >= 4 && seats.length >= 7;` and compare the
count of `true` votes against it.

### 2.11 Resource limits are missing end to end — **PROVED**

- 200 000-character player name accepted → one broadcast of **200 224 bytes**,
  re-sent to every player on every action. `addPlayer` trims but does not cap.
- A single **8 MB** WebSocket frame is parsed without complaint (dart:io has no
  frame cap); the only limit is nginx's `client_max_body_size`, which does not
  apply to frames after the upgrade.
- nginx has **no** `limit_conn` / `limit_req` anywhere, `worker_connections 768`,
  and the vhost sets `proxy_read_timeout 3600s`: idle sockets can exhaust the
  reverse proxy that also serves Jellyfin and Open WebUI.
- Both systemd units run **as root** (`User=` absent) with no `MemoryMax`, no
  `RestrictAddressFamilies`, no `CapabilityBoundingSet`; the party server also
  shares the box with the media stack, so one OOM takes everything down.

**Fix.** Cap the name (say 24 chars, reject or truncate), enforce a maximum frame
size (close the socket above ~64 KB), add
`limit_conn perip 6; limit_conn addr …; limit_req zone=party burst=20 nodelay;`
in the vhost, and in both units add
`User=partygames`, `MemoryMax=512M`, `RestrictAddressFamilies=AF_INET AF_INET6`,
`CapabilityBoundingSet=`, `PrivateDevices=true`, `ProtectKernelModules=true`.

---

## S3 — Medium

1. **Release APK is signed with the Android Debug certificate — PROVED.**
   `apksigner verify --print-certs dist/perugo-1.4.0-arm64-v8a.apk` →
   `CN=Android Debug`. `build.gradle.kts:36` sets
   `signingConfig = signingConfigs.getByName("debug")`. Consequences: no Play
   Store, no upgrade path to a properly signed build without an uninstall, and
   the debug keystore is normally unencrypted. Generate a real keystore, keep it
   out of git (`key.properties` is already ignored) and use `flutter build apk
   --release` with that config.
2. **`usesCleartextTraffic="true"` app-wide** (`AndroidManifest.xml`, and a
   widget test even asserts it). LAN mode needs cleartext `ws://`, but a
   `network_security_config.xml` limited to RFC1918 ranges keeps the online path
   HTTPS-only.
3. **`intent()` throws on ±Infinity in four engines — PROVED.**
   `dixit.dart:474`, `codenames.dart:326`, `wavelength.dart:263`,
   `hanabi.dart:318` do `if (v is num) return v.toInt()`;
   `{'carta': double.infinity}` → `Unsupported operation: Infinity or NaN toInt`.
   Fix: `if (v is num) return v.isFinite ? v.toInt() : null;` (and reject
   non-integer doubles, as Hanabi's `2.7 → 2` silently does today).
4. **Coup throws on a wrong-typed target — PROVED.** `coup.dart:255`
   `args['bersaglio'] as String?` raises a cast error that the host forwards to
   the phone as an error message. Fix: `args['bersaglio']?.toString()`.
   Related, cosmetic: the hosts' `catch (e)` sends the raw Dart exception text to
   the client (`party_host.dart:264`, `host_service.dart:226`) — log it, show a
   generic Italian message.
5. **Codenames has no bound on the clue** — PROVED: `numero: 1000000` accepted
   (`tentativiTotali = 1000001`, breaking the risk model in `rules.dart:44-45`)
   and a 100 000-character clue word is echoed to every seat, while Dixit caps at
   80 and Wavelength at 60. Fix: cap the word (~40) and the number (cards left /
   9).
6. **Skull: an eliminated seat can still act — PROVED** (`_place`/`_bid`/`_flip`
   never check `out`); **a player who passed can bid again** — PROVED
   (`_nextSeat` skips only `out`, so a passer is offered the bid again and
   `_bid` has no `passed` guard). Fix: reject intents from `out` seats; skip
   `passed` seats while `sub == 'bidding'` and guard `_bid`.
7. **Wavelength: an `out` seat's estimate is accepted, published, then silently
   dropped from the mean — PROVED**; **Codenames: an `out` player can still
   reveal cards — PROVED**. Same root cause as 2.3: check `s.out` at the top of
   every intent handler.
8. **Secret Hitler's presidential powers ignore the table size — PROVED.**
   `secret_hitler.dart:447-455` gives `indaga` at 3 and `esecuzione` at 4/5 for
   every table; the 5–6 player board has Policy Peek at 3 and Investigation at
   4, and there is no peek power in the engine at all.

## S4 — Low

1. **Dixit `prossimo` needs no seat** (`dixit.dart:378`): an unseated id ends the
   reveal for the whole table — PROVED.
2. **Wavelength publishes every estimate while the round is open** (`:344`):
   `publicView()['stime']` shows `{p1: 40, p2: 40}` to everyone, so the last
   estimator can compute the mean and steer the dial — PROVED. Contradicts
   `rules.dart:23` ("scelgono in segreto"); move it behind `if (svelato)` (the
   view renders only `stimato`, so the UI is unaffected).
3. **Wavelength's psychic rotation jumps** on a dropout (`:203` uses
   `(round-1) % list.length` over the absolute round number, so the same seat can
   be psychic twice); keep a last-psychic index instead. (Read, not proved.)
4. **Assassin out in Avalon** (`:254-270`) and **votes for an `out` seat in
   Spyfall** (`:186-189`) are the same missing-`out` family (read, not proved).
5. **Certbot renewal has never been verified** (`certbot renew --dry-run` timed
   out at 400 s); the certificate is valid to 24 Mar 2027 and `certbot.timer` is
   present, but the renewal path itself is untested.
6. **The iOS build has not been green since the party refactor.** Run
   `51627300174` failed before executing a single step ("The job was not acquired
   by Runner of type hosted"): a GitHub macOS capacity failure, not a code
   failure. The workflow itself is fine but adds `permissions: {}` and SHA-pinned
   actions (`checkout`, `flutter-action`) as a supply-chain hardening step.

---

## Checked and clean

- **No credential or key material anywhere in the repo** (grep over tracked
  files); no keystore, `.env`, `.pem`; `dist/`, `screenshots/`, `*.apk`, `*.ipa`,
  `key.properties` are ignored; `.git` is 25 MB with only asset art as the
  largest tracked files.
- **Secrecy verified by JSON serialisation in every game**: Coup, Love Letter,
  Hanabi, Dixit, Codenames and Wavelength leak nothing (hands, decks, key grid,
  dial target, votes, roles); PerUdo's `toViewFor` nulls every other player's
  dice. The two exceptions are documented above (Skull ids, Spyfall unseated id).
- **Robustness fuzz** (unknown intents, `null`, wrong types, 100 k strings,
  negative/out-of-range numbers, duplicates, lobby, post-match, unseated ids):
  no throw in 11 of 12 engines; the four Infinity paths and Coup's target cast
  are the only breaches found. Full legal-intent sweeps reject illegal moves
  correctly and never reject a legal one.
- **Random full matches**: 400 Coup (2–6 players with dropouts) all finished;
  300 Love Letter with card conservation `16` on every match; 200 Hanabi all
  finished with 50 cards accounted. Love Letter's non-finish rate is the
  `eliminate` deadlock of 2.3, not a rule error.
- **Scoring/win conditions** match the rules text for Dixit (all three cases plus
  the +1 per vote received), Wavelength's distance table, Codenames, ONUW's
  tie/wolf-win, Avalon's 3-win/assassin/5-reject and Secret Hitler's two tracks.
- `deal()` is re-runnable (rematch) in all engines; the 36-card Dixit deck is
  fully accounted after a 6-player match and after a rematch.
- **Deployment**: servers bound to `127.0.0.1` only, TLS via nginx with a valid
  certificate, `NoNewPrivileges=true`, `PrivateTmp=true`, `ProtectSystem=full`,
  `ProtectHome=true`, `RestrictSUIDSGID=true`, both units enabled; no root
  listener other than nginx; `restart: always` with a 2 s backoff.

## Suggested order of work

1. **Batch A (one afternoon, protocol-shaping):** 1.1 seat tokens, 2.4 LAN
   start/restart, 2.5 `canStart`, 2.1 WS throttle + 5-letter codes, 2.2
   `X-Real-IP` + map sweep, 2.11 name/frame caps and nginx limits.
2. **Batch B (correctness, per engine):** 2.3 `eliminate` overrides for the nine
   engines (a shared test that walks every game, seats N players, eliminates the
   seat on turn and asserts some live seat has a legal move would lock it),
   1.2 Skull ids, 2.6 Spyfall leak, 2.7 vote clock, 2.8 ONUW shuffle, 2.9 Secret
   Hitler roles, 2.10 Avalon mission 4, S3.3–S3.8.
3. **Batch C (packaging/ops):** keystore + network security config, systemd
   hardening + `MemoryMax`, `permissions: {}` in the workflow, and a
   `certbot renew --dry-run` in a quiet moment.

---

## What was done (2026-12-24, version 1.5.0+7)

**Transport and server (proved again on the live deployment).**

- Seat tokens: `party_host.dart` / `host_service.dart` issue a 128-bit token at first join and
  require `id` + `token` to reconnect; a stranger is refused (`partita già iniziata o stanza
  piena`) and the real phone reclaims its seat. Clients keep `myToken` and send it.
- LAN: only the hosting device may `start`, and only the owner may `restart` — and only when the
  match is over. Matches are never dealt below `minPlayers`.
- Room codes are 5 letters (24⁵ ≈ 8 M) and the WebSocket path is throttled exactly like the room
  probe. Live check: 24 creations with a fresh spoofed `X-Forwarded-For` each → 20 × 201 then 429;
  70 bogus `/ws` probes → 429 after the budget.
- The client IP comes from `X-Real-IP` (nginx now forwards `$remote_addr` as
  `X-Forwarded-For`, dropping the client value); the throttle maps are swept every 30 s.
- Frames over 64 KB are refused; player names are capped at 24 characters (the UI already caps
  the field at 14).
- nginx: `limit_conn` 8 per peer and `limit_req` 20 r/s with a burst of 40 on both game locations,
  plus HSTS. Both services now run as the unprivileged `partygames` user with `MemoryMax=512M`,
  `RestrictAddressFamilies`, empty `CapabilityBoundingSet`, `PrivateDevices`, `ProtectClock`,
  `RestrictNamespaces`, `LockPersonality`.
- Hosts never forward a raw Dart exception to a phone; the client reports a bad certificate as
  "Certificato del server non valido" and refuses a plain-http online base URL (release builds).
- Packaging: the APK is signed with a real release key (`CN=PerUgo`, `app/android/key.properties`
  + `/root/perudo-secrets/perugo-release.jks`, both outside git), `usesCleartextTraffic` is gone
  (dart:io sockets are unaffected — verified on the emulator), `allowBackup="false"`, the workflow
  has `permissions: contents: read` and SHA-pinned actions, and `certbot renew --dry-run`
  now succeeds for all three hostnames.

**Engines (11 packages, 426 tests, all re-run by hand).**

| game | fixes |
|---|---|
| skull | opaque coaster ids (the skull is no longer readable from the public pile), `eliminate` repairs placing/bidding/flipping/discarding, `out` seats can't act, a player who passed can't re-bid, empty-seat `deal()` safe |
| coup | wrong-typed target no longer throws |
| love letter | `eliminate` folds the seat and passes the turn; `out`/unknown seats refused |
| hanabi | `eliminate` passes the turn; clue value must be a whole int; no clue to an `out` hand |
| spyfall | `privateView` returns `{}` for an unseated id (the host phone no longer sees the location); `eliminate` closes the vote; the clock runs during the vote; votes for/from `out` seats refused |
| onuw | deck shuffled before slicing (the centre is no longer three villagers); every night step has a 60 s deadline in `tick` |
| avalon | `eliminate` closes the vote and the mission; 4th mission needs two fail cards with 7+ seats; the shot passes to another live evil seat; a vanished leader hands over command |
| secret_hitler | `eliminate` clears a dead President/Chancellor and restarts the election; powers follow the table size (5–6 players: peek at 3, investigation at 4) with a new `sbircia` power + view; `out` seats can't act |
| wavelength | `eliminate` resolves `stima` and hands the clue over in `indizio`; estimates stay secret until the round resolves; the psychic rotates through live seats only; `out` seats refused; finite-int parsing |
| codenames | a vanished captain is replaced by a live team-mate; clue word ≤ 40 chars and number ≤ cards left; `out` seats refused; finite-int parsing |
| dixit | `eliminate` filters the awaited sets; `prossimo` needs a seat; finite-int parsing; `out` seats refused |

New tests: 60+ regression tests across the eleven engines, 15 transport/room-server security tests
(`party_net/test/party_security_test.dart`, `party_room_security_test.dart`), and a widget test for
the Secret Hitler peek power. Totals: engine 13 · perudo_engine 27 · perudo_net 21 · party_net 19 ·
games 426 · Flutter 97.

**Not done / accepted.** The LAN data path is inherently cleartext (`ws://` to a private IP) —
that is how hotspot play works; what changed is that nothing else in the app may use cleartext.
The iOS build still needs a GitHub macOS runner (previous attempt never acquired one).
