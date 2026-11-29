# 2026-11-28 · 《拾烬行》T-004 独立 QA：对象池生命周期与证据优先级

- **任务**：T-20261128-004（QA Lead）；父 T-003 实现、根 T-001 brief。
- **结论**：REJECT（P1 VFX 池生命周期）。核心循环/托管/倍速/三卡/布局/性能/smoke/许可均通过。
- **复现**：`godot --path godot-cultivation-autobattler -s tools/qa_probe_vfx.gd` → `title_vfx_active=52`、`after_title_enter_vfx_active=0`；2s 后 warn `ttl=0.5` 仍 `t=0.0/visible=true`。根因：`_clear_battle_view()` 清空 `vfx_active`，`_play_vfx()` 不回填，`_tick_view()` 只遍历该列表。
- **经验**：
  1. “全量池”和“当前活跃列表”不要复用同一个数组；reset 只能重置 item 状态，不能清空容器。
  2. smoke 覆盖逻辑/UI 不覆盖 VFX 生命周期；每个对象池加一个 `t` 递增 + ttl 到期断言（1 条命令）。
  3. 先跑独立小探针再跑大 harness：大 harness 的截图会暴露现象，但定位需要最小复现。
  4. 性能要记录系统负载；同一台机器同一工具可差 2×（本次 1080 avg 49.5–80.3），不能只看单轮。
- **证据**：`godot-cultivation-autobattler/docs/qa-T-20261128-004.md`、`docs/qa_T-20261128-004/{qa_acceptance_run2.log,vfx_probe.log,perf_qa_run3.log}`。
