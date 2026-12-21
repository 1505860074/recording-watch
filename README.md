# recording-watch

<!-- pm:begin -->
> **项目状态**：进度、功能台账与目录说明统一维护在 `.pm/`（由 pm 管理）。速查 `pm show` · 结构 `pm tree`
<!-- pm:end -->


**Auto-convert screen recordings to MP4, skip in-progress recordings, and prune old videos — silently, in the background.**

![License](https://img.shields.io/badge/license-MIT-green.svg)
![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20GNOME-blue.svg)
![Python](https://img.shields.io/badge/python-3.8%2B-3776AB.svg)
![Dependencies](https://img.shields.io/badge/deps-ffmpeg%20only-orange.svg)
![Scan interval](https://img.shields.io/badge/scans%20every-5s-success.svg)

GNOME's built-in screen recorder (`Ctrl+Shift+Alt+R`) saves `.webm` files that many chat apps, editors, and phones refuse to play. Doing `ffmpeg` by hand every time is annoying, and cron jobs happily convert half-written recordings or delete the file that is still recording.

`recording-watch` is a tiny single-file background daemon that fixes that once and for all:

- 🎬 **WebM → MP4 automatically** — H.264 video + AAC audio, playable everywhere
- 🛡️ **Never touches an active recording** — two independent safety checks
- 🧹 **7-day retention built in** — deletes old videos of any common format
- ⚡ **Fast** — converts a 33s 3440×1440 GNOME recording in ~2 seconds
- 🪶 **Zero Python dependencies** — standard library + `ffmpeg` only
- 🔁 **Runs on boot** — systemd user service + lingering, no terminal needed
- 💤 **Low priority** — `Nice=10` and idle I/O scheduling, never fights your desktop

---

## The problem

```
GNOME recorder  ──▶  ~/Videos/Screencasts/Screencast from ....webm
                                                        │
                         ┌──────────────────────────────┤
                         ▼                              ▼
              Chat apps can't play it        Old recordings pile up
              Manual ffmpeg every time        Disk slowly fills up
```

With `recording-watch`:

```
                        every 5 seconds
                             │
                             ▼
┌─────────────────────────────────────────────────────────────┐
│                  recording-watch (systemd)                  │
│                                                             │
│  1. Scan recordings folder                                  │
│  2. Delete videos older than 7 days (skip open files)       │
│  3. For each .webm:                                         │
│       • still open by a process?      → skip                │
│       • size/mtime changed since last scan? → skip          │
│       • already has a .mp4?           → skip                │
│       • otherwise: ffmpeg → temp .part → atomic rename      │
│         (preserve original timestamp, then remove .webm)    │
└─────────────────────────────────────────────────────────────┘
```

Example log:

```text
[2026-12-15 22:24:46] Started: dir=/home/pc/视频/录屏 interval=5s retention=7d
[2026-12-15 22:24:46] Converting: 录屏 2026-12-15 21-26-45.webm
[2026-12-15 22:24:48] Converted: 录屏 2026-12-15 21-26-45.webm -> 录屏 2026-12-15 21-26-45.mp4
[2026-12-15 22:25:03] Deleted video (8.1 days old): old-demo.mkv
```

---

## Features

| Feature | How it works |
|---|---|
| **Active recording protection** | A file is skipped if **any process has it open** (`/proc/*/fd`), **and** its size + mtime must stay unchanged across two consecutive scans (5s apart by default). Both checks must pass. |
| **Safe conversion** | Writes to a hidden `.*.mp4.part` file first, then atomically renames it. A failed or interrupted conversion never leaves a broken `.mp4`. Stale `.part` files are cleaned on the next scan. |
| **Broad compatibility** | Transcodes to `libx264` + `aac` + `yuv420p` + `faststart`, instead of remuxing VP8 (which MP4 containers/players often reject). |
| **No frame duplication** | GNOME WebM uses a 1 ms timebase; `-fps_mode passthrough` avoids ffmpeg misreading it as a huge frame rate. |
| **Timestamp preservation** | The MP4 keeps the original recording mtime, so retention counts from capture time, not conversion time. |
| **Safe cleanup** | Only known video extensions are deleted, symlinks and open files are skipped, retention is configurable, and original files are never overwritten. |
| **Single instance** | `flock` lock file prevents two daemons from racing. |
| **Locale-aware default folder** | Detects `~/视频/录屏` (Chinese locale) and `~/Videos/Screencasts` (English locale), or set `RECORDING_WATCH_DIR`. |
| **Boot autostart** | Installs as a systemd user service and enables `loginctl` lingering so it runs even before you log in. |

### Why not just `cron` + `ffmpeg`?

| | `cron` + `ffmpeg` | `recording-watch` |
|---|---|---|
| Active recording detection | ❌ converts half-written files | ✅ open-fd + stable-size checks |
| Crash safety | ❌ leaves broken `.mp4` | ✅ temp file + atomic rename |
| Wrong timestamps | ❌ converted files look "new" | ✅ preserves capture mtime |
| Old-file cleanup | separate script | ✅ built in, skips open files |
| Logs | scattered | ✅ `journalctl --user -u recording-watch -f` |
| Dependencies | bash + cron + ffmpeg | Python 3.8+ stdlib + ffmpeg |

---

## Quick start

**Requirements:** Linux with systemd user services, Python 3.8+, and `ffmpeg` (with `libx264`).

```bash
# 1. Install ffmpeg if you don't have it
sudo apt install ffmpeg

# 2. Clone and install (idempotent)
git clone git@github.com:1505860074/recording-watch.git
cd recording-watch
./install.sh
```

That's it. `install.sh` installs:

| File | Destination |
|---|---|
| `recording-watch` | `~/.local/bin/recording-watch` |
| `recording-watch.service` | `~/.config/systemd/user/recording-watch.service` |
| systemd enable + restart | starts now and on boot/login |
| `loginctl enable-linger $USER` | boot autostart before login (may ask for `sudo` once) |

Record with GNOME's `Ctrl+Shift+Alt+R`, stop recording, and wait up to 5 seconds — your `.mp4` is ready next to the `.webm`.

### Check it's running

```bash
systemctl --user status recording-watch
journalctl --user -u recording-watch -f
```

### Uninstall

```bash
./uninstall.sh
```

Recordings are never removed by the uninstaller.

---

## Configuration

All settings are environment variables, with sensible defaults:

| Variable | Default | Description |
|---|---|---|
| `RECORDING_WATCH_DIR` | Auto-detected: `~/视频/录屏` or `~/Videos/Screencasts` | Folder to watch |
| `RECORDING_WATCH_INTERVAL` | `5` | Seconds between scans |
| `RECORDING_WATCH_RETENTION_DAYS` | `7` | Delete videos older than this many days |
| `RECORDING_WATCH_LOCK` | `$XDG_CACHE_HOME/recording-watch.lock` (or `~/.cache/...`) | Lock file to prevent duplicate instances |

To override for the systemd service:

```bash
systemctl --user edit recording-watch
```

```ini
[Service]
Environment=RECORDING_WATCH_DIR=/path/to/recordings
Environment=RECORDING_WATCH_INTERVAL=5
Environment=RECORDING_WATCH_RETENTION_DAYS=7
```

```bash
systemctl --user restart recording-watch
```

### Run manually (foreground)

```bash
RECORDING_WATCH_DIR=/path/to/recordings ./recording-watch
```

---

## Compatibility

- **Tested on:** Ubuntu 24.04, GNOME Shell 46 (X11), Python 3.12, ffmpeg 6.1
- **Should work on:** most Linux desktops with a GNOME-style recordings folder
- **Not supported:** Windows / macOS (uses `/proc` for open-file detection)
- **Codecs:** works with GNOME's VP8/WebM recordings; audio is converted to AAC when present

---

## FAQ

**Why transcode instead of `ffmpeg -c copy`?**
GNOME records VP8 in WebM. MP4 containers and many players reject VP8, so `-c copy` fails or produces files that won't play. Transcoding to H.264/AAC produces an MP4 that works nearly everywhere.

**How do you avoid converting an active recording?**
Two independent checks: (1) the file must not be held open by any process (GNOME's recorder keeps the file open while writing), and (2) its size and mtime must be identical on two consecutive scans. A file is converted only when both checks pass and no `.mp4` with the same name exists.

**Does it record audio?**
`recording-watch` preserves audio if the WebM has an audio track (converted to AAC). GNOME's built-in recorder currently records video only, which is fine — the MP4 simply has no audio track.

**What happens if conversion fails?**
The `.webm` is kept, the partial file is deleted, the error is logged, and it is retried only if the source file changes. The original recording is never lost.

**Will it delete something I still need?**
Only files in the watched folder with a known video extension, older than the retention period (default 7 days), and not currently open. Set `RECORDING_WATCH_RETENTION_DAYS=30` if you want a longer window.

**Does it survive reboot?**
Yes — after `./install.sh`, the user service is `enabled`, and with lingering (`loginctl show-user $USER -p Linger` → `Linger=yes`) it starts at boot even before login.

---

## Project files

```text
recording-watch/
├── recording-watch          # single-file Python daemon
├── recording-watch.service  # systemd user unit
├── install.sh               # idempotent installer
├── uninstall.sh             # clean uninstaller
├── LICENSE                  # MIT
└── README.md
```

## Contributing

Issues and pull requests are welcome. If this tool saved you some time or disk space, a ⭐ on GitHub helps others find it!

## License

[MIT](LICENSE) © 2026 recording-watch contributors

---

# 中文说明

**自动把录屏转成 MP4、排除正在录制的文件、自动清理 7 天前的旧视频。**

GNOME 自带录屏（`Ctrl+Shift+Alt+R`）输出 `.webm`，很多聊天软件和手机不方便直接播放；手动 `ffmpeg` 又麻烦，而且定时任务容易转换到“还没录完”的文件。

`recording-watch` 是一个单文件后台小工具，每 **5 秒**扫描一次录屏目录：

- 🎬 录制完成的 `.webm` 自动转成兼容性最好的 H.264 + AAC `.mp4`
- 🛡️ 正在录制的视频绝不触碰：**进程仍打开该文件** 或 **连续两次扫描大小/修改时间有变化** 都会跳过
- 🧹 超过 7 天的所有常见格式视频自动删除，仍被占用的文件不会删
- ⏱️ 保留原视频的修改时间，7 天从录制时间算起，不从转换时间算
- 🧩 仅依赖 Python 3.8+ 标准库和 `ffmpeg`
- 🚀 安装为 systemd 用户服务，并开启 `linger`，开机未登录也能自启动
- 💤 后台低优先级运行（`Nice=10`、空闲 I/O），不抢前台资源

## 安装

```bash
sudo apt install ffmpeg      # 如果还没装
cd recording-watch
./install.sh
```

## 查看状态与日志

```bash
systemctl --user status recording-watch
journalctl --user -u recording-watch -f
```

## 配置（环境变量）

| 变量 | 默认值 | 说明 |
|---|---|---|
| `RECORDING_WATCH_DIR` | 自动识别 `~/视频/录屏` 或 `~/Videos/Screencasts` | 监听的录屏目录 |
| `RECORDING_WATCH_INTERVAL` | `5` | 扫描间隔（秒） |
| `RECORDING_WATCH_RETENTION_DAYS` | `7` | 超过多少天的视频会被删除 |
| `RECORDING_WATCH_LOCK` | `~/.cache/recording-watch.lock` | 防止重复启动的锁文件 |

修改 systemd 服务配置：

```bash
systemctl --user edit recording-watch
```

```ini
[Service]
Environment=RECORDING_WATCH_DIR=/path/to/recordings
Environment=RECORDING_WATCH_INTERVAL=5
Environment=RECORDING_WATCH_RETENTION_DAYS=7
```

```bash
systemctl --user restart recording-watch
```

## 卸载

```bash
./uninstall.sh
```

不会删除你的录屏文件。

## 常见问题

**为什么不直接 `-c copy` 转封装？**
GNOME 录制的是 VP8 编码，MP4 容器和很多播放器不支持 VP8，转封装会失败或播不了；所以转成通用的 H.264 + AAC。

**怎么判断哪个文件正在录制？**
同时满足两条才转换：没有任何进程打开该文件，并且连续两次扫描（间隔 5 秒）文件大小和修改时间都没变。

**会误删文件吗？**
只删监听目录下常见视频扩展名、超过保留天数、且当前没有被任何进程打开的文件；原文件在转换成功前绝不会删除。

如果这个工具帮到了你，欢迎点个 ⭐ Star！
