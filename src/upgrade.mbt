///|
/// 强化类型：三种常规强化、三连发和五发扇形散弹。
/// 用 enum 而不是字符串，因为 JS 只传数字编号回来。
priv enum Upgrade {
  AttackUp
  HpUp
  HasteUp
  TripleShot
  ScatterShot
}

///|
fn Upgrade::from_int(id : Int32) -> Upgrade {
  match id {
    1 => HpUp
    2 => HasteUp
    3 => TripleShot
    4 => ScatterShot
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
    TripleShot => player.triple_shot = true
    ScatterShot => {
      player.scatter_shot = true
      player.triple_shot = false
    }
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
  }
}
