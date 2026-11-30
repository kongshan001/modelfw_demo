# GT-R07 · 2D 法线受光 + 单相机图集倒影

- 领域：rendering · 2D 光照 / 水面倒影
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261125-008（done）
- 状态：**已验证**（160 项 smoke；真实 GPU 720/1080；单相机 0 Viewport）
- 适用：2D 像素场景要“非塑料贴纸”的方向光/法线受光；夜景水面倒影但不想开第二相机/RT。
- 不适用：需要真实 3D 法线/深度、实时反射、可破坏水面；需要多个倒影层分别排序。

## 1. 问题

2D 像素 sprite 直接乘方向光会像“贴纸”：大块墙/屋顶/树冠没有朝向变化，光从不同方向来明暗不变。常规 2D 倒影用第二相机 + SubViewport 抓屏，成本高且 GL 兼容性有坑。

## 2. 方案 / 公式 / 参数

### 2.1 四层程序化贴图

`PixelSurface` 为每个物件保存：

1. `image`：RGBA8 albedo（透明背景）；
2. `heights`：每像素高度场；
3. `roughness`：0 光滑 / 1 粗糙；
4. `emission`：自发光遮罩；
5. 另有 `normal_bias`：每像素大形法线偏移（x/y）。

法线图 = RGB 编码 normal，**alpha 通道顺便存 emission**；每个物件只绑 `albedo + normal/emission + roughness` 三张纹理。

### 2.2 高度场 → 细节法线

对每个 opaque 像素做中心差分：

```text
dx = (h[x+1,y] - h[x-1,y]) * gain
dy = (h[x,y+1] - h[x,y-1]) * gain
n  = normalize(vec3(-dx + bias_x, -dy + bias_y, 1))
```

透明邻居高度取 `EDGE_HEIGHT = -0.34`，让轮廓边缘出现倒角法线；不同物件 gain 1.9–2.35。

**大形 normal bias（关键）**：

- 屋顶：以屋脊分界，左右坡 normal x 朝外、y 略朝上；光从左/右来两坡明暗翻转；
- 墙面：轻微凸面 bias（中心平、边缘向外 ≤0.26）；
- 树冠：以中心为原点，normal xy 指向外；
- 松树/石头：圆柱/圆顶 bias；
- 细节高度场保留窗框/木梁/砖缝/叶簇的 1px 凹凸。

### 2.3 2D 法线受光 shader

`lit_sprite.gdshader`，`canvas_item`，`render_mode blend_mix, unshaded`（手动光照，不用全局 Light2D）：

```glsl
vec3 ortho_detail_normal(vec3 detail, float strength) {
    detail.xy *= strength;
    detail.z = max(detail.z, 0.055);
    vec3 basis = normalize(vec3(0.0, 0.0, 1.0));
    vec3 helper = vec3(0.0, 1.0, 0.0);
    vec3 right = normalize(cross(helper, basis)); // (1,0,0)
    vec3 up = cross(basis, right);                // (0,1,0)
    return normalize(right * detail.x + up * detail.y + basis * detail.z);
}
```

- 基础法线屏幕外 `(0,0,1)`；大形方向已烘进 normal bias；正交重组避免 x/y 缩放导致“拉丝高光”。
- 参数：`u_light_dir (0.574,-0.819)`、`u_light_color (0.64,0.78,1.0)`、`u_light_energy 1.18`、`u_ambient_color (0.125,0.18,0.29)`、`u_normal_strength 1.0/1.15`、`u_specular_strength 0.26`、两盏暖灯位置 (113,78)/(185,78)、灯能量/半径/高度 2.0/60/22。
- `u_normals_on` 关闭后法线压平，用于前后对比；`u_debug_mode` 1=world normal RGB，2=roughness。

### 2.4 单相机水面倒影（1 Mesh / 1 dc）

不做第二相机 + RT：

1. 启动时把 6 个近岸物件的 albedo 打包进 **512×128 图集**；
2. 每个物件按几何关系沿水线翻折，生成 2 个三角形（6 顶点）；
3. 6 个物件共 36 顶点，放进 **一个 ArrayMesh 的单个 surface**；
4. `reflection.gdshader` 采样图集，按共享水面 mask 裁切。

镜像映射（水线/脚底锚点 120）：

```text
(x0, waterline)   -> UV (u0,v1)
(x1, waterline)   -> UV (u1,v1)
(x1, waterline+h) -> UV (u1,v0)
(x0, waterline+h) -> UV (u0,v0)
```

