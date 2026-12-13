# AURU 轻量级 DHT 节点（backend）

Candy广场 已从中心化信令 hub 改为去中心化 DHT 网络。本目录是**轻量级节点**：任何人都可以多跑几台，节点之间用 libp2p Kademlia 组成 DHT，iOS 和网页端都通过它入网。

| 层 | 实现 |
|---|---|
| 表现层 | iOS SwiftUI（`AURU MUSIC/`）、Vue 3 + Vite（`web/`） |
| P2P 传输 | WebRTC DataChannel `auru-file/1`：64 KiB 分片，按 1 MiB 块边收边校验 |
| 发现 / 路由 | Kademlia DHT `/auru/kad/1.0.0`（go-libp2p-kad-dht 服务端 / js-libp2p 客户端），CID 内容寻址；GossipSub 广场频道 `auru/plaza/1` |
| 入网 | 引导节点 `GET /api/bootstrap` 提供初始节点列表；STUN（可选 TURN）辅助打洞 |

## 为什么 iOS 走节点网关

浏览器和手机都在 NAT 后面，别人拨不进来。libp2p 规定这类节点只能当 **DHT client**，路由表由可被拨入的服务端节点承载。两类终端接入方式如下：

- **网页端**跑完整的 js-libp2p：通过 WebSocket 连上节点，自己发起 `PROVIDE` / `GET_PROVIDERS`，在节点上预约 circuit-relay 槽位，这样它的 provider 记录里会带一个指向所在节点的地址。
- **iOS** 目前没有可用于生产的 Swift libp2p，所以通过节点的 `/ws` 网关接入，由节点代为执行 Kademlia 操作。iOS 仍然持有**自己的 Ed25519 libp2p 身份**（peer ID 与 js/go 算法一致），自己签名广场公告，文件也是点对点直传，节点只转发 SDP。

Kademlia 只接受“自己宣告自己”的 provider 记录（`handleAddProvider` 会忽略替别人发的记录），所以节点替 iOS **以自己的名义** `PROVIDE` 该 CID，再通过 `/auru/resolve/1.0.0` 告诉查询者当前挂在本节点、持有该 CID 的终端。查询方拿到的是“终端 peer ID + 它所在的节点”，SDP 就经由那个节点送达。

## 业务流程

1. **入网**：客户端请求 `GET /api/bootstrap`，得到节点列表（本节点加上路由表里的其他 DHT 服务端）。网页端用 wss 拨号，iOS 连接节点的 `gateway` 地址。列表会缓存在本地，节点不可达时轮换下一个。
2. **发布**：文件先算 SHA-256，CID = CIDv1(raw, sha2-256)，即 `bafkrei…`。网页端自己 `PROVIDE`；iOS 由节点代为 `PROVIDE`。同时在 GossipSub 上广播签名公告（正在听什么、分享了哪些文件、经由哪个节点可达）。
3. **发现**：`GET_PROVIDERS(CID)`。provider 是节点时调用 resolve 展开成终端；带 `/p2p-circuit` 地址的 provider 是浏览器，其 relay 节点就是信令中转。
4. **连接**：下载方生成完整的 SDP offer（非 trickle，候选收集完再发），经节点送到提供方；提供方回 answer 后建立 DataChannel 直连。
5. **传输**：`get(offset)` → `meta`（包含每 1 MiB 块的哈希）→ 二进制分片 → `end` → `done`。接收方每满一块就校验，最后再用 CID 里的整文件 SHA-256 校验。断线后从最后一个已校验块续传。

## 部署（服务器）

仓库根目录的 `deploy.sh` 负责编译、安装和服务管理（需要 root，默认安装目录 `/www/wwwroot/webtrc`）。节点二进制在开发机上编译好再提交，服务器上不用编译 Go：

