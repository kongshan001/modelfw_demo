// Rolling Rush — DOM HUD, event banners, results screen.
export function formatTime(seconds) {
  if (seconds == null || !isFinite(seconds)) return '—';
  const tenths = Math.round(seconds * 10);
  const m = Math.floor(tenths / 600);
  const s = (tenths % 600) / 10;
  return `${m}:${s < 10 ? '0' : ''}${s.toFixed(1)}`;
}

function hex(c) { return '#' + c.toString(16).padStart(6, '0'); }

export class UI {
  constructor(track, race) {
    this.track = track;
    this.race = race;
    this.$ = (id) => document.getElementById(id);
    this.hud = this.$('hud');
    this.startScreen = this.$('screen-start');
    this.finishScreen = this.$('screen-finish');
    this.timeEl = this.$('race-time');
    this.speedEl = this.$('speed');
    this.speedFill = this.$('speed-fill');
    this.cpEl = this.$('cp-status');
    this.rankList = this.$('rank-list');
    this.countdownEl = this.$('countdown');
    this.eventEl = this.$('event-banner');
    this.toastEl = this.$('toast');
    this.progressFill = this.$('progress-fill');
    this.progressDots = this.$('progress-dots');
    this.progressMarkers = this.$('progress-markers');
    this.boostFlash = this.$('boost-flash');

    this.rankRows = new Map();
    this.dotEls = new Map();
    for (const r of race.racers) {
      const li = document.createElement('li');
      li.innerHTML = `<span class="pos"></span><span class="dot" style="background:${hex(r.color)}"></span><span class="name"></span><span class="gap"></span>`;
      li.querySelector('.name').textContent = r.name;
      this.rankList.appendChild(li);
      this.rankRows.set(r.id, li);

      const dot = document.createElement('b');
      dot.style.background = hex(r.color);
      if (r.isPlayer) dot.className = 'me';
      this.progressDots.appendChild(dot);
      this.dotEls.set(r.id, dot);
    }
    this.progressMarkers.innerHTML = '';
    for (const cp of track.checkpoints) {
      const i = document.createElement('i');
      i.style.left = `${(cp / track.finishS) * 100}%`;
      this.progressMarkers.appendChild(i);
    }
    const fin = document.createElement('i');
    fin.className = 'finish';
    fin.style.left = '100%';
    this.progressMarkers.appendChild(fin);

    this.uiTimer = 0;
    this.toastTimer = 0;
    this.countdownTimer = 0;
    this.boostTimer = 0;
    this.lastPhase = 'idle';
    this.windShown = false;
    this.lastCp = -1;
  }

  showStart() {
    this.startScreen.classList.remove('hidden');
    this.finishScreen.classList.add('hidden');
    this.hud.classList.add('hidden');
  }

  hideStart() {
    this.startScreen.classList.add('hidden');
    this.hud.classList.remove('hidden');
  }

  showFinish(results) {
    this.finishScreen.classList.remove('hidden');
    this.$('finish-place').textContent = `第 ${results.place} 名`;
    this.$('finish-time').textContent = formatTime(results.total);
    const body = this.$('splits-body');
    body.innerHTML = '';
    for (let i = 0; i < this.track.checkpoints.length; i++) {
      const split = results.splits.find((s) => s.cp === i + 1);
      const tr = document.createElement('tr');
      tr.innerHTML = `<td>检查点 ${i + 1}</td><td>${split ? formatTime(split.time) : '未通过'}</td>`;
      body.appendChild(tr);
    }
    const rows = this.$('finish-rows');
    rows.innerHTML = '';
    for (const row of results.rows) {
      const li = document.createElement('li');
      if (row.isPlayer) li.className = 'me';
      li.innerHTML = `<span>${row.place}</span><span class="dot" style="background:${hex(row.color)}"></span><span>${row.name}</span><span class="time">${row.finished ? formatTime(row.time) : `未完成 · ${Math.round(row.progress * 100)}%`}</span>`;
      rows.appendChild(li);
    }
  }

  hideFinish() { this.finishScreen.classList.add('hidden'); }

