# Foliage Forge · Godot 4.6 导入预览

独立 Godot 4.6 项目（GL Compatibility），用于验证 `samples/` 中的 GLB 可直接导入、材质正确、尺度为米制、叶片双面可见。

## 场景

- `assets/tree-chunju-lod0-merged.glb` — 合并 GLB，6,432 tris，2.90 m
- `assets/bamboo-qingyu-lod0-parts.glb` — 分部件 GLB，4,746 tris，2.40 m
- `assets/bush-xiuqiu-lod0-merged.glb` — 合并 GLB，6,672 tris，1.00 m
- `assets/rock-taiyan-lod0-merged.glb` — 额外样例（import check 覆盖）
- `scenes/showcase.tscn` + `scripts/showcase.gd`：地台、1 m 标尺、灯光、软接触阴影、标签、低模背景草石。
- 截图：`media/godot-showcase-1280x720.png`、`media/godot-showcase-tree-close.png`。

## 命令

```bash
# 首次导入 / GLB 更新后
godot --headless --path . --import

# 检查网格、材质、UV、包围盒
godot --headless --path . -s tools/check_import.gd

# 渲染 1280×720 截图（短暂打开窗口）
godot --path . -s scripts/screenshot_showcase.gd
```

## 已验证

- 4 个 GLB 全部 `IMPORT_OK`；材质名完整；叶材质 doubleSided；无 UV（本项目无贴图）。
- 尺度与参数吻合：tree 2.900 m / bamboo 2.400 m / bush 1.000 m。
- 截图运行无 SCRIPT ERROR。
- 根目录 `validation/godot-check.txt` 有完整输出。

> 注意：导出的 GLB 是静态 PBR 资产，不含网页预览的风动着色器、深度描边和地面装饰。
