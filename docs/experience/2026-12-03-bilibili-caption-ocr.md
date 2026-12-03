# 2026-12-03 · B 站无字幕视频：用 macOS Vision OCR 画面烧录字幕

> 任务：T-20261203-003（BV1v4kBz4Emg 学习方法整理）。结论先行：**B 站字幕接口为空、本机无 ASR 时，画面烧录字幕 OCR 是最稳的取证路线**；1 fps 足够，50 秒可抽完 10 分钟 720p 视频，时间码误差约 ±2 秒。

## 现象

- `yt-dlp --write-subs --write-auto-subs` 只拿到 `danmaku`（弹幕 XML），无 CC 字幕。
- `x/player/v2` 返回 `subtitles: []`；`conclusion/get` 返回 403（需登录）。
- 本机没有 `whisper` / `mlx_whisper` / `faster-whisper`；Intel Mac 也不适合现装大模型。
- 音频单独下载多次 `SSL: UNEXPECTED_EOF_WHILE_READING`，重试 20 次仍失败；最终 mp4 只有视频流。

## 做法（实测有效）

1. 下载 720p AV1（format 100024，约 40 MB）；10 分钟视频单遍抽帧约 **50–70 秒**。
2. 单遍抽帧，**不要逐帧 `-ss` 打开文件**（逐帧 seek 实测 ~13 秒/帧，慢 40 倍）：
   ```bash
   ffmpeg -i full.mp4 -vf "fps=1,crop=iw:ih*0.25:0:ih*0.66" -q:v 2 caps/%04d.jpg
   ```
   - `crop` 只留字幕区；**避开底部章节条**（否则每帧都混入章节名）。
   - 本项目字幕在画面 72%–90% 高度，取 66%–91% 稳定。
3. macOS Vision OCR（Swift，`VNRecognizeTextRequest`，`zh-Hans` + `.accurate`）：
   - 单张约 0.2–0.5 秒；`xargs -P 4` 并行，606 帧约 2–4 分钟。
   - 置信度阈值 0.4；低于阈值的行多为背景墙字/花字，可过滤。
4. 后处理：
   - 过滤背景字：`SGLANG/SUMMIT/Speculative/Decoding/DP Attention/2026`；
   - 过滤章节条：`嘉宾背景…/AI时代的就业问题/最焦虑的事情/AI时代的学习方法/行业信息差`；
   - OCR 常见误识别：`AI→Al/A1/A/`、`几千万→几干万`、`壁垒→壁空`，按上下文校正并标注。

## 数字/结论

- 606 帧 1 fps → OCR 约 2–4 分钟；GIF/截图另算。
- 时间码精度：±2 秒（1 fps + 字幕切换点）。
- 关键帧务必人工核对：标题卡、专有名词、数字（如 `K3.1 vs K3.0`、`strawberry`）。
- 字幕是剪辑后的短句，**不等于完整口语**；对外只做短引用 + 转述，不做逐字稿。

## 复用建议

- 先查 `x/player/v2` 字幕；为空再走 OCR。
- 装机优先 `yt-dlp + ffmpeg + Swift(Vision)`；无需 Python OCR 依赖。
- 若今后要 ASR：单独下音频并用 `whisper.cpp`/云端，不要把“无字幕”当成“无内容”。

## 关联

- 产出：`docs/ai-era-learning/`（README / index.html / sources.md）。
- 相关：`docs/open-source-solo-gamedev-toolkit.md`（同类视频拆解格式）、`docs/ai-half-finished-rescue-playbook-交互版.html`（交互版设计系统）。
