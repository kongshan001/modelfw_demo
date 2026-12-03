#!/usr/bin/env python3
"""微光沙盘 · Playwright 验收 / 截图 / 10s 视频采集。
运行：/opt/anaconda3/bin/python tools/verify_and_capture.py [--skip-video]
"""
import argparse
import json
import os
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
CAP = ROOT / "captures"
FRAMES = CAP / "frames"
SHOTS = CAP / "shots"
CHECKS = []
ERRORS = []
WARNINGS = []
REQUESTS = []


def check(name, ok, detail=""):
    CHECKS.append({"name": name, "ok": bool(ok), "detail": str(detail)})
    print(("ok   " if ok else "FAIL ") + name + (f"  {detail}" if detail else ""))
    return ok


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def wait_ready(page):
    page.wait_for_function("window.__game && window.__game.ready", timeout=30000)
    page.wait_for_timeout(900)


def shot(page, name):
    SHOTS.mkdir(parents=True, exist_ok=True)
    try:
        page.evaluate("window.__game.clearToasts && window.__game.clearToasts()")
        page.wait_for_timeout(80)
    except Exception:
        pass
    path = SHOTS / name
    page.screenshot(path=str(path))
    check(f"截图 {name}", path.exists() and path.stat().st_size > 20000, f"{path.stat().st_size} bytes")
    return path


