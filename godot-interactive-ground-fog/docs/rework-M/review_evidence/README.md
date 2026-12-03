# M 档复评证据（T-20261203-006）

- 结论与打分：`../review.md`
- 本目录只含**本项目截图/统计图/脚本/数值**；参考帧（B 站 BV1HJW36aEYT）只在 `/tmp/art_review_006/`、`/tmp/art_review_007/`，**未入库、未随包分发**。
- 并排/差分图（含参考帧）只本地：`/tmp/art_review_007/cmp/sbs_ref_vs_m_topdown.png`、`sbs_ref_vs_m_34.png`、`sbs_wake_ref_vs_m.png`、`sbs_thumb25_ref_vs_m.png`；已发飞书。

| 文件 | 内容 |
| --- | --- |
| `measure_review_m.py` | 独立测量脚本：L\*、p5–p95、±5、σ8、25% 对比、T-map（alpha）、雾缘梯度、尾流 ROI、接触影、雾色；参考路径指向 `/tmp` |
| `measurements.json` | 本次复评原始数值（含参考统计；不含参考像素） |
| `hist_L_ref_vs_m.png` | L\* 分布：参考 s4（橙）vs M 俯视（蓝）；无参考画面 |
| `bars_envelope.png` | >L\*69 / >L\*80 面积占比：M vs 参考 |
| `fog_texture_topdown_2x.png` / `fog_texture_34_2x.png` | 4× 雾缘/底纹裁切（本项目） |
| `contact_shadow_34_2x.png` | 4× 接触影/花池黑核（本项目） |
| `darkmask_topdown.png` / `darkmask_34.png` | <L\*20 连通区域标记（40×40 网格，>25% 标红） |
| `wake_control_vs_M.png` | 同帧对照 vs 5 m/s 尾流（2×，ROI 黄框） |
| `wake_4x.png` | 车/尾流 4×（本项目） |
| `wake_thumb25.png` | 尾流区域 25% 缩略图（本项目） |
| `film_wake_frames_8s.png` | 成片 8.0–9.1s 的 5 帧（每 0.27s） |

## 复跑

```bash
cd godot-interactive-ground-fog
python3 docs/rework-M/review_evidence/measure_review_m.py
```

参考帧不在 `/tmp` 时，脚本会以非零退出并说明原因（参考列必须有参考帧）；可自行用 `ffmpeg` 从参考视频抽帧到 `/tmp/art_review_006/ref/`，仅本地。

## 口径备注

1. **尾流**：`−5.14` 是 `median(ROI)-median(control)`；同 ROI 均值差 −1.84、配对中位 −1.40、15.4% 像素 <−5。评审以“均值 + 受影响面积 + 25% 盲指”为准。
2. **25% 对比**：参考 s4_04/s2_04 同裁切为 6.70/6.01（全帧含 HUD 8.90）；T-006 的 13.81 未复现，疑为 HUD/不同帧。
3. **雾亮度**：M 40/52% 像素 >L\*69，参考 1.7/3.8%；>L\*80 8.9/16.0% vs 0.2/0.5%。
4. **接触影**：M 全帧 <L\*18 2.0/1.1%，before 场景 <L\*15 0.01%；黑核 L\*≈10，读作洞并与尾流争暗通道。
5. **参考帧**：只用于统计与并排研究，不复制、不入库、不进入游戏资产。