- 图集每边留 6px 透明 padding，防 `round()` 采样到相邻物件。
- 水面 mask 为 320×180 1-bit alpha；shader 采样后 `discard`，倒影不会出现在石岸/天空/码头遮挡区。
- 保留暖色：`warm = clamp((src.r-src.b)*2.2,0,1)*smoothstep(0.22,0.82,lum)`；冷色 `src.rgb*vec3(0.45,0.64,0.78)`，暖色 `src.rgb*vec3(1.05,0.78,0.50)`；alpha `src.a*mix(0.38,0.68,warm)*(1-0.30*depth)`。
- 整格水波：按世界像素行 `row=floor(v_world.y)` 算相位，`shift_px = round(phase*amp/step)*step`；1 美术像素 = 1280 下 4 屏像素 / 1920 下 6 屏像素，跳变可见；`u_wave_amp` 0–4、`u_wave_step` 1–4。
- 时间用 GDScript 注入的 `u_time`，不用 shader 内 `TIME`；暂停/时流 0 时水波/灯闪/glow 真正冻结。
- 水面叠加层 `water_overlay.gdshader`：2px 网格稀疏碎光、整行位移横向波纹、月亮短横条、两盏街灯破碎暖色倒影、水线 1px 浪花；统一 mask 限定水面。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-pixel-normal-water/scripts/pixel_surface.gd`](../../../godot-pixel-normal-water/scripts/pixel_surface.gd) | 四层数据、高度场→法线、normal bias |
| [`godot-pixel-normal-water/shaders/lit_sprite.gdshader`](../../../godot-pixel-normal-water/shaders/lit_sprite.gdshader) | 2D 法线正交受光、高光、两盏点光 |
| [`godot-pixel-normal-water/shaders/reflection.gdshader`](../../../godot-pixel-normal-water/shaders/reflection.gdshader) | 图集倒影、暖色保留、整格水波 |
| [`godot-pixel-normal-water/shaders/water_overlay.gdshader`](../../../godot-pixel-normal-water/shaders/water_overlay.gdshader) | 水面碎光/灯影/水线 |
| [`godot-pixel-normal-water/scripts/reflection_field.gd`](../../../godot-pixel-normal-water/scripts/reflection_field.gd) | 512×128 图集、6 物件合批、共享 mask |
| [`godot-pixel-normal-water/tools/smoke_normal_water.gd`](../../../godot-pixel-normal-water/tools/smoke_normal_water.gd) | 160 项 smoke |
| [`godot-pixel-normal-water/docs/TECH.md`](../../../godot-pixel-normal-water/docs/TECH.md) | §2–§7 实现/参数/性能 |
| [`godot-pixel-normal-water/docs/verification.txt`](../../../godot-pixel-normal-water/docs/verification.txt) | 原始验收日志 |

## 4. 性能与证据【事实】

| 场景 | avg FPS | min FPS | draw calls | 来源 |
| --- | ---: | ---: | ---: | --- |
| 1280×720 世界层（默认倒影/暖灯/11 受光物） | **314.9** | 313.1 | 17 | T-20261125-008 / verification |
| 1280×720 含 HUD | 246.8 | 247.2* | 81 | 同上 |
| 1920×1080 世界层（borderless 根窗口） | 119.0 | 114.4 | 17 | 同上 |
| 1920×1080 含 HUD | 109.7 | 107.5 | 81 | 同上 |

- 世界层 17 dc：11 受光物件 + 天空 + 水底 + 倒影 Mesh + 水 overlay + 2 灯 glow；倒影只有 1 个 surface（不是 6 个 Sprite）。
- 无后处理、无第二相机、无 SubViewport；`NORMAL_WATER_SMOKE_OK checks=160`。
- `*` 1s HUD 最低值略高于 4s 均值属于采样噪声；以均值/独立运行为准。

## 5. 坑 / 限制

1. **大形 normal bias 必须单独做**：只靠高度场，墙/屋顶/树冠仍像平面贴纸。
2. **透明邻居高度 -0.34**：否则轮廓是贴纸式全平面；不同物件 gain 要分别调。
3. **单相机倒影是 2D 平面 cheat**：脚底锚点/水线外缘可刻意错位，但必须被岸沿阴影/压顶石遮住。
4. **图集 padding**：6px 透明边，防 round() 采样串色。
5. **整格水波**：不做顶点平滑/透视拉伸；每个世界像素行整体平移整数图集像素；时间必须外部注入。
6. **灯关掉时**：倒影 shader 要按灯图集 UV 矩形丢弃灯本体倒影，水面暖色碎金同步关闭。
7. **1920 是根窗口 borderless**（不是 SubViewport）；截图工具把窗口移到屏幕外；不要与 SubViewport 数据混用。
8. **HUD 81 dc 主要来自 UI**；世界层 17 才是渲染成本。

## 6. 复用 checklist

- [ ] 先做 albedo/height/roughness/emission 四层；normal alpha 存 emission。
- [ ] 大形 normal bias 与细部高度场分开；屋顶两坡、墙面凸面、树冠放射。
- [ ] 法线用正交基重组，`z` 下限 0.055；不要直接归一化原始 xy。
- [ ] 倒影先打包图集，再按脚底/水线翻折；6 物件一个 surface。
- [ ] 水面 mask 与倒影/涟漪/overlay 共用；`discard` 裁切。
- [ ] 暖色像素保留（窗/灯），冷色阴影压低 alpha。
- [ ] 整格水波用世界像素行 + round；时间外部注入。
- [ ] 单相机/0 Viewport 写进 smoke 断言，防回归。

## 7. 许可 / 来源

- 代码/像素画/材质：本项目原创；参考视频只研究技术抽象（法线正交、单 Mesh 倒影、整格水波），未复制 Unity 工程/素材。
- Godot 4.6 MIT；无第三方运行库。
- 复用参数/结构时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R07` 与 T-20261125-008。
