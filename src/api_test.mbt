///|
/// 在 enemy_data 的扁平数组里找离玩家最近的敌人，找不到时返回玩家右前方一点。
fn nearest_enemy(
  data : Array[Double],
  px : Double,
  py : Double,
) -> Array[Double] {
  let best : Array[Double] = [px + 100.0, py, -1.0]
  let mut best_sq = 1000000000000.0
  let mut i = 0
  while i + 3 < data.length() {
    let dx = data[i] - px
    let dy = data[i + 1] - py
    let sq = dx * dx + dy * dy
    if sq < best_sq {
      best_sq = sq
      best[0] = data[i]
      best[1] = data[i + 1]
      best[2] = data[i + 3]
    }
    i = i + 4
  }
  best
}

///|
/// 按种类查找敌人，返回 [x, y, radius, kind]；找不到时 kind 为 -1。
fn find_enemy_kind(data : Array[Double], kind : Int32) -> Array[Double] {
  let result : Array[Double] = [0.0, 0.0, 0.0, -1.0]
  let mut i = 0
  while i + 3 < data.length() {
    if data[i + 3].to_int() == kind {
      result[0] = data[i]
      result[1] = data[i + 1]
      result[2] = data[i + 2]
      result[3] = data[i + 3]
      return result
    }
    i = i + 4
  }
  result
}

///|
/// 寻找第一次刷怪就出现指定种类敌人的随机种子。
fn seed_with_first_spawn_kind(kind : Int32, max_seed : Int32) -> Int32 {
  for seed = 1; seed <= max_seed; seed = seed + 1 {
    @src.reset(seed)
    @src.step(0.05, false, false, false, false)
    if find_enemy_kind(@src.enemy_data(), kind)[3] >= 0.0 {
      return seed
    }
  }
  0
}

///|
test "api reset state exports and upgrade text" {
  @src.reset(20261210)
  let s = @src.player_state()
  assert_eq(s.length(), 11)
  assert_eq(s[0], 480.0)
  assert_eq(s[1], 270.0)
  assert_eq(s[2], 5.0)
  assert_eq(s[3], 5.0)
  assert_eq(s[4], 1.0)
  assert_eq(s[5], 0.0)
  assert_eq(s[6], 20.0)
  assert_eq(s[7], 0.0)
  assert_eq(s[8], 0.0)
  assert_eq(s[9], 10.0)
  assert_eq(s[10], 1.0)
  assert_false(@src.is_level_up())
  assert_false(@src.is_game_over())
  assert_false(@src.is_protected())
  assert_false(@src.has_reward())
  assert_eq(@src.reward_text(), "")
  assert_eq(@src.enemy_data().length(), 0)
  assert_eq(@src.enemy_flash_data().length(), 0)
  assert_eq(@src.bullet_data().length(), 0)
  assert_eq(@src.enemy_bullet_data().length(), 0)
  assert_eq(@src.orb_data().length(), 0)
  assert_eq(@src.spin_bullet_data().length(), 0)
  assert_eq(@src.upgrade_choices().length(), 0)
  @src.clear_reward()
  assert_false(@src.has_reward())
  assert_eq(@src.reward_text(), "")
  // 所有强化编号及越界默认分支
  assert_eq(@src.upgrade_text(0), "攻击力 +5（Lv.0/3）")
  assert_eq(@src.upgrade_text(1), "击杀回血：2% 概率回复 1 HP")
  assert_eq(@src.upgrade_text(2), "攻击速度 +15%（Lv.0/3）")
  assert_eq(@src.upgrade_text(3), "三连发")
  assert_eq(@src.upgrade_text(4), "散弹：五发扇形")
  assert_eq(
    @src.upgrade_text(5),
    "旋转弹：环绕子弹，伤害 50%（Lv.0/3）",
  )
  assert_eq(@src.upgrade_text(6), "伤害保护：每 30 秒获得 2 秒无敌")
  assert_eq(
    @src.upgrade_text(7),
    "提高生命上限：最大生命 +1（Lv.0/5）",
  )
  assert_eq(@src.upgrade_text(99), "攻击力 +5（Lv.0/3）")
  // 非升级状态选择无效
  @src.choose_upgrade(0)
  assert_false(@src.is_level_up())
}

