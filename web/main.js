// 第四阶段：难度曲线、死亡、暂停、结算。
// 游戏逻辑全在 MoonBit 里，这个文件只负责输入、绘制和循环。
import * as mb from "../_build/js/release/build/src/src.js";

// MoonBit 的 Array[Double] 到了 JS 长这样：{ buf: [...], len: 3 }
// 它不是一个 JS Array，不能直接 .length / .map，所以要拷一份出来。
function toArr(mbArr) {
  const out = new Array(mbArr.len);
  for (let i = 0; i < mbArr.len; i++) out[i] = mbArr.buf[i];
  return out;
}

const canvas = document.getElementById("game");
const ctx = canvas.getContext("2d");
const W = 960;
const H = 540;

// 高分屏按 devicePixelRatio 缩放，画面才不糊
const dpr = Math.min(window.devicePixelRatio || 1, 2);
canvas.width = W * dpr;
canvas.height = H * dpr;
ctx.scale(dpr, dpr);

let state = "playing";
let seed = 1;

// ---------- 玩家精灵图 ----------
const playerSheet = new Image();
playerSheet.src = "assets/player-sheet.png";
const playerIdle = new Image();
playerIdle.src = "assets/player-idle.png";
const playerIdleRight = new Image();
playerIdleRight.src = "assets/player-idle-right.png";
// 按每个角色实际包围盒裁剪，保证行走时原地踏步不左右跳动
const PLAYER_WALK_FRAMES = [
  // 上排：向左行走 3 帧
  [158, 0, 270, 392],
  [486, 0, 270, 392],
  [812, 0, 270, 392],
  // 下排：向右行走 3 帧
  [166, 387, 270, 392],
  [496, 387, 270, 392],
  [822, 387, 270, 392],
];
const PLAYER_SHOOT_STAND = [
  // 第三组：站立开火，按角色实际包围盒居中，切换帧不位移
  [10, 778, 301, 392],
  [302, 778, 300, 392],
  [627, 778, 300, 392],
  [967, 778, 286, 392],
];
const PLAYER_SHOOT_MOVE = [
  // 第四组：移动开火，按角色实际包围盒居中，切换帧不位移
  [0, 1167, 283, 392],
  [315, 1167, 280, 392],
  [658, 1167, 279, 392],
  [971, 1167, 279, 392],
];
const PLAYER_SPRITE_H = 64;
const FIRE_ANIM_TIME = 0.22;
let facing = "front";
let walkTime = 0;
let fireTimer = 0;
let playerMoving = false;

// ---------- 史莱姆精灵图 ----------
const slimeSheet = new Image();
slimeSheet.src = "assets/slime-sheet.png";
// 上排 3 帧向左移动，下排 3 帧向右移动；每帧 [sx, sy, sw, sh]
const SLIME_FRAMES = [
  [180, 227, 320, 280],
  [615, 227, 320, 280],
  [1068, 227, 320, 280],
  [180, 672, 320, 280],
  [633, 672, 320, 280],
  [1068, 672, 320, 280],
];
const SLIME_SPRITE_H = 30;

// ---------- 绿色 / 蓝色 / 金色史莱姆精灵图 ----------
// 三张图与红色史莱姆使用相同的 3×2 布局：上排 3 帧向左，下排 3 帧向右
const greenSlimeSheet = new Image();
greenSlimeSheet.src = "assets/green-slime-sheet.png";
const blueSlimeSheet = new Image();
blueSlimeSheet.src = "assets/blue-slime-sheet.png";
const goldenSlimeSheet = new Image();
goldenSlimeSheet.src = "assets/golden-slime-sheet.png";
const silverSlimeSheet = new Image();
silverSlimeSheet.src = "assets/silver-slime-sheet.png";

// ---------- 地图背景 ----------
const mapBg = new Image();
mapBg.src = "assets/map-bg.jpg";
// 离屏画布：用于把受击敌人精灵图按原透明度剪影染成纯白
const hitFlashCanvas = document.createElement("canvas");
const hitFlashCtx = hitFlashCanvas.getContext("2d");

