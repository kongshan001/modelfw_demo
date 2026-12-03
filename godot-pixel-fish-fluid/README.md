# 像素鱼 · 流体与脊柱波

Godot 4.6（GL Compatibility）可交互 2D demo：**64×36 半拉格朗日流体 + 7 节脊柱正弦行波像素鱼 + boids 群游**。参考 B 站 BV1gTkkzoEE7 的抽象机制（三态/行波/C 弯/360° 剪影），代码与像素素材全部原创。

## 效果展示

![全景：水底鱼群与参数台](docs/shots/01_wide_idle.png)

![水流与涡旋：染料随鼠标扰动](docs/shots/02_flow_vortex.png)

![涡量场调试视图](docs/shots/06_debug_vorticity.png)

![6 秒 GIF（完整 10s 见下方 MP4）](docs/media/pixel_fish_6s.gif)

- 完整视频：[`docs/media/pixel_fish_10s.mp4`](docs/media/pixel_fish_10s.mp4)（1280×720 · 10s · 30fps）
- 更多截图：[`docs/shots/`](docs/shots/)（喂食/惊吓/速度场/染料/20 鱼/无 HUD）

## 运行

```bash
godot --path godot-pixel-fish-fluid
```

无需第三方依赖。默认窗口 1280×720；内部世界 640×360，最近邻整数 2× 放大，HUD 为全分辨率。

## 操作

| 输入 | 作用 |
| --- | --- |
| 鼠标移动 | 水流扰动（速度/染料） |
| 左键 | 当前互动：水流 / 食物 / 惊吓 |
| 1 / 2 / 3 | 切换互动模式 |
| F1 | 循环调试视图：正常 / 速度场 / 涡量场 / 染料 |
| F2 | 显示/隐藏 FPS、流体步进、draw calls |
| R | 重置鱼群/流体/参数 |
| H | 隐藏 HUD（出片用） |
| Space | 暂停 |

参数台实时生效：鱼群数量 8–20、游速 12–60 px/s、波长 18–48 px、摆幅 0–9 px、流体粘度 0–1、涡量约束 0–1。

## 机制

- **流体**：64×36 速度场；半拉格朗日平流 + 涡量约束 + 粘性扩散 + 指数阻力 + 染料；鼠标/石头扰动；速度/涡量/染料三种调试热力图。
- **脊柱波**：每条鱼 7 节脊柱；`sin(phase - i*k)` 沿身体传播，尾重头稳；转向叠加 C 弯；尾频随速度 4.6→11Hz；三态（悬停/滑行/冲刺）+ 惊吓。
- **鱼群**：分离/对齐/聚合 + 石头与池壁避障 + 食物 seek + 惊吓 flee；鱼头朝向「自身速度 + 局部水流」。
- **360° 剪影**：背鳍恒朝屏幕上方；接近竖直时体宽收窄 0.66×；左右朝向时行波镜像，不翻肚皮。
- **像素管线**：640×360 SubViewport + NEAREST 2× + 全分辨率 HUD；原创像素鱼/水草/石头/气泡/沙底/焦散。
- **浅水投影**：偏移半透明鱼影，alpha 随水深增加。

## 验收

```bash
godot --headless --path godot-pixel-fish-fluid --quit-after 600
godot --headless --path godot-pixel-fish-fluid -s tools/smoke_pixel_fish.gd
godot --path godot-pixel-fish-fluid -s tools/probe_pixel_fish.gd
godot --path godot-pixel-fish-fluid -s tools/capture_pixel_fish.gd
```

- headless 600：0 ERROR / 0 WARNING
- smoke：`PIXEL_FISH_SMOKE_OK checks=40`
- 真实 GPU（Intel HD 6000 · GL Compatibility · vsync off · 1280×720，12 鱼）：avg **68.0 FPS** / P95 **24.58ms（40.7 FPS）** / P99 31.48ms / DC 167 / 网格 64×36（loadavg 4.43/7.89/9.94；当时有其他 worker 任务）。
- 共享构建机负载会显著影响帧时间（loadavg 6.9 时 12 鱼复跑 36.8 FPS、P95 37.4ms）；20 鱼在安静环境尚未取得有效样本，标记 NOT ASSESSED。CPU 预算分析（约 3.7ms/帧模拟）见 `docs/TECH.md` §8。

## 文档

- [原理拆解（时间码 + Unity→Godot 映射）](docs/原理拆解.md)
- [复刻来源与效果对照](docs/复刻来源与效果对照.md)
- [TECH（架构/参数/性能/限制）](docs/TECH.md)
- [迭代记录](docs/迭代记录.md)
- [验证记录（命令/原始日志/性能）](docs/verification.md)
- [CREDITS](CREDITS.md)

## 许可 / 边界

- 参考视频只做机制研究：**未复制源码、Shader、贴图、场景、UI、品牌**；参考帧只存 `/tmp`，未入库。
- 字体 Noto Sans SC（OFL-1.1，见 `assets/fonts/OFL.txt`）；Godot MIT；其余代码与程序化美术原创。