```bash
./deploy.sh build backend    # 开发机：交叉编译 → backend/bin/webtrc-linux-amd64 + .src 源码指纹，然后提交
sudo ./deploy.sh install     # 服务器：安装二进制（与源码指纹不一致时才在服务器上低优先级编译）、构建 web/dist、systemd 服务（运行中则自动重启）
sudo ./deploy.sh start|stop|restart
./deploy.sh status           # 服务状态和监听端口
./deploy.sh logs [行数]      # 跟踪日志
./deploy.sh check            # 自检：本机 API、bootstrap 列表、端口、GeoIP 文件
```

本地开发用根目录的 `local.sh`（Windows 上在 Git Bash 里运行）：`./local.sh start|stop|restart|status`。它在本地编译节点并启动在 127.0.0.1:8003 / 4002，同时启动 Vite（http://127.0.0.1:5173，`/api` 代理到节点），运行文件放在 `.local/`。

域名说明：`music.webtrc.eu.cc` 走 Cloudflare 代理，承载网页、API、iOS 网关和浏览器的 libp2p wss（nginx 模板 `deploy/nginx.conf`）；默认是单节点，只有这一个域名，不对外开放其他端口。以后增加节点时才需要 `p2p.webtrc.eu.cc`（仅 DNS 记录，tcp/udp 4001），见 [deploy/p2p-domain.md](deploy/p2p-domain.md)。

## 构建与运行（本地）

```powershell
Set-Location 'C:\phpwork\music\backend'
go test ./... -count=1
go build -o server.exe .
.\server.exe -http 127.0.0.1:8003 -key .\state\node.key `
  -listen '/ip4/127.0.0.1/tcp/4002/ws' `
  -announce '/dns4/music.webtrc.eu.cc/tcp/443/wss' `
  -gateway-url 'wss://music.webtrc.eu.cc/ws' -web-dir ..\web\dist -geoip-db .\GeoLite2-City2.mmdb `
  -ip2region '.\ip2region_v4.xdb,.\ip2region_v6.xdb'
```

| 参数 / 环境变量 | 说明 |
|---|---|
| `-key` | 节点身份。首次启动时生成，之后保持不变，peer ID 由它决定。请备份并限制权限。 |
| `-listen` | libp2p 监听地址。`…/4002/ws` 只绑定本机，由 nginx 443 端口上路径 `/` 的 WebSocket 请求转发进来。多节点时再加 `/ip4/0.0.0.0/tcp/4001,/ip4/0.0.0.0/udp/4001/quic-v1`（不传该参数时的默认值包含它们）。 |
| `-announce` / `NODE_ANNOUNCE` | 对外公布的地址。浏览器只能使用 wss，节点之间互联使用源站公网 IP 的 tcp/quic（Cloudflare 不代理原始 TCP/UDP）。 |
| `-bootstrap` / `NODE_BOOTSTRAP` | 其他节点的 `/…/p2p/<peerId>` 地址，多个用逗号分隔。只有一台节点时留空。 |
| `-gateway-url` / `NODE_GATEWAY_URL` | 本节点 iOS 网关的公开 wss 地址，会出现在 `/api/bootstrap` 结果里。 |
| `-web-dir` | 可选：直接托管 `web/dist`。 |
| `STUN_URLS`、`TURN_URLS`、`TURN_REST_SECRET` | ICE 配置。TURN 采用 coturn REST 凭据，有效期 1 小时，见 `deploy/compose.yaml`。 |
| `-geoip-db`、`-trusted-proxies` | 本地 MMDB 地区查询（不调用外部服务）。回环地址默认视为可信代理。 |
| `-moderation-dir` / `MODERATION_DIR` | 广场审核文件目录，默认 `./state`（与节点身份同目录）。见下文“广场审核”。 |
| `-ip2region` / `IP2REGION_DB` | 可选：ip2region xdb 文件（IPv4、IPv6，逗号分隔），国内 IP 精确到城市。文件缺失时节点只用 GeoLite2 并在日志中提示。 |

需要放行的端口：单节点只需 443/tcp（建议只放行 Cloudflare IP 段）；多节点时再放行 4001/tcp、4001/udp。nginx 模板见 `deploy/nginx.conf`，systemd 模板见 `webtrc.service`。