function drawWhiteSprite(img, sx, sy, sw, sh, dx, dy, dw, dh) {
  const cw = Math.max(1, Math.ceil(dw));
  const ch = Math.max(1, Math.ceil(dh));
  if (hitFlashCanvas.width !== cw) hitFlashCanvas.width = cw;
  if (hitFlashCanvas.height !== ch) hitFlashCanvas.height = ch;
  hitFlashCtx.globalCompositeOperation = "source-over";
  hitFlashCtx.clearRect(0, 0, cw, ch);
  hitFlashCtx.drawImage(img, sx, sy, sw, sh, 0, 0, dw, dh);
  hitFlashCtx.globalCompositeOperation = "source-in";
  hitFlashCtx.fillStyle = "#ffffff";
  hitFlashCtx.fillRect(0, 0, dw, dh);
  hitFlashCtx.globalCompositeOperation = "source-over";
  ctx.drawImage(hitFlashCanvas, 0, 0, dw, dh, dx, dy, dw, dh);
}

// ---------- 键盘 ----------
const keys = new Set();
const LEFT = ["a", "A", "ArrowLeft"];
const RIGHT = ["d", "D", "ArrowRight"];
const UP = ["w", "W", "ArrowUp"];
const DOWN = ["s", "S", "ArrowDown"];

addEventListener("keydown", (e) => {
  const k = e.key;
  if ([...LEFT, ...RIGHT, ...UP, ...DOWN].includes(k)) e.preventDefault();
  keys.add(k);
  if (k === "p" || k === "P") togglePause();
  if (k === "r" || k === "R") restart();
  if (state === "levelup" && ["1", "2", "3"].includes(k)) {
    choose(Number(k) - 1);
  }
  if (state === "reward") {
    if (k === "1") acceptReward();
    if (k === "2") rejectReward();
  }
});
addEventListener("keyup", (e) => keys.delete(e.key));
addEventListener("blur", () => {
  keys.clear();
  mouseActive = false;
});
const held = (list) => list.some((k) => keys.has(k));

// ---------- 鼠标瞄准 ----------
// 鼠标在页面内时朝鼠标方向射击；离开页面或失焦时回到自动瞄准。
let mouseActive = false;
let mouseX = 0;
let mouseY = 0;
addEventListener("mousemove", (e) => {
  const rect = canvas.getBoundingClientRect();
  if (rect.width <= 0 || rect.height <= 0) return;
  mouseX = ((e.clientX - rect.left) / rect.width) * W;
  mouseY = ((e.clientY - rect.top) / rect.height) * H;
  mouseActive = true;
});
function deactivateMouseAim() {
  mouseActive = false;
}
document.addEventListener("mouseleave", deactivateMouseAim);
document.documentElement.addEventListener("mouseleave", deactivateMouseAim);
document.documentElement.addEventListener("pointerleave", deactivateMouseAim);
addEventListener("mouseout", (e) => {
  if (e.relatedTarget === null) deactivateMouseAim();
});

// ---------- HUD ----------
const el = {
  hpFill: document.getElementById("hp-fill"),
  hpText: document.getElementById("hp-text"),
  expFill: document.getElementById("exp-fill"),
  expText: document.getElementById("exp-text"),
  timer: document.getElementById("timer"),
  level: document.getElementById("level"),
  kills: document.getElementById("kills"),
  levelup: document.getElementById("levelup"),
  choices: document.getElementById("choices"),
  reward: document.getElementById("reward"),
  rewardName: document.getElementById("reward-name"),
  rewardAccept: document.getElementById("reward-accept"),
  rewardReject: document.getElementById("reward-reject"),
  gameover: document.getElementById("gameover"),
  result: document.getElementById("result"),
  paused: document.getElementById("paused"),
  restart: document.getElementById("restart"),
};

