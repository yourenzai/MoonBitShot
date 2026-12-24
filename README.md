# MoonBitShot

一个用 **MoonBit** 编写核心游戏逻辑、使用浏览器 **Canvas** 渲染的 2D 俯视角生存 Roguelite 小游戏。

玩家在 960 × 540 的固定竞技场中移动，角色会自动锁定最近的敌人发射子弹。击败史莱姆会掉落经验球，拾取后升级并在三种强化中选择一个，在越来越强的敌人浪潮中尽可能存活更久。

- 在线试玩：<https://yourenzai.github.io/MoonBitShot/>
- 开源协议：Apache-2.0

## 玩法

| 操作 | 说明 |
| --- | --- |
| `W` `A` `S` `D` / 方向键 | 移动玩家 |
| 自动攻击 | 自动锁定射程内最近的敌人发射子弹 |
| `1` / `2` / `3` 或点击卡片 | 升级时选择三选一强化 |
| `P` | 暂停 / 继续 |
| `R` | 重新开始 |

### 核心循环

1. 史莱姆从地图边缘不断刷新并向玩家移动；每次刷怪有概率额外出现体型更大的**大史莱姆**，或移速更快的**绿色史莱姆**。
2. 玩家自动攻击最近的敌人，子弹命中造成伤害。
3. 击败敌人后掉落蓝色经验球，经验球会自动飘向玩家。
4. 经验达到升级需求后游戏暂停，弹出三选一强化：
   - 攻击力 +5：初始 Lv0，最高升到 Lv3
   - 击杀回血：每杀死一只怪有 2% 概率回复 1 HP，保持原有机制
   - 攻击速度 +15%：初始 Lv0，最高升到 Lv3
   - 低概率（35%）出现三连发：每次攻击从玩家身体连续射出 3 颗子弹，沿直线排列、间距约 40 像素，攻击速度不变
   - 低概率（35%）出现散弹：每次攻击发射 5 颗扇形子弹，攻击速度不变，可替换三连发
  - 旋转弹：获得后一颗子弹绕玩家旋转，初始伤害为攻击力的 50%；可升到 Lv3，每级使伤害、旋转速度和轨道半径各提升 10%
  - 伤害保护：每 30 秒整（30s、60s、90s…）触发一次 2 秒无敌时间
5. 随着时间推移，敌人刷新更快、每次刷新数量更多；敌人血量保持固定。
6. 血量归零后游戏结束，显示存活时间、击杀数和等级。

### 已经实现的系统

- 归一化移动：斜向移动不会比直线移动更快
- 地图边界限制
- 圆形碰撞检测：使用平方距离比较，避免开方
- 玩家受伤与 0.6 秒无敌帧
- 史莱姆追击、接触伤害冷却、死亡与经验掉落
- 三种敌人：
  - 普通史莱姆：红色圆形
  - 大史莱姆：红色正方形，体型为普通史莱姆的 3 倍，移速为一半，血量、伤害和经验均为 2 倍
  - 绿色史莱姆：绿色三角形，移速为普通史莱姆的 2 倍，血量为一半，伤害和经验不变
- 自动锁定最近敌人的武器系统
- 经验球吸附、拾取与升级
- Fisher–Yates 打乱的三选一强化，含 35% 概率出现的三连发和散弹技能
- 旋转弹技能：Lv1-Lv3，Lv1 基础环绕半径 36px、角速度 2.5 rad/s；每升一级伤害、旋转速度和轨道半径各提升 10%，命中同一敌人有 0.5 秒受击冷却
- 伤害保护技能：学会后每 30 秒整触发 2 秒无敌，期间免疫所有伤害并显示护盾效果
- 随时间收紧的难度曲线
- 死亡结算、暂停与重开
- 固定种子的 xorshift32 伪随机数发生器
- 暂停、升级弹层与结算弹层
- 玩家像素角色精灵图：原地站立、行走动画、左右朝向与开火动画
- 史莱姆像素精灵图：普通史莱姆和大史莱姆共用移动动画

## 在线试玩

直接打开 GitHub Pages：

<https://yourenzai.github.io/MoonBitShot/>

页面由 GitHub Actions 自动构建 MoonBit 并部署到 GitHub Pages。

## 本地运行

环境要求：

- MoonBit CLI（本项目开发时使用 `moon 0.1.20261207`）
- Python（用于启动本地静态服务器）
- 现代浏览器（Chrome / Edge 等）