### 增加一台节点

先按 [deploy/p2p-domain.md](deploy/p2p-domain.md) 让第一台监听并公布 4001，再在另一台服务器上用同样的方式启动，并设置 `NODE_BOOTSTRAP=/dns4/p2p.webtrc.eu.cc/tcp/4001/p2p/<第一台peerId>`（peer ID 可从启动日志或 `/api/bootstrap` 获取，详见 [deploy/p2p-domain.md](deploy/p2p-domain.md)）。两台节点会互相进入对方的路由表，GossipSub 会跨节点同步广场，任意节点上的 `GET_PROVIDERS` 都能查到另一台节点上的终端。客户端从 `/api/bootstrap` 自动获知新节点。

## HTTP 接口

| 路径 | 用途 |
|---|---|
| `GET /api/bootstrap` | `{"nodes":[{"peerId","addrs":[…/p2p/…],"gateway"}],"dht":"/auru/kad/1.0.0","topic":"auru/plaza/1"}`，即初始节点列表 |
| `GET /api/ice` | 给浏览器使用的 `{"iceServers":[…]}` |
| `GET /api/whoami` | `{"region":"广东-广州","geo":[23.1,113.3]}`，浏览器写进自己的公告（`geo` 是 GeoIP 城市坐标，取整到 0.1°，未知时为 null） |
| `GET /api/plaza` | 当前广场快照（调试用） |
| `POST /api/report` | App 内举报：`{"body","sig","pub"}`，`body` 为 `{"v":1,"reporter","target","reason","name","title","time"}`，以 `auru-report:` 前缀用举报人 Ed25519 密钥签名。返回 `{"ok":true,"hidden":bool}` |
| `GET /ws` | iOS 网关 WebSocket（见下文） |

## 广场审核（无需后台）

App Store 要求用户生成内容可举报、可拉黑、开发者能处理。节点用 `-moderation-dir` 目录里的三个纯文本文件完成，不需要管理界面：

| 文件 | 作用 |
|---|---|
| `reports.jsonl` | 每条举报一行 JSON（举报人、被举报人 peer ID、原因、对方昵称和歌名、时间、累计举报人数）。定期查看：`tail -n 50 state/reports.jsonl`。建议最长保留 12 个月（隐私政策中的承诺）。 |
| `banned.txt` | 永久封禁：每行一个 peer ID，`#` 后为注释。保存后 15 秒内生效，无需重启；被封禁者立即从广场移除，其公告不再接受和转发。删除该行即解封。 |
| `banned-words.txt` | 可选：每行一个词，昵称包含其中任一词的公告会被拒绝（不区分大小写）。 |

自动隐藏：24 小时内被 3 个不同用户举报的人会被自动隐藏，直到最后一次举报满 24 小时。每个举报人每小时最多 20 次举报，举报必须由举报人自己的密钥签名。拉黑只保存在用户手机上，不经过节点。

处理流程：看 `reports.jsonl` → 确认违规就把 `target` 的 peer ID 加进 `banned.txt`。多节点部署时每台节点各自读取自己的文件，封禁名单需要同步到每台（例如用 rsync 或放到共享目录）。

## libp2p 协议

| 协议 | 帧格式 | 内容 |
|---|---|---|
| `/auru/kad/1.0.0` | 标准 Kademlia | PROVIDE / GET_PROVIDERS / FIND_NODE |
| `auru/plaza/1` | GossipSub | 签名公告 `Envelope`（见下文） |
| `/auru/plaza/1.0.0` | uvarint 长度前缀 JSON | 节点返回 `[{"envelope","offline"}]`，作为新加入者的初始快照 |
| `/auru/resolve/1.0.0` | 同上 | `{"cid"}` → `{"peers":[peerId…]}`：本节点上持有该 CID 的在线终端 |
| `/auru/signal/1.0.0` | 同上 | 一条 `Signal`，回复 `{"ok":true}` 或 `{"error":"unreachable"}` |