function updateHud() {
  const p = toArr(mb.player_state());
  const [x, y, hp, maxHp, lv, exp, need, elapsed, kills] = p;
  el.hpFill.style.width = `${Math.max(0, (hp / maxHp) * 100)}%`;
  el.hpText.textContent = `${Math.ceil(hp)} / ${maxHp}`;
  el.expFill.style.width = `${Math.min(100, (exp / need) * 100)}%`;
  el.expText.textContent = `${exp} / ${need}`;
  const s = Math.floor(elapsed);
  el.timer.textContent = `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`;
  el.level.textContent = `Lv.${lv}`;
  el.kills.textContent = `击杀 ${kills}`;
}

// ---------- 暂停 ----------
function togglePause() {
  if (state === "playing") {
    state = "paused";
    el.paused.classList.remove("hidden");
  } else if (state === "paused") {
    state = "playing";
    el.paused.classList.add("hidden");
    last = performance.now();
  }
}

// ---------- 升级三选一 ----------
function showChoices() {
  const ids = toArr(mb.upgrade_choices());
  el.choices.innerHTML = "";
  ids.forEach((id, i) => {
    const btn = document.createElement("button");
    btn.className = "card";
    btn.innerHTML = `<b>${i + 1}</b>${mb.upgrade_text(id)}`;
    btn.addEventListener("click", () => choose(i));
    el.choices.appendChild(btn);
  });
  el.levelup.classList.remove("hidden");
  state = "levelup";
}

function choose(idx) {
  if (state !== "levelup") return;
  mb.choose_upgrade(idx);
  el.levelup.classList.add("hidden");
  state = "playing";
  last = performance.now();
}

function showReward() {
  el.rewardName.textContent = mb.reward_text();
  el.reward.classList.remove("hidden");
  state = "reward";
}

function acceptReward() {
  if (state !== "reward") return;
  mb.accept_reward();
  el.reward.classList.add("hidden");
  state = "playing";
  last = performance.now();
}

function rejectReward() {
  if (state !== "reward") return;
  mb.reject_reward();
  el.reward.classList.add("hidden");
  state = "playing";
  last = performance.now();
}

// ---------- 重开 ----------
function startGame() {
  seed = (seed * 16807 + 11) % 0x7fffffff;
  mb.reset(seed);
  state = "playing";
  el.levelup.classList.add("hidden");
  el.reward.classList.add("hidden");
  el.gameover.classList.add("hidden");
  el.paused.classList.add("hidden");
  el.choices.innerHTML = "";
  keys.clear();
  facing = "front";
  walkTime = 0;
  fireTimer = 0;
  playerMoving = false;
  last = performance.now();
}

function restart() {
  startGame();
}

// ---------- 绘制 ----------
function circle(x, y, r, fill) {
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fillStyle = fill;
  ctx.fill();
}

function drawShadow(x, y, rx, ry) {
  ctx.save();
  ctx.fillStyle = "rgba(0, 0, 0, 0.42)";
  ctx.beginPath();
  ctx.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

function drawAimArrow(playerState, protectedNow, now) {
  if (!mouseActive || state !== "playing") return;
  const x = playerState[0];
  const y = playerState[1];
  const dx = mouseX - x;
  const dy = mouseY - y;
  const len = Math.hypot(dx, dy);
  if (len < 8) return;
  const angle = Math.atan2(dy, dx);
  const dist = protectedNow ? 44 : 30;
  const pulse = 1 + 0.08 * Math.sin(now / 120);
  ctx.save();
  ctx.translate(x + Math.cos(angle) * dist, y + Math.sin(angle) * dist);
  ctx.rotate(angle);
  ctx.scale(pulse, pulse);
  ctx.shadowColor = "#ffd166";
  ctx.shadowBlur = 12;
  ctx.fillStyle = "#ffd166";
  ctx.strokeStyle = "rgba(0, 0, 0, 0.35)";
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(10, 0);
  ctx.lineTo(-6, -7);
  ctx.lineTo(-2.5, 0);
  ctx.lineTo(-6, 7);
  ctx.closePath();
  ctx.stroke();
  ctx.fill();
  ctx.restore();
}

function drawField() {
  if (mapBg.complete && mapBg.naturalWidth > 0) {
    ctx.drawImage(mapBg, 0, 0, W, H);
    return;
  }
  ctx.fillStyle = "#10141c";
  ctx.fillRect(0, 0, W, H);
  ctx.strokeStyle = "#181f2b";
  ctx.lineWidth = 1;
  for (let x = 0; x <= W; x += 48) {
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x, H);
    ctx.stroke();
  }
  for (let y = 0; y <= H; y += 48) {
    ctx.beginPath();
    ctx.moveTo(0, y);
    ctx.lineTo(W, y);
    ctx.stroke();
  }
}

