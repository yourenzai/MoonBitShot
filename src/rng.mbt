///|
/// 一个极简的伪随机数发生器（xorshift32）。
/// 只依赖 Int 的位运算，不用引任何包，结果可复现。
priv struct Rng {
  mut state : Int32
}

///|
fn Rng::new(seed : Int32) -> Rng {
  { state: if seed == 0 { 1 } else { seed }, }
}

///|
/// 返回一个 0 ~ 2^31-1 之间的整数。
fn Rng::next_int(self : Rng) -> Int32 {
  let mut s = self.state
  s = s ^ (s << 13)
  s = s ^ (s >> 17)
  s = s ^ (s << 5)
  s = s & 0x7FFFFFFF
  if s == 0 {
    s = 1
  }
  self.state = s
  s
}

///|
/// 返回 [0.0, 1.0) 之间的浮点数。
fn Rng::next_double(self : Rng) -> Double {
  self.next_int().to_double() / 2147483648.0
}

///|
/// 返回 [lo, hi) 之间的浮点数。
fn Rng::range(self : Rng, lo : Double, hi : Double) -> Double {
  lo + self.next_double() * (hi - lo)
}

///|
/// 返回 [0, n) 之间的整数，n <= 0 时返回 0。
fn Rng::below(self : Rng, n : Int32) -> Int32 {
  if n <= 0 {
    return 0
  }
  self.next_int() % n
}