`Signal = {from,to,node,nodeAddrs,fromNode,fromNodeAddrs,session,kind:"offer|answer|bye",sdp,hop}`。如果 `to` 挂在本节点（网关会话或直连的浏览器），节点直接投递；否则按 `node` 转发一跳。终端发出的信令，`from` 一律由节点根据已认证的连接改写，只有节点之间转发（`hop=1`）时才沿用原值。

### 广场公告

```json
{"body":"<JSON 原文>","sig":"base64 Ed25519(\"auru-plaza:\"+body)","pub":"base64 libp2p 公钥 protobuf"}
```

`body = {"v":1,"peerId","name","avatar?","region?","geo?":[lat,lon],"client":"ios|web","via":["/…/p2p/<node>"],"listening?":{"title","artist","isPlaying"},"files":[{"cid","name","size","sha256","kind":"listening|upload","mime?"}],"seq":<unix ms>,"bye?":true}`

签名覆盖 body 的原始文本，所以三种语言都不需要规范化 JSON。节点校验以下几点：签名正确；`peerId` 与公钥对应；`seq` 单调递增（防重放）且时间误差在 −5 分钟到 +1 分钟之内；每个 `cid` 确实是对应 `sha256` 的 CID；字段长度不超限。客户端每 30 秒重发一次公告；超过 90 秒没有收到新公告视为离线，再过 60 秒从广场移除。签名的 `bye` 会立即移除。iOS 网关断开时，节点会把对应条目立即标为离线。

## iOS 网关 WebSocket `/ws`

```text
S→C {"type":"challenge","nonce","node":{peerId,addrs,gateway}}
C→S {"type":"hello","publicKey":"base64 原始 Ed25519 公钥","signature":"base64 sign(\"auru-node-auth:\"+nonce+\":\"+nodePeerId)"}
S→C {"type":"welcome","peerId","region","geo?","node","routing":[DHT 路由表],"iceServers","entries":[广场]}
C→S {"type":"announce","id","envelope"}       → {"type":"announced"} | {"type":"error"}
C→S {"type":"find","id","cid"}                → {"type":"providers","id","providers":[{peerId,node,nodeAddrs}]}
C→S {"type":"signal","signal":{…}}            ← {"type":"signal","signal":{…}} | {"type":"signal-error"}
C→S {"type":"ice"} / {"type":"ping"}
S→C {"type":"plaza-update","entry"} / {"type":"plaza-remove","peerId"} / {"type":"plaza","entries"}
```

同一个 peer ID 再次登录会顶替旧会话。每个会话限速约 20 条/秒（突发 60 条）；客户端处理不过来时会被断开，重连后从完整快照恢复。

## 测试

- `go test ./...`：举报阈值自动隐藏、封禁名单和敏感词热加载、举报签名与频率限制；公告签名与防篡改、CID/peer ID 固定向量；两节点场景下 iOS 终端公告 → 跨节点 gossip → 跨节点 GET_PROVIDERS → 跨节点 offer/answer → 断线后的离线标记与 unreachable；浏览器式 DHT 客户端通过 circuit 地址 PROVIDE 后可被查到；`/api/bootstrap`。
- `web/`：`npm test`。其中 transfer 测试覆盖分片、块校验、整文件校验、断点续传和坏块拒绝；interop 测试会编译并启动真实的节点二进制，在 Node 里运行真实的 js-libp2p 网页端，再模拟一个 iOS 终端，把发布、发现、信令完整走一遍。
- iOS：`node scripts/verify-candy-connection.cjs`（Windows 下可运行的源码一致性检查；加 `--live` 会检查线上网关握手）；在 macOS 上运行 `node scripts/verify-candy-disk.cjs`（编译生产代码，验证编解码向量、签名互通和磁盘断点）和 `node scripts/verify-candy-ios.cjs`。

以上测试都不能代替真机：WebRTC 打洞、Wi-Fi 与蜂窝网络切换、对称 NAT 下的 TURN 回退，都需要两台手机加一个浏览器实测。