function drawPlayerSheetFrame(x, y, rect) {
  if (!playerSheet.complete || playerSheet.naturalWidth === 0) return false;
  const [sx, sy, sw, sh] = rect;
  const dh = PLAYER_SPRITE_H;
  const dw = (dh * sw) / sh;
  ctx.drawImage(playerSheet, sx, sy, sw, sh, x - dw / 2, y - dh / 2, dw, dh);
  return true;
}

function drawPlayerSprite(x, y) {
  if (fireTimer > 0) {
    if (playerMoving) {
      // 第四组：移动开火，2 帧循环
      const frame = Math.floor(walkTime * 12) % 2;
      const col = facing === "left" ? frame : 2 + frame;
      return drawPlayerSheetFrame(x, y, PLAYER_SHOOT_MOVE[col]);
    }
    // 第三组：站立开火，固定显示枪口火焰帧
    const col = facing === "left" ? 1 : 3;
    return drawPlayerSheetFrame(x, y, PLAYER_SHOOT_STAND[col]);
  }
  if (playerMoving) {
    // 前两组分别是向左 / 向右移动的原地踏步动画
    const row = facing === "left" ? 0 : 1;
    const col = Math.floor(walkTime * 10) % 3;
    return drawPlayerSheetFrame(x, y, PLAYER_WALK_FRAMES[row * 3 + col]);
  }
  // 原地待机：朝右时使用朝右待机图，其他方向使用正面站立图
  const idleImg = facing === "right" && playerIdleRight.complete && playerIdleRight.naturalWidth > 0
    ? playerIdleRight
    : playerIdle;
  if (idleImg.complete && idleImg.naturalWidth > 0) {
    const dh = PLAYER_SPRITE_H;
    const dw = (dh * idleImg.naturalWidth) / idleImg.naturalHeight;
    ctx.drawImage(idleImg, x - dw / 2, y - dh / 2, dw, dh);
    return true;
  }
  return drawPlayerSheetFrame(x, y, PLAYER_WALK_FRAMES[4]);
}