```bash
moon build --release
python -m http.server 8010
```

然后访问：

```text
http://127.0.0.1:8010/web/index.html
```

注意：

- `web/main.js` 引入的是 `_build/js/release/build/src/src.js`，因此运行游戏前要执行 `moon build --release`。
- 不能直接双击 `web/index.html` 用 `file://` 打开，浏览器会拦截 ES Module，需要通过 HTTP 服务器访问。

## 技术架构

项目将游戏逻辑和渲染完全分离：

- **MoonBit**：负责所有游戏逻辑，包括移动、碰撞、刷怪、武器、子弹、经验球、升级、强化、暂停和结算。
- **JavaScript**：只负责键盘输入、Canvas 绘制、HUD 更新和游戏循环。
- **跨语言通信**：MoonBit 通过 `#export_name` 导出函数，JS 通过 `import * as mb` 调用。

### MoonBit 导出接口

| 导出名 | 作用 |
| --- | --- |
| `reset(seed)` | 重置游戏 |
| `step(dt, up, down, left, right)` | 推进一个逻辑帧 |
| `player_state()` | 返回玩家状态数组 |
| `enemy_data()` | 返回敌人扁平数据数组（x, y, 半径, 类型） |
| `bullet_data()` | 返回子弹扁平坐标数组 |
| `spin_bullet_data()` | 返回旋转弹坐标，未获得技能时为空数组 |
| `orb_data()` | 返回经验球扁平坐标数组 |
| `is_level_up()` | 是否处于升级选择状态 |
| `upgrade_choices()` | 当前三个强化选项的编号 |
| `choose_upgrade(idx)` | 选择第 idx 个强化 |
| `upgrade_text(id)` | 获取强化文案 |
| `is_game_over()` | 是否已经死亡结算 |
| `is_protected()` | 伤害保护的无敌护盾是否正在生效 |

MoonBit 的 `Array[Double]` 编译到 JS 后是 `{ buf, len }` 对象而不是普通 JS 数组，因此 `web/main.js` 中提供了 `toArr()` 将其转换为普通数组。跨语言数据统一使用扁平数字数组传递，减少边界处理复杂度。

### 难度曲线

| 参数 | 公式 |
| --- | --- |
| 刷新间隔 | `max(0.90, 2.00 - 0.008 × elapsed)` 秒 |
| 每次刷新数量 | `1 + floor(elapsed / 40)` |
| 史莱姆血量 | 固定 20（大史莱姆固定 40） |

## 项目结构

```text
MoonBitShot/
├── moon.mod                  # MoonBit 模块配置
├── src/
│   ├── moon.pkg              # 包依赖与 foreign_library 配置
│   ├── rng.mbt               # xorshift32 伪随机数
│   ├── player.mbt            # 玩家属性、移动、受伤、回血、经验
│   ├── enemy.mbt             # 史莱姆追击、接触伤害、受击
│   ├── projectile.mbt        # 子弹与圆形碰撞
│   ├── weapon.mbt            # 自动锁定最近敌人与旋转弹逻辑
│   ├── experience.mbt        # 经验球
│   ├── upgrade.mbt           # 强化定义与效果
│   ├── game.mbt              # 游戏状态、主循环、刷怪、碰撞、升级、结算
│   ├── api.mbt               # 给 JS 使用的导出接口
│   └── pkg.generated.mbti    # MoonBit 生成的包接口
├── web/
│   ├── index.html            # 页面骨架、HUD 与弹层
│   ├── style.css             # 样式
│   ├── main.js               # 输入、绘制与游戏循环
│   └── assets/
│       ├── player-sheet.png  # 玩家角色行走与开火精灵图
│       ├── player-idle.png        # 玩家正面站立图
│       ├── player-idle-right.png  # 玩家朝右站立图
│       └── slime-sheet.png        # 史莱姆移动动画组图
└── .github/
    └── workflows/
        ├── stable_check.yml  # 构建、格式化和测试检查
        └── GithubPages.yml   # GitHub Pages 自动部署
```

## 开发命令

| 命令 | 作用 |
| --- | --- |
| `moon check` | 类型检查 |
| `moon build --release` | 构建供网页使用的 release 版本 |
| `moon fmt` | 格式化 MoonBit 代码 |
| `moon info` | 刷新 `.mbti` 接口文件 |
| `moon test` | 运行测试 |


## 许可证

本项目使用 [Apache License 2.0](./LICENSE)。