## TURN（可选）

`deploy/compose.yaml` 和 `deploy/coturn.conf` 用于单独部署 coturn（Linux，host 网络）。coturn 和节点要配置同一个**不提交到仓库**的 `TURN_REST_SECRET`，节点另外设置 `TURN_URLS`。凭据用户名为 `<过期时间>:<peerId|web>`，密码为 base64(HMAC-SHA1(secret, 用户名))，有效期 1 小时。需要放行 3478/udp+tcp、5349/tcp，以及 49160–49259/udp。

## 本地 IP 地区

`-geoip-db` 或 `GEOIP_DB_PATH` 指向 GeoLite2-City MMDB 文件；`-ip2region` 指向 ip2region 的 xdb 文件。
国内 IP 显示 `省份-城市`（如 `广东-深圳`，直辖市只显示 `北京`），国外 IP 显示 `国家-城市`，查不到时显示 `地区未知`。
坐标取整到 0.1°。不会把 IP 发给外部服务，广场里只出现大致地区。

- 国内 IP 先查 ip2region（名称更准，GeoLite2 对很多国内网段只给出“中国”）；坐标来自内置的
  `internal/geoip/cn_places.go`（`scripts/gen-cn-places.py` 生成，覆盖 ip2region 的全部省市）。
  ip2region 只知道省份时，若 GeoLite2 在同一省份查到了城市就用它，否则落在省会。
- 国外 IP、ip2region 查不到的 IP 用 GeoLite2。

更新数据库：`scripts/update-geoip.sh [all|geolite|ip2region]`，下载到 `backend/`。GeoLite2 需要免费的
MaxMind 账号（`MAXMIND_ACCOUNT_ID`、`MAXMIND_LICENSE_KEY`，环境变量或 `/etc/webtrc.env`）。之后
`sudo ./deploy.sh install` 把有变化的数据库复制到安装目录并重启；仓库里没有 ip2region 文件时 install 会自动下载。

## iOS 1.0.8 (2) 头像审核

先部署本分支编译的 Go 节点。旧版预编译文件不提供审核 API。保持现有节点身份、参数和 state 目录。仅公开反向代理的 /api/ 和 /ws 服务，禁止把 state 设为静态目录。GET /api/avatars 成功时返回已批准的摘要数组，空数组为正常状态。POST /api/avatars 仅接收近期签名的 96×96 JPEG。请限制上传速率，保留现有不记录真实访客 IP 的配置。

用服务进程的用户执行以下命令。若自定义过 -moderation-dir，按实际路径设置 MODERATION_DIR。多个节点需同步 approved 目录。无需重启即可生效。

    export MODERATION_DIR=/www/wwwroot/webtrc/backend/state
    bash backend/review-avatar.sh list

通过受控的内部连接查看列出的待审图。核对是否违反社区规则、涉嫌侵犯他人权利或含有不适合公开的个人信息。每张图片只选择以下一个操作，将示例路径替换为 list 输出的相对路径。

    bash backend/review-avatar.sh approve pending/PEER-DIGEST.jpg
    bash backend/review-avatar.sh reject pending/PEER-DIGEST.jpg

两项操作均删除审阅副本。批准命令返回摘要，请在受限的审核记录中保留与举报目标对应的摘要以便撤销。撤销命令为 `bash backend/review-avatar.sh revoke DIGEST`。节点在线时每 15 秒清理超过七天的待审图。每个身份最多一张，队列上限为 512。拒绝或过期后用户可再次选图。iOS 每 30 秒刷新审批，审核不可用时只显示昵称首字。照片未获批准不影响听歌分享。

上线前在两个新版客户端验证更新规则、默认关闭分享、未审不显示、批准后显示、撤销后隐藏、举报拉黑和关闭分享。iOS 仅显示声明 ios-v2 且文件列表为空的听歌动态，排除旧客户端及网页版动态。客户端版本标记本身不是身份证明，头像还需通过独立摘要校验。