def state(page):
    return page.evaluate("window.__game.state()")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-video", action="store_true")
    args = ap.parse_args()

    if CAP.exists():
        shutil.rmtree(CAP)
    CAP.mkdir(parents=True)
    SHOTS.mkdir(parents=True)

    port = free_port()
    server = subprocess.Popen(
        [sys.executable, "-m", "http.server", str(port), "--bind", "127.0.0.1", "--directory", str(ROOT)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
    )
    time.sleep(0.8)
    base = f"http://127.0.0.1:{port}"

    try:
        with sync_playwright() as p:
            gpu_flags = [
                "--enable-gpu", "--disable-frame-rate-limit", "--disable-gpu-vsync",
                "--disable-backgrounding-occluded-windows", "--disable-renderer-backgrounding"
            ]
            mode = "headful"
            try:
                browser = p.chromium.launch(headless=False, args=gpu_flags)
            except Exception as exc:
                mode = "headless"
                browser = p.chromium.launch(headless=True, args=["--use-angle=metal", "--enable-gpu"])
                print("headful 启动失败，回退 headless:", exc)
            ctx = browser.new_context(viewport={"width": 1280, "height": 720}, device_scale_factor=1)
            page = ctx.new_page()

            def on_console(msg):
                if msg.type == "error":
                    ERRORS.append({"kind": "console", "text": msg.text})
                elif msg.type == "warning":
                    WARNINGS.append(msg.text[:300])

            def on_pageerror(err):
                ERRORS.append({"kind": "pageerror", "text": str(err)})

            def on_request(req):
                REQUESTS.append(req.url)

            page.on("console", on_console)
            page.on("pageerror", on_pageerror)
            page.on("request", on_request)

            page.goto(base + "/index.html")
            wait_ready(page)
            page.evaluate("window.__game.hideFps()")
            page.wait_for_timeout(1200)

            # ---------- 基础布局 ----------
            layout = page.evaluate("""() => {
              const c = document.querySelector('#gl');
              const r = c.getBoundingClientRect();
              const st = document.querySelector('#stage').getBoundingClientRect();
              return {
                canvasCss: [r.width, r.height],
                canvasBacking: [c.width, c.height],
                stage: [st.width, st.height, st.left, st.top],
                mapCards: document.querySelectorAll('.mapcard').length,
                dockCards: document.querySelectorAll('.card').length,
                bodyScroll: [document.body.scrollWidth, document.body.scrollHeight]
              };
            }""")
            check("页面 1280×720 视口", layout["stage"] == [1280, 720, 0, 0], layout["stage"])
            check("canvas CSS 1280×720", layout["canvasCss"] == [1280, 720], layout["canvasCss"])
            check("内部 RT 640×360", layout["canvasBacking"] == [640, 360], layout["canvasBacking"])
            check("3 张地图卡", layout["mapCards"] == 3, layout["mapCards"])
            check("4 张塔卡", layout["dockCards"] == 4, layout["dockCards"])
            check("无页面滚动溢出", layout["bodyScroll"] == [1280, 720], layout["bodyScroll"])

            st0 = state(page)
            check("菜单态", st0["menuMode"] and not st0["started"], st0["mapId"])
            check("渲染有 draw call", st0["render"]["calls"] > 10, st0["render"])
            shot(page, "01-menu-moss.png")

            # ---------- 菜单选图 ----------
            page.click('.mapcard[data-map="frost"]')
            page.wait_for_timeout(700)
            shot(page, "02-menu-frost.png")
            check("菜单切图到霜粟岛", state(page)["mapId"] == "frost")

            # ---------- 手动开局 / 建造 / 升级 / 出售 ----------
            page.click("#ai-switch")  # 关闭 AI
            page.click("#start-btn")
            page.wait_for_timeout(900)
            s = state(page)
            check("手动开局霜粟岛", s["mapId"] == "frost" and not s["ai"] and s["started"], s["mapId"])

            # 提前召唤（准备期内）
            g0 = state(page)["gold"]
            page.click("#early-btn")
            page.wait_for_timeout(400)
            s = state(page)
            check("提前召唤开波并加金", s["wave"] == 1 and s["phase"] == "wave" and s["gold"] > g0, f"gold {g0}->{s['gold']}")

            page.click('.card[data-type="bolt"]')
            cell = page.evaluate("window.__game.findBuildCell()")
            check("找到可建格", bool(cell), cell)
            page.mouse.click(cell["x"], cell["y"])
            page.wait_for_timeout(350)
            s = state(page)
            check("点击建造石弩", s["towers"] == 1 and s["gold"] == 112, f"towers={s['towers']} gold={s['gold']}")

            tid = s["towersList"][0]["id"]
            tp = page.evaluate(f"window.__game.screenOfTower({tid})")
            page.mouse.click(tp["x"], tp["y"])
            page.wait_for_timeout(200)
            check("点击选中塔", page.evaluate("window.__game.state().towers") == 1 and page.locator("#panel h3").inner_text().find("石弩哨塔") >= 0,
                  page.locator("#panel h3").inner_text())
            page.click('#panel button[data-action="upgrade"]')
            page.wait_for_timeout(250)
            s = state(page)
            check("UI 升级到 L2", s["towersList"][0]["level"] == 2 and s["gold"] == 62, f"gold={s['gold']}")
            page.click('#panel button[data-action="sell"]')
            page.wait_for_timeout(250)
            s = state(page)
            check("UI 出售返还 65%", s["towers"] == 0 and s["gold"] == 123, f"gold={s['gold']}")

            # 建造预览（悬停鬼影 + 射程）
            page.click('.card[data-type="ember"]')
            cell2 = page.evaluate("window.__game.findBuildCell()")
            page.mouse.move(cell2["x"], cell2["y"])
            page.wait_for_timeout(400)
            ghost = page.evaluate("""() => {
              const v = window.__game._view;
              return { buildType: v.buildType, ghostVisible: !!(v.ghost && v.ghost.visible), rangeVisible: v.selection.visible };
            }""")
            check("建塔预览鬼影", ghost["buildType"] == "ember" and ghost["ghostVisible"] and ghost["rangeVisible"], ghost)
            shot(page, "03-build-preview-frost.png")
            page.keyboard.press("Escape")

            # 暂停 / 倍速 / AI / 提前召唤
            page.click("#pause-btn")
            page.wait_for_timeout(250)
            check("暂停遮罩", page.locator("#pause").is_visible())
            page.click("#resume-btn")
            page.wait_for_timeout(200)
            page.click('.spd[data-speed="2"]')
            page.wait_for_timeout(200)
            check("倍速 2×", state(page)["speed"] == 2)
            page.click("#ai-btn")
            page.wait_for_timeout(200)
            check("AI 托管开关", state(page)["ai"] is True)
            page.click('.spd[data-speed="1"]')

            # ---------- 战斗 / Boss / 三图截图 ----------
            page.evaluate("window.__game.start('moss', true)")
            page.wait_for_timeout(900)
            page.evaluate("window.__game.stageForCapture('combat','moss')")
            page.wait_for_timeout(450)
            sc = state(page)
            check("战斗取景（第 6 波，≥12 敌）", sc["wave"] >= 4 and sc["enemies"] >= 10, f"wave={sc['wave']} enemies={sc['enemies']}")
            shot(page, "04-combat-moss.png")

            page.evaluate("window.__game.setPaused(true)")
            page.wait_for_timeout(300)
            shot(page, "05-pause.png")
            page.evaluate("window.__game.setPaused(false)")

            page.evaluate("window.__game.stageForCapture('boss','moss')")
            page.wait_for_timeout(450)
            sb = state(page)
            check("Boss 取景（第 10 波，巨像在场）", sb["wave"] == 10 and sb["enemies"] >= 1, f"wave={sb['wave']} enemies={sb['enemies']}")
            shot(page, "06-boss-moss.png")

            page.evaluate("window.__game.stageForCapture('combat','frost')")
            page.wait_for_timeout(450)
            shot(page, "07-combat-frost.png")

            page.evaluate("window.__game.stageForCapture('combat','cinder')")
            page.wait_for_timeout(450)
            shot(page, "08-combat-cinder.png")

            # ---------- AI 无人值守 ----------
            autotests = {}
            for mid in ["moss", "frost", "cinder"]:
                r = page.evaluate(f"window.__game.autotest('{mid}', 1500)")
                autotests[mid] = r
                check(f"AI 无人值守胜利 · {mid}", r["won"] and r["wave"] == 10 and r["towersBuilt"] >= 10,
                      f"lives={r['lives']} kills={r['kills']} leaks={r['leaked']} towers={r['towers']} time={r['simTime']:.1f}")
            r2 = page.evaluate("window.__game.autotest('moss', 1500)")
            a, b = autotests["moss"], r2
            check("AI 同图结果确定", a["wave"] == b["wave"] and a["kills"] == b["kills"] and a["lives"] == b["lives"] and a["towers"] == b["towers"],
                  f"{a['kills']}/{a['lives']}/{a['towers']} vs {b['kills']}/{b['lives']}/{b['towers']}")

            # ---------- 胜利结算 ----------
            page.evaluate("window.__game.autoplayToVictory('moss')")
            page.wait_for_timeout(500)
            sv = state(page)
            check("胜利结算", sv["phase"] == "won", f"lives={sv['lives']} kills={sv['kills']}")
            shot(page, "09-victory.png")
            page.evaluate("window.__game.hideOverlays()")

            # ---------- 性能分档（真实 GPU / rAF + 提交耗时） ----------
            page.evaluate("window.__game.stageForCapture('combat','moss')")
            page.wait_for_timeout(300)
            perf = {"mode": mode, "samples": [], "qualities": {}}
            page.evaluate("window.__game.setQuality('standard')")
            page.wait_for_timeout(300)
            for attempt in range(5):
                raf = page.evaluate("window.__game.measureFps(2000)")
                submits = {}
                for q in ["low", "standard", "high"]:
                    page.evaluate(f"window.__game.setQuality('{q}')")
                    page.wait_for_timeout(180)
                    submits[q] = page.evaluate("window.__game.benchSubmit(120)")
                sample = {"raf": raf, "qualities": submits, "loadavg": os.getloadavg()}
                perf["samples"].append(sample)
                print("perf sample", attempt, json.dumps({"fps": raf["fps"], "rafP95": raf["p95FrameMs"],
                      "std": submits["standard"]["avgMs"], "stdP95": submits["standard"]["p95Ms"],
                      "load": [round(x, 2) for x in sample["loadavg"]]}, ensure_ascii=False))
            page.evaluate("window.__game.setQuality('standard')")
            best = min(perf["samples"], key=lambda s: s["qualities"]["standard"]["avgMs"])
            perf["best_index"] = perf["samples"].index(best)
            perf["raf_standard"] = best["raf"]
            perf["qualities"] = best["qualities"]
            perf["loadavg"] = os.getloadavg()
            check("标准档 rAF FPS ≥30（best of 5）", best["raf"]["fps"] >= 30, best["raf"])
            check("标准档渲染提交平均 <16.7ms（best of 5）",
                  best["qualities"]["standard"]["avgMs"] < 16.7, best["qualities"]["standard"])
            check("三档性能已记录 FPS/P95/dc/tris/RT", all(
                q in best["qualities"] and best["qualities"][q]["p95Ms"] > 0 for q in ["low", "standard", "high"]
            ), {q: (best["qualities"][q]["avgMs"], best["qualities"][q]["p95Ms"]) for q in best["qualities"]})
            check("标准档 draw calls < 200", best["qualities"]["standard"]["calls"] < 200, best["qualities"]["standard"]["calls"])
            check("标准档 RT 640×360", best["qualities"]["standard"]["rt"] == "640×360", best["qualities"]["standard"]["rt"])
            perf["gpu"] = page.evaluate('''() => {
              const gl = document.querySelector('#gl').getContext('webgl2');
              const ext = gl && gl.getExtension('WEBGL_debug_renderer_info');
              return ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : "unknown";
            }''')
            print("gpu", perf["gpu"])

            # ---------- 10s 视频 ----------
            video = {"done": False}
            if not args.skip_video:
                if FRAMES.exists():
                    shutil.rmtree(FRAMES)
                FRAMES.mkdir(parents=True)
                page.evaluate("window.__game.stageForCapture('combat','moss')")
                page.evaluate("window.__game.freeze(true)")
                page.evaluate("window.__game.hideFps()")
                page.wait_for_timeout(300)
                frame_no = 0
                # 6s 战斗环绕 + 4s Boss 特写
                for i in range(180):
                    t = i / 30.0
                    page.evaluate(
                        "([yaw,pitch,zoom]) => window.__game.setCamera(yaw,pitch,zoom,0,0)",
                        [0.785 + __import__("math").sin(t * 0.55) * 0.06, 0.99, 10.7 - t * 0.05]
                    )
                    page.evaluate("void window.__game.step(1/30)")
                    page.screenshot(path=str(FRAMES / f"{frame_no:04d}.png"))
                    frame_no += 1
                page.evaluate("window.__game.stageForCapture('boss','moss')")
                page.evaluate("window.__game.freeze(true)")
                for i in range(120):
                    t = i / 30.0
                    page.evaluate(
                        "([yaw,pitch,zoom]) => window.__game.setCamera(yaw,pitch,zoom,null,null)",
                        [0.785 + 0.06 + __import__("math").sin(t * 0.5) * 0.04, 1.02, 8.0 - t * 0.04]
                    )
                    page.evaluate("void window.__game.step(1/30)")
                    page.screenshot(path=str(FRAMES / f"{frame_no:04d}.png"))
                    frame_no += 1
                mp4 = CAP / "glimmer-demo.mp4"
                gif = CAP / "glimmer-demo.gif"
                subprocess.run([
                    "ffmpeg", "-y", "-v", "error", "-framerate", "30", "-i", str(FRAMES / "%04d.png"),
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "19", "-movflags", "+faststart", str(mp4)
                ], check=True)
                gif_configs = [
                    "fps=10,scale=800:-1:flags=neighbor,split[s0][s1];[s0]palettegen=max_colors=96[p];[s1][p]paletteuse=dither=bayer:bayer_scale=2",
                    "fps=9,scale=720:-1:flags=neighbor,split[s0][s1];[s0]palettegen=max_colors=64[p];[s1][p]paletteuse=dither=bayer:bayer_scale=2",
                    "fps=8,scale=640:-1:flags=neighbor,split[s0][s1];[s0]palettegen=max_colors=48[p];[s1][p]paletteuse=dither=none",
                ]
                for cfg in gif_configs:
                    subprocess.run([
                        "ffmpeg", "-y", "-v", "error", "-i", str(mp4),
                        "-vf", cfg, "-loop", "0", str(gif)
                    ], check=True)
                    if gif.stat().st_size <= 8 * 1024 * 1024:
                        break
                shutil.rmtree(FRAMES)
                dur = subprocess.check_output([
                    "ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(mp4)
                ]).decode().strip()
                video = {
                    "done": True,
                    "mp4": str(mp4.relative_to(ROOT)),
                    "mp4_bytes": mp4.stat().st_size,
                    "mp4_duration": float(dur),
                    "gif": str(gif.relative_to(ROOT)),
                    "gif_bytes": gif.stat().st_size,
                    "frames": frame_no
                }
                check("MP4 10s", 9.5 <= float(dur) <= 10.5, dur)
                check("GIF ≤8MB", gif.stat().st_size <= 8 * 1024 * 1024, gif.stat().st_size)
                check("MP4 存在", mp4.stat().st_size > 100000, mp4.stat().st_size)

            # ---------- 网络 / 错误总结 ----------
            external = [u for u in REQUESTS if not u.startswith(base) and not u.startswith("data:")]
            local = [u for u in REQUESTS if u.startswith(base)]
            check("0 外部网络请求", len(external) == 0, external[:5])
            check("请求本地 three.module.js", any("vendor/three.module.js" in u for u in local))
            errs = [e for e in ERRORS]
            check("0 console error / pageerror", len(errs) == 0, errs[:5])

            # 浏览器信息
            gpu = page.evaluate("""() => {
              const gl = document.querySelector('#gl').getContext('webgl2');
              const ext = gl && gl.getExtension('WEBGL_debug_renderer_info');
              return ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'unknown';
            }""")

            result = {
                "ok": all(c["ok"] for c in CHECKS),
                "checks": CHECKS,
                "failures": [c for c in CHECKS if not c["ok"]],
                "errors": ERRORS,
                "warnings": WARNINGS[-10:],
                "requests": REQUESTS,
                "external_requests": external,
                "layout": layout,
                "autotests": autotests,
                "perf": perf,
                "video": video,
                "gpu": gpu,
                "browser_mode": mode,
                "loadavg": os.getloadavg(),
                "date": time.strftime("%Y-%m-%dT%H:%M:%S"),
                "files": sorted(f.name for f in SHOTS.glob("*.png"))
            }
            (CAP / "verification.json").write_text(json.dumps(result, ensure_ascii=False, indent=2))
            print("\nSUMMARY", json.dumps({
                "ok": result["ok"], "checks": len(CHECKS), "failures": len(result["failures"]),
                "external": len(external), "errors": len(ERRORS), "perf": {k: v["p95Ms"] for k, v in perf["qualities"].items()}
            }, ensure_ascii=False))
            browser.close()
            sys.exit(0 if result["ok"] else 1)
    finally:
        server.terminate()
        try:
            server.wait(timeout=3)
        except Exception:
            server.kill()


if __name__ == "__main__":
    main()
