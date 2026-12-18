///|
/// 强化类型：三种常规强化和一个低概率三连发。
/// 用 enum 而不是字符串，因为 JS 只传数字编号回来。
priv enum Upgrade {
  AttackUp
  HpUp
  HasteUp
  TripleShot
}

///|
fn Upgrade::from_int(id : Int32) -> Upgrade {
  match id {
    1 => HpUp
    2 => HasteUp
    3 => TripleShot
    _ => AttackUp
  }
}

///|
/// 把强化作用到玩家身上。注意这里不暂停、不回血以外的副作用，
/// 保持"一个选项只改一件事"。
fn Upgrade::apply(self : Upgrade, player : Player) -> Unit {
  match self {
    AttackUp => player.damage = player.damage + 5.0
    HpUp => player.heal_on_kill = true
    HasteUp => player.interval = player.interval * 0.85
    TripleShot => player.triple_shot = true
  }
}

///|
fn Upgrade::name(self : Upgrade) -> String {
  match self {
    AttackUp => "攻击力 +5"
    HpUp => "击杀回血：2% 概率回复 1 HP"
    HasteUp => "攻击速度 +15%"
    TripleShot => "三连发"
  }
}
