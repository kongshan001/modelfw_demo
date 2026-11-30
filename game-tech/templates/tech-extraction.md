# 技术方案抽取模板（任务完成后）

> 复制到 `game-tech/SOLUTIONS/<area>/<ID>-<slug>.md`，填完删掉本行。  
> 规则：**只链接现有代码，不复制整段代码/资产；没有证据就写“无/未实现”。**

## 1. 元信息

| 字段 | 填写 |
| --- | --- |
| ID | `GT-<R/G/S/T><NN>`（一旦发布不改名） |
| 领域 | rendering / gameplay / systems / tools |
| 引擎/版本 | 例：Godot 4.6 GL Compatibility；three.js r180；Blender 3.4.1 |
| 来源任务 | `T-YYYYMMDD-NNN`（含 follow-up/失败链） |
| 状态 | 已验证 / 已实现 / 实验/WIP / 方案（未实现） / 流程 |
| 适用 | 一句话（场景 + 规模 + 设备） |
| 不适用 | 一句话（明确边界） |

## 2. 问题

- 原来哪里痛？（可读性/性能/维护/许可/流程）
- 不解决的后果是什么？
- 如果是从失败任务抽取，写清失败码/残留。

## 3. 方案 / 公式 / 参数

- 数据布局/管线/步骤（编号）。
- 关键公式（可直接抄的数学，不抄整段 shader）。
- 参数表：名称 / 起步值 / 范围 / 说明。
- 状态机/开关/降级路径。
- 标注【事实】/【推断】/【提案】；未实测的参数必须写“待实测”。

## 4. 参考实现

| 文件（相对路径） | 作用 |
| --- | --- |
| `../../../project/scripts/foo.gd` | 主逻辑 |
| `../../../project/shaders/foo.gdshader` | 材料/公式 |
| `../../../project/tools/smoke_foo.gd` | smoke |
| `../../../project/docs/TECH.md` | 详细说明 |

- 只给路径 + 作用，不贴整段代码。
- 如果有 commit，可写短 SHA；没有就不写。
- 第三方/非商业代码只写“参考/研究”，不链接可复制文件。

## 5. 性能 / 证据

| 场景 | 分辨率/规模 | avg FPS | P95 | dc | 其他 | 来源 |
| --- | --- | ---: | ---: | ---: | --- | --- |
|  |  |  |  |  |  |  |

- 必须写：设备/渲染器、vsync、预热/采样、loadavg、是否 fresh 进程。
- smoke/QA：`*_SMOKE_OK checks=N`、截图数、0 ERROR/WARNING。
- 视觉：L*/WCAG/ΔE/剪影 IoU/亮斑/白核/25% 缩略。
- 没有数据就写“无性能/验收数据”，不要估算冒充实测。

## 6. 坑 / 限制（最重要）

1. 版本/平台坑（例：GL SubViewport 深度纹理恒 0）。
2. 规模/性能坑（例：每单位 Node；只看平均 FPS）。
3. 视觉/可读性坑（例：25% 下不可读；白环）。
4. 许可/IP 坑（例：非商业参考；Mixamo 样例）。
5. 失败链/未闭环项（例：QA failed，复评 queued）。

## 7. 复用 checklist

- [ ] 开工前已读本条目，task JSON 写 `tech_refs`。
- [ ] 参数按目标尺寸/设备复测；偏离默认值记录原因。
- [ ] 代码是重新实现，不是跨项目整段复制。
- [ ] 性能报 avg + P95 + dc + 规模；不只报平均。
- [ ] 视觉 P0 有 before/after + 量化；25%/灰阶/剪影。
- [ ] 许可/署名/不可商用组件已记录。
- [ ] 完成后回写新参数/新坑，更新 INDEX。

## 8. 许可 / 来源

- 代码/资产：原创 / CC0 / CC-BY / 明确许可；逐项写。
- 参考视频/游戏：只研究抽象；参考帧只在 `/tmp`；未复制素材/代码/品牌。
- 第三方：名称 + 许可 + 使用方式；非商业只做研究。
- 复用本条目时，目标项目 `CREDITS.md` 注明 `game-tech/<ID>` 与来源任务。

## 9. 提交前自检（在仓库根目录运行）

```bash
# 链接存在
python3 - <<'PY'
import re, pathlib
root = pathlib.Path('.')
bad = []
for md in root.glob('game-tech/**/*.md'):
    for m in re.finditer(r'\[[^\]]*\]\(([^)#]+)(?:#[^)]*)?\)', md.read_text(encoding='utf-8')):
        t = m.group(1).strip()
        if t.startswith(('http://','https://','mailto:')) or not t:
            continue
        if not (md.parent / t).resolve().exists():
            bad.append(f'{md}: {t}')
print('BROKEN', len(bad)); print('\n'.join(bad[:20]))
raise SystemExit(1 if bad else 0)
PY

# 密钥/会话 ID
grep -RInE 'ghp_|sk-[A-Za-z0-9]{20,}|BEGIN [A-Z ]*PRIVATE KEY|ou_[A-Za-z0-9]{20,}|oc_[A-Za-z0-9]{20,}' game-tech || true
```

- [ ] INDEX 有本条目、ID 唯一、领域/引擎/任务一致。
- [ ] `commit_paths` 含 `game-tech/`；先提交再 `sync_game_task.py`。
