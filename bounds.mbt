///|
/// Prefixes follow decreasing initial value/cost. The initial (post-mandatory)
/// marginal values can only decrease as more requirements become saturated.
/// Prefix value can exceed Int32 even though the final score cannot.
priv struct Bounds {
  costs : Array[Int32]
  credits : Array[Int64]
  min_cost : Array[Int32]
  max_gain : Array[Int32]
  quantum : Int32
  target : Int32
}

///|
fn gcd(a : Int32, b : Int32) -> Int32 {
  for x = a, y = b; ; x = y, y = x % y {
    if y == 0 {
      break x
    }
  }
}

///|
fn Bounds::new(s : Suite, pool : Array[Int32], gains : Array[Int32]) -> Bounds {
  let costs = [0]
  let credits : Array[Int64] = [0]
  let mut target = 0
  let mut quantum = 0
  for n in s.needs {
    target += n.copies * n.weight
    quantum = gcd(quantum, n.weight)
  }
  for k, i in pool {
    costs.push(costs[k] + s.cases[i].cost)
    credits.push(credits[k] + gains[i].to_int64())
  }
  let min_cost = Array::make(pool.length() + 1, 1000000)
  let max_gain = Array::make(pool.length() + 1, 0)
  for k = pool.length() - 1; k >= 0; k = k - 1 {
    min_cost[k] = min_cost[k + 1].min(s.cases[pool[k]].cost)
    max_gain[k] = max_gain[k + 1].max(gains[pool[k]])
  }
  { costs, credits, min_cost, max_gain, quantum: quantum.max(1), target, }
}

///|
/// Relax integer choices to fractions. Every feasible score is an integer
/// multiple of the weight gcd. Round down only after exact integer division.
fn Bounds::additional(self : Bounds, k : Int32, budget : Int32) -> Int32 {
  let cap = self.costs[k] + budget
  let mut lo = k
  let mut hi = self.costs.length()
  while lo + 1 < hi {
    let mid = (lo + hi) / 2
    if self.costs[mid] <= cap {
      lo = mid
    } else {
      hi = mid
    }
  }
  let mut gain = self.credits[lo] - self.credits[k]
  if hi < self.costs.length() {
    // All free cases fit before this strictly positive cost.
    gain += (self.credits[hi] - self.credits[lo]) *
      (cap - self.costs[lo]).to_int64() /
      (self.costs[hi] - self.costs[lo]).to_int64()
  }
  let safe = if gain > self.target.to_int64() {
    self.target
  } else {
    gain.to_int()
  }
  safe - safe % self.quantum
}

///|
/// Exact comparison avoids floating-point epsilons and 32-bit overflow.
/// Input order breaks ties, including between two zero-cost candidates.
fn compare_density(
  s : Suite,
  gains : Array[Int32],
  a : Int32,
  b : Int32,
) -> Int32 {
  let x = gains[a].to_int64() * s.cases[b].cost.to_int64()
  let y = gains[b].to_int64() * s.cases[a].cost.to_int64()
  if x == y {
    a.compare(b)
  } else {
    y.compare(x)
  }
}
