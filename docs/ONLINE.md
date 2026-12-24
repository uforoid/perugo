# PerUgo online mode — server side

PerUgo plays without a server when the phones share a hotspot. **Online mode** adds a
second, independent path: every phone reaches a small room server over the internet, so
players can be anywhere (4G, another city, another country).

Both modes ship in the same app and the same rules engine. The LAN path is untouched:
UDP discovery + a WebSocket served by the host phone.

## How a match runs online

```
phone A                   nginx (443, TLS)            perudo_server             phone B
   |  POST /perudo/room  -------->  proxy  ---->  creates room "KQZF"  <--- GET /perudo/room/KQZF  |
   |  <--- 201 {"code":"KQZF"}                                          |                       |
   |  WS /perudo/ws?code=KQZF ------>  proxy  ---->  room KQZF (HostService, headless)          |
   |                                                <-- WS /perudo/ws?code=KQZF  ---------------|
   |  <========= the same JSON protocol used in LAN mode (join/bid/dudo/calza/ready) =========> |
```

* The room server is the **authoritative host**: it owns a `PerudoGame` per room and sends
  each phone its own redacted view. No phone needs to stay awake, unlocked or reachable.
* A room is created by `POST /perudo/room`, which returns a 5-letter code from an alphabet
  without look-alike letters (`I`, `O`, `0`, `1` are excluded).
* The phone that created the room is its **owner**: only it can start the match, force the
  next round or start another one. If the owner leaves, ownership passes to a phone still
  in the room, so the room never gets stuck.
* Rooms live in memory only. An empty room is dropped after 10 minutes, and any room after
  6 hours. Max 200 rooms; codes are never reused while a room is alive.
* Guess-throttling: 20 room creations per IP per minute, 60 probes per minute, and a
  failed code guess burns probe quota so a code cannot be brute-forced.

## HTTP API (all under `/perudo`)

| Method | Path | Answer |
|---|---|---|
| `GET` | `/health` | `{"ok":true,"rooms":N,"created":M,"expired":K}` |
| `POST` | `/room` | `201 {"code":"KQZF","players":0,"phase":"lobby","canJoin":true}` |
| `GET` | `/room/<CODE>` | `200 {...}` or `404 {"error":"stanza non trovata"}` |
| `GET` | `/ws?code=<CODE>` | WebSocket upgrade → the game protocol |

Errors are JSON with an Italian `error` string, because the app shows them straight to the
player.

## Deployment on the homelab (Debian, 192.168.1.99)

Already set up; here is exactly what exists, so it can be rebuilt or moved:

| Piece | Where |
|---|---|
| Binary | `/opt/perudo-server/perudo_server` (`dart compile exe bin/perudo_server.dart -o …`) |
| Service | `perudo-server.service` (systemd, `PERUDO_PORT=47830`, `PERUDO_BIND=127.0.0.1`, `Restart=always`) |
| nginx vhost | `/etc/nginx/sites-available/perugo-uforoid.conf` → `proxy_pass http://127.0.0.1:47830`, WebSocket `Upgrade/Connection`, `proxy_read_timeout 3600s` |
| TLS | Let's Encrypt cert for `perugo-uforoid.ddns.net` (certbot + `certbot.timer` for renewal) |
| DNS (public) | No-IP hostname `perugo-uforoid.ddns.net`, updated by `ddclient` (hostname added to the host list in `/etc/ddclient.conf`) |
| DNS (LAN) | Pi-hole override in `/etc/pihole/pihole.toml` → `192.168.1.99 perugo-uforoid.ddns.net`, so phones at home get the LAN path with the same valid certificate |
| Host entry | `/etc/hosts` on the server maps the name to `192.168.1.99` (the router has no NAT hairpin, so the public IP would answer with the router's own certificate) |

### Rebuild / redeploy after a code change

```bash
export PATH=/root/tools/flutter/bin:$PATH
cd /root/perudo/app/shared/perudo_net
dart pub get
dart compile exe bin/perudo_server.dart -o /opt/perudo-server/perudo_server
systemctl restart perudo-server
curl -s http://127.0.0.1:47830/perudo/health
```

## Pointing the app at a different server

The base URL is compiled in, but overridable:

```bash
flutter build apk --release --dart-define=PERUDO_SERVER=https://perugo-uforoid.ddns.net/perudo
flutter build apk --release --dart-define=PERUDO_SERVER=http://10.0.2.2:47830/perudo   # emulator vs local server
```

Any https host works as long as it proxies `/perudo/` to the room server and terminates TLS
with a certificate the phone trusts (public CA).

## Verifying a deployment

```bash
# 1. HTTP + TLS through the public path
curl -s https://perugo-uforoid.ddns.net/perudo/health

# 2. a whole match through the real stack, using the app's own client code
cd /root/perudo/app/shared/perudo_net
dart run tool/online_check.dart https://perugo-uforoid.ddns.net/perudo 3
#    → room created: ZEDS / guest start refused / MATCH OVER ... / winner ... / OK

# 3. join a room opened by a phone (drives the UI match from the terminal)
dart run tool/online_join.dart KQZF Anna https://perugo-uforoid.ddns.net/perudo 60
```

`online_check.dart` checks: room creation, code format, owner flag, that a guest cannot
start, a complete match to a winner, that every client agrees on the winner, and a restart.


## La Sala giochi (party games) sullo stesso server

Accanto a PerUdo gira un secondo servizio, che ospita tutti gli altri giochi
della Sala giochi. Stesso hostname, percorso diverso:

| Pezzo | Dove |
|---|---|
| Binario | `/opt/perudo-server/party_server` (`dart compile exe bin/party_server.dart`) |
| Servizio | `party-server.service` (systemd, `PARTY_PORT=47850`, `PARTY_BIND=127.0.0.1`) |
| nginx | `location /party/` nel vhost `perugo-uforoid.conf` → `proxy_pass http://127.0.0.1:47850` |
| API | `GET /party/health`, `POST /party/room?game=<id>` → `{"code":"QEHT",...}`, `GET /party/room/<CODE>`, `GET /party/ws?code=<CODE>` |
| App | base URL `https://perugo-uforoid.ddns.net/party` (override: `--dart-define=PARTY_SERVER=...`) |

Ogni gioco è un pacchetto a sé (`shared/games/<id>/`) e il server li conosce
tramite il catalogo (`shared/party_catalog/`): aggiungere un gioco non tocca il
trasporto.

Ricompilare dopo una modifica:

```bash
export PATH=/root/tools/flutter/bin:$PATH
cd /root/perudo/app/shared/party_catalog
dart compile exe bin/party_server.dart -o /opt/perudo-server/party_server
systemctl restart party-server
curl -s http://127.0.0.1:47850/party/health
```

Verificare una partita online da terminale (Skull come esempio):

```bash
CODE=$(curl -s -X POST "https://perugo-uforoid.ddns.net/party/room?game=skull" | python3 -c "import sys,json;print(json.load(sys.stdin)['code'])")
cd /root/perudo/app/shared/games/skull
dart run tool/skull_bot.dart online $CODE Ugo https://perugo-uforoid.ddns.net/party
```


## Security notes (transport)

* Each seat gets a random 128-bit **seat token** when it joins. Reconnecting
  requires the seat id *and* the token, so reading the seat ids out of a
  broadcast is not enough to take a seat over (`party_host.dart`,
  `host_service.dart`).
* Room codes are 5 letters (24⁵ ≈ 8 M combinations) and **both** the room probe
  and the WebSocket path are throttled per peer; the client IP comes from
  `X-Real-IP` (or the last `X-Forwarded-For` entry), never from the value the
  client itself sent.
* Frames above 64 KB are refused, player names are capped at 24 characters, and
  a table below `minPlayers` is never dealt.
* `start` / `restart` come from the room owner (online) or the hosting device
  (LAN); a guest cannot reset a running match, and `restart` needs the match to
  be over.
* The online base URL must be `https://`. A plain-http base is refused unless
  the build sets `--dart-define=ALLOW_INSECURE_ONLINE=true` (development only).
* nginx caps idle connections per peer (`limit_conn`) and paces requests
  (`limit_req`) for the two game locations; both services run as the
  unprivileged `partygames` user with `MemoryMax=512M` and
  `RestrictAddressFamilies=AF_INET AF_INET6`.
