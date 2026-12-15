# 播客总结

精选中文科技 / AI 播客的**结构化中文总结**：一句话 TL;DR、按章节时间码的摘要、关键概念表、观点与分歧地图、延伸阅读与证据边界。每篇都区分【页面 show notes】【逐字稿（机器转写）】【推断】三档证据，短引用 + 时间码，不整段转录。

---

## 效果展示

![交互版首页（1440px）](shots/01-hero-1440.png)

![章节时间轴与筛选（1440px）](shots/02-chapters-1440.png)

![概念表与分歧地图（1440px）](shots/03-concepts-1440.png)

![交互演示 GIF](shots/demo.gif)

> 移动端 390px 已自检：无横向溢出（[shots/05-mobile-390.png](shots/05-mobile-390.png)）；分歧地图截图见 [shots/04-divergence-1440.png](shots/04-divergence-1440.png)。

---

## 目录

| 日期 | 播客 | 总结 | 交互版 | 一句话 |
| --- | --- | --- | --- | --- |
| 2026-12-15 | 《硅谷101》E257｜对话 Vitalik：AI 安全背后的哲学思想，有效利他主义如何影响硅谷？（2026-10-28，1:52:34） | [sv101-e257-vitalik-ea.md](sv101-e257-vitalik-ea.md) | [sv101-e257-vitalik-ea.html](sv101-e257-vitalik-ea.html) | EA 四步走到 AI 安全中心；Vitalik 的捐赠轨迹与反思（P(doom)=0.1、激励 > 研究、政策难判）；d/acc 与「制衡」 |

---

## 方法与边界（每篇通用）

- **来源**：小宇宙单集页面（show notes、章节时间码、名词表）+ 同集 YouTube 自动字幕（`zh-Hans`，机器转写，时间码约 ±2 秒）。
- **三档证据**：【SN】页面 show notes · 【逐】逐字稿（自动字幕，专名按 show notes 校正）· 【推】整理者推断/背景补充。
- **不做**：不整段转录版权原文；不复制音频/封面/嘉宾素材；参考音频与字幕只存本地 `/tmp`，不入库；只做梳理，不站队。
- **交互版**：单文件 HTML、无外部 CDN/外部请求，沿用 `docs/ai-era-learning/index.html` 的设计系统（深色纸感 + serif 标题 + 等宽标签 + 主题切换 + 过滤 chip）。

### 经验：小宇宙 → YouTube 同集自动字幕（E257 实测）

1. 小宇宙页面 `__NEXT_DATA__` 的 `props.pageProps.episode` 有完整 `description` / `shownotes` / `duration` / `pubDate` / `isTranscriptEnabled` / `transcript.mediaId`；web 端 JS 分块里没有逐字稿请求接口。
2. 小宇宙逐字稿接口（`api.xiaoyuzhoufm.com/v1/episode-transcript/get`）需登录 token；未登录访问 `web-api.xiaoyuzhoufm.com/v1/episode-transcript/get` → 404；按 `transcript.mediaId` 拼 `.srt/.vtt/.json/.txt` 后缀也全是 404。
3. 本机无 whisper / whisper.cpp / mlx / torch，Intel CPU 跑 112 分钟本地 ASR 不现实。
4. **可行替代**：在 YouTube 搜《硅谷101》同标题视频（`yt-dlp ytsearch`），核对时长一致后 `yt-dlp --write-auto-subs --sub-langs zh-Hans --sub-format vtt` 下载自动字幕 → 3,115 段 / 35,152 字 / 约 190 KB，覆盖 00:01–01:52:24。
5. 自动字幕是机器转写：英文专名、术语按 show notes 校正，时间码约 ±2 秒；逐字稿与字幕只存 `/tmp`，不入库。

---

*整理：2026-12-15*