function drawPlayer(p, protectedNow, now) {
  const [x, y, hp, maxHp] = p;
  drawShadow(x, y + 30, 22, 7);
  if (!drawPlayerSprite(x, y)) {
    // 图片加载完成前的兜底绘制
    const r = 18;
    ctx.save();
    ctx.shadowColor = "#6ee7ff";
    ctx.shadowBlur = 18;
    circle(x, y, r, "#6ee7ff");
    ctx.restore();
    circle(x - 4, y - 3, 2, "#0b0e14");
    circle(x + 4, y - 3, 2, "#0b0e14");
  }
  // 伤害保护：2 秒无敌护盾（中心更透明，边缘更亮，带闪烁）
  if (protectedNow) {
    const time = now / 1000;
    const flicker = 0.6 + 0.25 * Math.sin(time * 6) + 0.15 * Math.sin(time * 9);
    const shieldRadius = 32;
    const gradient = ctx.createRadialGradient(x, y, 4, x, y, shieldRadius);
    gradient.addColorStop(0, "rgba(110, 231, 255, 0)");
    gradient.addColorStop(0.6, `rgba(110, 231, 255, ${(0.03 * flicker).toFixed(3)})`);
    gradient.addColorStop(0.88, `rgba(110, 231, 255, ${(0.08 * flicker).toFixed(3)})`);
    gradient.addColorStop(1, `rgba(110, 231, 255, ${(0.20 * flicker).toFixed(3)})`);
    ctx.save();
    ctx.fillStyle = gradient;
    ctx.beginPath();
    ctx.arc(x, y, shieldRadius, 0, Math.PI * 2);
    ctx.fill();
    ctx.globalAlpha = 0.25 + 0.75 * flicker;
    ctx.strokeStyle = "#6ee7ff";
    ctx.lineWidth = 2;
    ctx.shadowColor = "#6ee7ff";
    ctx.shadowBlur = 6 + 16 * flicker;
    ctx.beginPath();
    ctx.arc(x, y, shieldRadius, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();
  }
  // 随身血条
  const w = 34;
  const barY = y - 40;
  ctx.fillStyle = "#0009";
  ctx.fillRect(x - w / 2, barY, w, 4);
  ctx.fillStyle = "#ff5a5a";
  ctx.fillRect(x - w / 2, barY, (w * hp) / maxHp, 4);
}

function drawEnemies(data, flashData, elapsed, playerX) {
  for (let i = 0; i < data.length; i += 4) {
    const x = data[i];
    const y = data[i + 1];
    const r = data[i + 2];
    const kind = data[i + 3];
    const isFlashing = flashData[i / 4] > 0;
    const shadowScale = kind === 1 ? 3 : kind === 4 ? 2 : 1;
    drawShadow(x, y + 15 * shadowScale, 17.4 * shadowScale, 6 * shadowScale);
    if (kind >= 0 && kind <= 5) {
      let sheet = slimeSheet;
      let scale = 1;
      if (kind === 2) {
        sheet = greenSlimeSheet;
      } else if (kind === 3) {
        sheet = blueSlimeSheet;
      } else if (kind === 4) {
        sheet = goldenSlimeSheet;
        scale = 2;
      } else if (kind === 5) {
        sheet = silverSlimeSheet;
      } else if (kind === 1) {
        scale = 3;
      }
      if (sheet.complete && sheet.naturalWidth > 0) {
        // 上排 3 帧向左移动，下排 3 帧向右移动
        const rowBase = x > playerX ? 0 : 3;
        const frameInRow = (Math.floor(elapsed * 10) + i / 4) % 3;
        const frameIdx = rowBase + frameInRow;
        const [sx, sy, sw, sh] = SLIME_FRAMES[frameIdx];
        const dh = SLIME_SPRITE_H * scale;
        const dw = (dh * sw) / sh;
        if (isFlashing) {
          drawWhiteSprite(sheet, sx, sy, sw, sh, x - dw / 2, y - dh / 2, dw, dh);
        } else if (kind === 3 || kind === 4 || kind === 5) {
          ctx.save();
          ctx.shadowColor = kind === 3 ? "#4aa3ff" : kind === 4 ? "#ffd166" : "#dbe7ff";
          ctx.shadowBlur = kind === 3 ? 10 : kind === 4 ? 18 : 14;
          ctx.drawImage(sheet, sx, sy, sw, sh, x - dw / 2, y - dh / 2, dw, dh);
          ctx.restore();
        } else {
          ctx.drawImage(sheet, sx, sy, sw, sh, x - dw / 2, y - dh / 2, dw, dh);
        }
      } else if (kind === 1) {
        // 图片加载完成前的兜底：大史莱姆红色正方形
        ctx.fillStyle = isFlashing ? "#ffffff" : "#e5484d";
        ctx.fillRect(x - r, y - r, r * 2, r * 2);
        if (!isFlashing) {
          circle(x - r / 3, y - r / 4, r / 6, "#2b0d0f");
          circle(x + r / 3, y - r / 4, r / 6, "#2b0d0f");
        }
      } else if (kind === 2) {
        // 图片加载完成前的兜底：绿色三角形
        ctx.beginPath();
        ctx.moveTo(x, y - r);
        ctx.lineTo(x - r * 0.9, y + r * 0.8);
        ctx.lineTo(x + r * 0.9, y + r * 0.8);
        ctx.closePath();
        ctx.fillStyle = isFlashing ? "#ffffff" : "#3fb950";
        ctx.fill();
        if (!isFlashing) {
          circle(x - r / 3, y + r / 6, r / 6, "#0b1f10");
          circle(x + r / 3, y + r / 6, r / 6, "#0b1f10");
        }
      } else if (kind === 3) {
        circle(x, y, r, isFlashing ? "#ffffff" : "#3b9cff");
        if (!isFlashing) {
          circle(x - 4, y - 3, 2, "#06233f");
          circle(x + 4, y - 3, 2, "#06233f");
        }
      } else if (kind === 4) {
        circle(x, y, r, isFlashing ? "#ffffff" : "#f0c040");
        if (!isFlashing) {
          circle(x - 8, y - 4, 3, "#3b2a00");
          circle(x + 8, y - 4, 3, "#3b2a00");
        }
      } else if (kind === 5) {
        circle(x, y, r, isFlashing ? "#ffffff" : "#cfd8e8");
        if (!isFlashing) {
          circle(x - 4, y - 3, 2, "#3b4250");
          circle(x + 4, y - 3, 2, "#3b4250");
        }
      } else {
        circle(x, y, r, isFlashing ? "#ffffff" : "#e5484d");
        if (!isFlashing) {
          circle(x - 4, y - 3, 2, "#2b0d0f");
          circle(x + 4, y - 3, 2, "#2b0d0f");
        }
      }
    } else {
      circle(x, y, r, isFlashing ? "#ffffff" : "#e5484d");
      if (!isFlashing) {
        circle(x - 4, y - 3, 2, "#2b0d0f");
        circle(x + 4, y - 3, 2, "#2b0d0f");
      }
    }
  }
}

function drawBullets(data) {
  for (let i = 0; i < data.length; i += 2) {
    const x = data[i];
    const y = data[i + 1];
    ctx.save();
    ctx.shadowColor = "#ffd166";
    ctx.shadowBlur = 14;
    circle(x, y, 4, "#ffd166");
    ctx.restore();
    circle(x, y, 2, "#fff3b0");
  }
}

function drawSpinBullet(data) {
  for (let i = 0; i < data.length; i += 2) {
    const x = data[i];
    const y = data[i + 1];
    ctx.save();
    ctx.shadowColor = "#ffd166";
    ctx.shadowBlur = 18;
    circle(x, y, 6, "#ffd166");
    ctx.restore();
    circle(x, y, 3, "#fff3b0");
  }
}

function drawEnemyBullets(data) {
  for (let i = 0; i < data.length; i += 2) {
    const x = data[i];
    const y = data[i + 1];
    ctx.save();
    ctx.shadowColor = "#ff3b3b";
    ctx.shadowBlur = 18;
    circle(x, y, 6, "#ff2d2d");
    ctx.restore();
    circle(x, y, 3, "#ffe0e0");
  }
}

function drawOrbs(data, now) {
  for (let i = 0; i < data.length; i += 3) {
    const x = data[i];
    const y = data[i + 1];
    const kind = data[i + 2];
    if (kind === 2) {
      // 金色经验球：闪烁金色小球，拾取后才获得奖励
      const pulse = 0.5 + 0.5 * Math.sin(now / 90);
      ctx.save();
      ctx.globalAlpha = 0.3 + 0.7 * pulse;
      ctx.shadowColor = "#ffd24a";
      ctx.shadowBlur = 18;
      circle(x, y, 5, "#f5b81f");
      ctx.restore();
      ctx.save();
      ctx.globalAlpha = 0.4 + 0.6 * pulse;
      circle(x, y, 2.5, "#fff6c8");
      ctx.restore();
    } else if (kind === 1) {
      // 银色经验球：银白色光芒随时间闪烁
      const pulse = 0.5 + 0.5 * Math.sin(now / 90);
      ctx.save();
      ctx.globalAlpha = 0.3 + 0.7 * pulse;
      ctx.shadowColor = "#e8f1ff";
      ctx.shadowBlur = 18;
      circle(x, y, 5, "#c7d4e4");
      ctx.restore();
      ctx.save();
      ctx.globalAlpha = 0.4 + 0.6 * pulse;
      circle(x, y, 2.5, "#ffffff");
      ctx.restore();
    } else {
      ctx.save();
      ctx.shadowColor = "#4aa3ff";
      ctx.shadowBlur = 14;
      circle(x, y, 4, "#4aa3ff");
      ctx.restore();
      circle(x, y, 2, "#d6f0ff");
    }
  }
}

// ---------- 游戏循环 ----------
let last = performance.now();

function frame(now) {
  const dt = Math.min((now - last) / 1000, 0.05);
  last = now;

  mb.set_mouse_aim(mouseX, mouseY, mouseActive);

  if (state === "playing") {
    const up = held(UP);
    const down = held(DOWN);
    const left = held(LEFT);
    const right = held(RIGHT);
    mb.step(dt, up, down, left, right);
    if (mb.has_reward()) {
      showReward();
    } else if (mb.is_level_up()) {
      showChoices();
    } else if (mb.is_game_over()) {
      state = "gameover";
      const p = toArr(mb.player_state());
      el.result.innerHTML = `存活 ${p[7].toFixed(1)} 秒 · 击杀 ${p[8]} · 等级 ${p[4]}`;
      el.gameover.classList.remove("hidden");
    }

    playerMoving = up || down || left || right;
    if (left && !right) {
      facing = "left";
    } else if (right && !left) {
      facing = "right";
    }
    if (playerMoving) {
      walkTime += dt;
    } else {
      walkTime = 0;
    }

    const p = toArr(mb.player_state());
    // 鼠标瞄准时角色始终朝向鼠标左右方向；否则使用移动/自动瞄准方向
    if (mouseActive) {
      if (mouseX < p[0]) facing = "left";
      else if (mouseX > p[0]) facing = "right";
    }
    const bullets = toArr(mb.bullet_data());
    let firingNow = false;
    for (let i = 0; i < bullets.length; i += 2) {
      const dx = bullets[i] - p[0];
      const dy = bullets[i + 1] - p[1];
      if (dx * dx + dy * dy < 28 * 28) {
        firingNow = true;
        break;
      }
    }
    if (firingNow && fireTimer <= 0) {
      fireTimer = FIRE_ANIM_TIME;
    }
    if (fireTimer > 0) {
      fireTimer = Math.max(0, fireTimer - dt);
    }
    if (firingNow && !mouseActive) {
      const e = toArr(mb.enemy_data());
      let bestSq = 375 * 375;
      let aimX = null;
      for (let i = 0; i < e.length; i += 4) {
        const dx = e[i] - p[0];
        const dy = e[i + 1] - p[1];
        const sq = dx * dx + dy * dy;
        if (sq < bestSq) {
          bestSq = sq;
          aimX = dx;
        }
      }
      if (aimX !== null) {
        facing = aimX < 0 ? "left" : "right";
      }
    }
  }

  const playerState = toArr(mb.player_state());
  const protectedNow = mb.is_protected();
  drawField();
  drawOrbs(toArr(mb.orb_data()), now);
  drawEnemies(toArr(mb.enemy_data()), toArr(mb.enemy_flash_data()), playerState[7], playerState[0]);
  drawEnemyBullets(toArr(mb.enemy_bullet_data()));
  drawBullets(toArr(mb.bullet_data()));
  drawPlayer(playerState, protectedNow, now);
  drawAimArrow(playerState, protectedNow, now);
  drawSpinBullet(toArr(mb.spin_bullet_data()));
  updateHud();

  requestAnimationFrame(frame);
}

function waitForImage(img) {
  if (img.complete) return Promise.resolve();
  return new Promise((resolve) => {
    img.addEventListener("load", resolve, { once: true });
    img.addEventListener("error", resolve, { once: true });
  });
}

Promise.all([
  waitForImage(playerSheet),
  waitForImage(playerIdle),
  waitForImage(playerIdleRight),
  waitForImage(slimeSheet),
  waitForImage(greenSlimeSheet),
  waitForImage(blueSlimeSheet),
  waitForImage(goldenSlimeSheet),
  waitForImage(silverSlimeSheet),
  waitForImage(mapBg),
]).then(() => {
  el.restart.addEventListener("click", restart);
  el.rewardAccept.addEventListener("click", acceptReward);
  el.rewardReject.addEventListener("click", rejectReward);
  startGame();
  requestAnimationFrame(frame);
});