///|
test "api step moves in four directions and exposes enemies and bullets" {
  // 上
  @src.reset(1)
  let s0 = @src.player_state()
  @src.step(0.05, true, false, false, false)
  let s1 = @src.player_state()
  assert_eq(s1[0], s0[0])
  assert_true(s1[1] < s0[1])
  assert_true(s1[7] > 0.0)
  // 左
  @src.reset(1)
  let l0 = @src.player_state()
  @src.step(0.05, false, false, true, false)
  let l1 = @src.player_state()
  assert_true(l1[0] < l0[0])
  assert_eq(l1[1], l0[1])
  // 下
  @src.reset(1)
  let d0 = @src.player_state()
  @src.step(0.05, false, true, false, false)
  let d1 = @src.player_state()
  assert_true(d1[1] > d0[1])
  // 右，同时验证超大 dt 被夹到 0.05
  @src.reset(1)
  let r0 = @src.player_state()
  @src.step(1.0, false, false, false, true)
  let r1 = @src.player_state()
  assert_true(r1[0] > r0[0])
  assert_true((r1[7] - 0.05).abs() < 0.000001)
  // 刷怪后导出数据长度对齐
  let ed = @src.enemy_data()
  assert_true(ed.length() >= 4)
  assert_eq(ed.length() % 4, 0)
  let flash = @src.enemy_flash_data()
  assert_eq(flash.length(), ed.length() / 4)
  for i = 0; i < flash.length(); i = i + 1 {
    assert_true(flash[i] == 0.0 || flash[i] == 1.0)
  }
  // 鼠标瞄准：冷却结束后向鼠标方向发射子弹
  @src.reset(2)
  let p = @src.player_state()
  @src.set_mouse_aim(p[0] + 100.0, p[1], true)
  for i = 0; i < 21; i = i + 1 {
    @src.step(0.05, false, false, false, false)
  }
  let bullets = @src.bullet_data()
  assert_true(bullets.length() >= 2)
  assert_eq(bullets.length() % 2, 0)
  // 鼠标正好在玩家身上时零长度方向不发射
  @src.reset(3)
  let p3 = @src.player_state()
  @src.set_mouse_aim(p3[0], p3[1], true)
  for i = 0; i < 30; i = i + 1 {
    @src.step(0.05, false, false, false, false)
  }
  assert_eq(@src.bullet_data().length(), 0)
  // 关闭鼠标瞄准分支
  @src.set_mouse_aim(p3[0] + 50.0, p3[1], false)
  assert_eq(@src.bullet_data().length(), 0)
}

///|
test "api level up choices choose upgrade and orb and flash data" {
  let mut leveled = false
  for seed = 1; seed <= 30; seed = seed + 1 {
    @src.reset(seed)
    let mut saw_orb = false
    let mut saw_flash = false
    for i = 0; i < 800; i = i + 1 {
      if @src.is_level_up() {
        leveled = true
        break
      }
      if @src.is_game_over() {
        break
      }
      let p = @src.player_state()
      let target = nearest_enemy(@src.enemy_data(), p[0], p[1])
      @src.set_mouse_aim(target[0], target[1], true)
      @src.step(0.05, false, false, false, false)
      if @src.orb_data().length() > 0 {
        saw_orb = true
      }
      let fd = @src.enemy_flash_data()
      for j = 0; j < fd.length(); j = j + 1 {
        if fd[j] == 1.0 {
          saw_flash = true
        }
      }
      if @src.is_level_up() {
        leveled = true
        break
      }
    }
    if leveled {
      assert_true(saw_orb)
      assert_true(saw_flash)
      let choices = @src.upgrade_choices()
      assert_eq(choices.length(), 3)
      for i = 0; i < choices.length(); i = i + 1 {
        let id = choices[i]
        assert_true(id >= 0 && id <= 8)
        assert_true(@src.upgrade_text(id).length() > 0)
      }
      // 越界索引与未升级状态保护
      @src.choose_upgrade(-1)
      @src.choose_upgrade(3)
      assert_true(@src.is_level_up())
      assert_eq(@src.upgrade_choices().length(), 3)
      @src.choose_upgrade(0)
      assert_false(@src.is_level_up())
      assert_eq(@src.upgrade_choices().length(), 0)
      break
    }
  }
  assert_true(leveled)
}

///|
test "api golden slime spawn data and clear reward before claim" {
  let seed = seed_with_first_spawn_kind(4, 500)
  assert_true(seed > 0)
  @src.reset(seed)
  @src.step(0.05, false, false, false, false)
  let gold = find_enemy_kind(@src.enemy_data(), 4)
  assert_true(gold[3] >= 0.0)
  assert_eq(gold[2], 36.0)
  assert_false(@src.has_reward())
  assert_eq(@src.reward_text(), "")
  @src.clear_reward()
  assert_false(@src.has_reward())
  assert_eq(@src.reward_text(), "")
}

///|
test "api enemy bullet data from blue slime" {
  let seed = seed_with_first_spawn_kind(3, 500)
  assert_true(seed > 0)
  @src.reset(seed)
  @src.step(0.05, false, false, false, false)
  let p = @src.player_state()
  // 瞄自己一下，停止开火，避免把蓝色史莱姆杀了
  @src.set_mouse_aim(p[0], p[1], true)
  let mut seen = false
  for i = 0; i < 80; i = i + 1 {
    @src.step(0.05, false, false, false, false)
    let bd = @src.enemy_bullet_data()
    if bd.length() > 0 {
      seen = true
      assert_eq(bd.length() % 2, 0)
    }
    if @src.is_game_over() {
      break
    }
  }
  assert_true(seen)
}

///|
test "api game over after player dies" {
  @src.reset(5)
  let p = @src.player_state()
  @src.set_mouse_aim(p[0], p[1], true)
  let mut over = false
  for i = 0; i < 2000; i = i + 1 {
    @src.step(0.05, false, false, false, false)
    if @src.is_game_over() {
      over = true
      break
    }
    if @src.is_level_up() {
      @src.choose_upgrade(0)
    }
  }
  assert_true(over)
  let s = @src.player_state()
  assert_eq(s[2], 0.0)
  let elapsed = s[7]
  @src.step(0.05, false, false, false, false)
  assert_eq(@src.player_state()[7], elapsed)
}
