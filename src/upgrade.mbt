///|
/// 强化类型：常规强化、三连发、散弹、旋转弹和伤害保护。
/// 用 enum 而不是字符串，因为 JS 只传数字编号回来。
priv enum Upgrade {
  AttackUp
  HpUp
  HasteUp
  TripleShot
  ScatterShot
  SpinShot
  DamageProtection
  MaxHpUp
  Revive
}

///|
fn Upgrade::from_int(id : Int32) -> Upgrade {
  match id {
    1 => HpUp
    2 => HasteUp
    3 => TripleShot
    4 => ScatterShot
    5 => SpinShot
    6 => DamageProtection
    7 => MaxHpUp
    8 => Revive
    _ => AttackUp
  }
}

///|
/// 把强化作用到玩家身上。攻击力和攻击速度从 Lv0 开始，最高升到 Lv3。
fn Upgrade::apply(self : Upgrade, player : Player) -> Unit {
  match self {
    AttackUp =>
      if player.attack_level < 3 {
        player.damage = player.damage + 5.0
        player.attack_level = player.attack_level + 1
      }
    HpUp => player.heal_on_kill = true
    HasteUp =>
      if player.haste_level < 3 {
        player.interval = player.interval * 0.85
        player.haste_level = player.haste_level + 1
      }
    TripleShot => {
      player.triple_shot = true
      player.scatter_shot = false
    }
    ScatterShot => {
      player.scatter_shot = true
      player.triple_shot = false
    }
    SpinShot =>
      if player.spin_level < 3 {
        player.spin_level = player.spin_level + 1
      }
    DamageProtection => player.damage_protection = true
    MaxHpUp =>
      if player.max_hp_level < 5 {
        player.max_hp = player.max_hp + 1.0
        player.heal(1.0)
        player.max_hp_level = player.max_hp_level + 1
      }
    Revive => player.hp = player.max_hp
  }
}

///|
fn Upgrade::name(self : Upgrade, player : Player) -> String {
  match self {
    AttackUp => "攻击力 +5（Lv.\{player.attack_level}/3）"
    HpUp => "击杀回血：2% 概率回复 1 HP"
    HasteUp => "攻击速度 +15%（Lv.\{player.haste_level}/3）"
    TripleShot => "三连发"
    ScatterShot => "散弹：五发扇形"
    SpinShot => {
      let next = if player.spin_level < 3 { player.spin_level + 1 } else { 3 }
      let percent = 50 + (next - 1) * 10
      "旋转弹：环绕子弹，伤害 \{percent}%（Lv.\{player.spin_level}/3）"
    }
    DamageProtection => "伤害保护：每 30 秒获得 2 秒无敌"
    MaxHpUp =>
      "提高生命上限：最大生命 +1（Lv.\{player.max_hp_level}/5）"
    Revive => "满血复活：立即回满血量"
  }
}