  reset() {
    this.hideFinish();
    this.toastTimer = 0;
    this.toastEl.classList.remove('show');
    this.countdownEl.classList.remove('show', 'go');
    this.countdownEl.textContent = '';
    this.eventEl.classList.remove('show', 'cool', 'hot');
    this.lastCp = -1;
    this.lastPhase = 'idle';
    this.windShown = false;
    this.uiTimer = 0;
    this.progressFill.style.width = '0%';
    for (const dot of this.dotEls.values()) dot.style.left = '0%';
  }

  toast(text, seconds = 1.7) {
    this.toastEl.textContent = text;
    this.toastEl.classList.add('show');
    this.toastTimer = seconds;
  }

  flashBoost() {
    this.boostFlash.classList.add('on');
    this.boostTimer = 0.18;
  }

  update(dt) {
    const race = this.race;
    const player = race.player;

    // Countdown / GO.
    if (race.phase === 'countdown') {
      const n = Math.min(3, Math.ceil(race.countdown - 0.4));
      const text = n > 0 ? String(n) : '冲!';
      if (this.countdownEl.textContent !== text) {
        this.countdownEl.textContent = text;
        this.countdownEl.classList.toggle('go', text === '冲!');
        this.countdownEl.classList.remove('show');
        // force reflow so the pop animation restarts
        void this.countdownEl.offsetWidth;
        this.countdownEl.classList.add('show');
      }
    } else if (this.lastPhase === 'countdown') {
      this.countdownEl.textContent = '冲!';
      this.countdownEl.classList.add('go', 'show');
      this.countdownTimer = 0.75;
    }
    this.lastPhase = race.phase;
    if (this.countdownTimer > 0) {
      this.countdownTimer -= dt;
      if (this.countdownTimer <= 0) this.countdownEl.classList.remove('show', 'go');
    }

    // Timers.
    const shownTime = player.finished ? player.finishTime : race.time;
    this.timeEl.textContent = formatTime(shownTime);
    const kmh = Math.round(player.vel.length() * 3.6);
    this.speedEl.textContent = kmh;
    this.speedFill.style.width = `${Math.min(100, (kmh / 165) * 100)}%`;

    // 10 Hz panels.
    this.uiTimer -= dt;
    if (this.uiTimer <= 0) {
      this.uiTimer = 0.1;
      const standing = race.standings();
      const leader = standing[0];
      for (const row of standing) {
        const li = this.rankRows.get(row.id);
        li.querySelector('.pos').textContent = standing.indexOf(row) + 1;
        let gap = '领先';
        if (row.finished) gap = formatTime(row.time);
        else if (row !== leader && leader) {
          const meters = Math.max(0, leader.s - row.s);
          gap = `${Math.round(meters)} m`;
        }
        li.querySelector('.gap').textContent = gap;
        this.rankList.appendChild(li);
      }
      for (const row of standing) {
        const dot = this.dotEls.get(row.id);
        dot.style.left = `${Math.min(100, row.progress * 100)}%`;
      }
      this.progressFill.style.width = `${Math.min(100, player.progress * 100)}%`;
      const cp = player.cpIndex + 1;
      if (player.finished) this.cpEl.textContent = '已抵达终点';
      else this.cpEl.textContent = `检查点 ${Math.max(0, cp)} / ${this.track.checkpoints.length}`;
    }

    // Checkpoint toast.
    if (player.cpIndex !== this.lastCp && player.cpIndex >= 0) {
      this.lastCp = player.cpIndex;
      const split = player.splits[player.splits.length - 1];
      if (split) this.toast(`检查点 ${split.cp} · ${formatTime(split.time)}`, 2.0);
    }

    // Wind event banner.
    const wind = race.windTimer > 0 && race.phase === 'racing';
    if (wind) {
      const dirText = race.windDir > 0 ? '侧风来袭 ⟶' : '⟵ 侧风来袭';
      if (this.eventEl.textContent !== dirText) this.eventEl.textContent = dirText;
      this.eventEl.classList.add('show');
      this.eventEl.classList.remove('cool');
      this.eventEl.classList.add('hot');
    } else {
      this.eventEl.classList.remove('show');
    }

    // Toast / boost flash timers.
    if (this.toastTimer > 0) {
      this.toastTimer -= dt;
      if (this.toastTimer <= 0) this.toastEl.classList.remove('show');
    }
    if (this.boostTimer > 0) {
      this.boostTimer -= dt;
      if (this.boostTimer <= 0) this.boostFlash.classList.remove('on');
    }
  }
}
