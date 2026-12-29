///|
priv struct Search {
  suite : Suite
  goals : Array[Array[Int32]]
  counts : Array[Int32]
  suffix : Array[Array[Int32]]
  pool : Array[Int32]
  chosen : Array[Int32]
  mut best : Array[Int32]
  mut score : Int32
  mut cost : Int32
  mut visits : Int32
  mut unexplored : Int32
  limit : Int32
}

///|
fn Search::gain(self : Search, i : Int32) -> Int32 {
  let mut value = 0
  for j in self.goals[i] {
    let n = self.suite.needs[j]
    if self.counts[j] < n.copies {
      value += n.weight
    }
  }
  value
}

///|
fn Search::consider(self : Search, cost : Int32, score : Int32) -> Unit {
  if score > self.score ||
    (
      score == self.score &&
      (
        cost < self.cost ||
        (cost == self.cost && self.chosen.length() < self.best.length())
      )
    ) {
    self.score = score
    self.cost = cost
    self.best = self.chosen.copy()
  }
}

///|
/// Count each uncovered copy at most once, even when many cases overlap.
fn Search::coverage_bound(self : Search, k : Int32, score : Int32) -> Int32 {
  let mut upper = score
  for j, n in self.suite.needs {
    let open = n.copies - self.counts[j]
    if open > 0 {
      upper += n.weight * open.min(self.suffix[k][j])
    }
  }
  upper
}

///|
fn Search::visit(
  self : Search,
  bounds : Bounds,
  k : Int32,
  cost : Int32,
  score : Int32,
) -> Unit {
  let upper = score + bounds.additional(k, self.suite.budget - cost)
  if self.visits >= self.limit {
    // Include the first skipped subtree AND every unvisited sibling in the
    // ceiling. No node is expanded and no incumbent changes after the limit.
    let cap = if k == self.pool.length() {
      score
    } else {
      upper.min(self.coverage_bound(k, score))
    }
    self.unexplored = self.unexplored.max(cap)
    return
  }
  self.visits += 1
  self.consider(cost, score)
  if k == self.pool.length() || upper < self.score {
    return
  }
  let bound = upper.min(self.coverage_bound(k, score))
  if bound < self.score {
    return
  }
  if bound == self.score {
    // To tie, even the best remaining gain needs at least this many cases.
    // Only prune if no tie can improve either secondary objective.
    let gain = bounds.max_gain[k]
    let required = (self.score - score + gain - 1) / gain
    let cheapest = cost + required * bounds.min_cost[k]
    if cheapest > self.cost ||
      (
        cheapest == self.cost &&
        self.chosen.length() + required >= self.best.length()
      ) {
      return
    }
  }
  let i = self.pool[k]
  let next = cost + self.suite.cases[i].cost
  if next <= self.suite.budget {
    let gain = self.gain(i)
    if gain > 0 {
      self.chosen.push(i)
      for j in self.goals[i] {
        self.counts[j] += 1
      }
      self.visit(bounds, k + 1, next, score + gain)
      for j in self.goals[i] {
        self.counts[j] -= 1
      }
      ignore(self.chosen.pop())
    }
  }
  self.visit(bounds, k + 1, cost, score)
}

///|
/// Update marginal gains only when a goal becomes saturated. Compare the
/// greedy plan against every affordable singleton to avoid density traps.
fn Search::seed(
  self : Search,
  gains : Array[Int32],
  cost : Int32,
  score : Int32,
) -> Unit {
  self.consider(cost, score)
  let affected : Array[Array[Int32]] = self.suite.needs.map(_ => [])
  for i in self.pool {
    self.chosen.push(i)
    self.consider(cost + self.suite.cases[i].cost, score + gains[i])
    ignore(self.chosen.pop())
    for j in self.goals[i] {
      affected[j].push(i)
    }
  }
  let fixed = self.chosen.length()
  let counts = self.counts.copy()
  let remaining = gains.copy()
  let mut total = cost
  let mut earned = score
  for _ in self.pool {
    let mut next = -1
    for i in self.pool {
      if remaining[i] > 0 &&
        total + self.suite.cases[i].cost <= self.suite.budget &&
        (next < 0 || compare_density(self.suite, remaining, i, next) < 0) {
        next = i
      }
    }
    if next < 0 {
      break
    }
    total += self.suite.cases[next].cost
    earned += remaining[next]
    remaining[next] = 0
    self.chosen.push(next)
    for j in self.goals[next] {
      counts[j] += 1
      if counts[j] == self.suite.needs[j].copies {
        for i in affected[j] {
          remaining[i] -= self.suite.needs[j].weight
        }
      }
    }
  }
  self.consider(total, earned)
  while self.chosen.length() > fixed {
    ignore(self.chosen.pop())
  }
}

///|

///|
fn Suite::describe(
  self : Suite,
  ids : Array[String],
  optimal : Bool,
  explored : Int32,
) -> Plan raise InputError {
  let picked = unique(ids)
  let blocked = unique(self.excluded)
  let idx = unique(self.needs.map(n => n.id))
  let lists : Array[Array[String]] = self.needs.map(_ => [])
  let possible = self.needs.map(_ => 0)
  let mut cost = 0
  let mut count = 0
  for c in self.cases {
    if blocked.contains(c.id) {
      continue
    }
    if picked.contains(c.id) {
      cost += c.cost
      count += 1
    }
    for key in c.covers {
      let j = idx[key]
      possible[j] += 1
      if picked.contains(c.id) {
        lists[j].push(c.id)
      }
    }
  }
  guard count == ids.length() &&
    cost <= self.budget &&
    self.mandatory.iter().all(x => picked.contains(x)) else {
    raise Bad("illegal selection")
  }
  let evidence : Array[Evidence] = []
  let mut target = 0
  let mut score = 0
  for j, n in self.needs {
    let missing = if lists[j].length() >= n.copies {
      0
    } else {
      n.copies - lists[j].length()
    }
    target += n.weight * n.copies
    score += n.weight * (n.copies - missing)
    evidence.push({
      need: n.id,
      witnesses: lists[j],
      missing,
      available: possible[j],
    })
  }
  { selected: ids, cost, score, target, evidence, optimal, explored, }
}

///|
fn solve(suite : Suite, limit : Int32) -> (Plan, Int32) raise InputError {
  suite.validate()
  guard limit >= 1 && limit <= 2000000 else { raise Bad("invalid node limit") }
  let idx = unique(suite.needs.map(n => n.id))
  let fixed = unique(suite.mandatory)
  let blocked = unique(suite.excluded)
  let s : Search = {
    suite,
    goals: suite.cases.map(c => c.covers.map(k => idx[k])),
    counts: suite.needs.map(_ => 0),
    suffix: [],
    pool: [],
    chosen: [],
    best: [],
    score: -1,
    cost: 0,
    visits: 0,
    unexplored: -1,
    limit,
  }
  let mut cost = 0
  let mut score = 0
  for i, c in suite.cases {
    if fixed.contains(c.id) {
      cost += c.cost
      score += s.gain(i)
      for j in s.goals[i] {
        s.counts[j] += 1
      }
      s.chosen.push(i)
    }
  }
  let gains = suite.cases.map(_ => 0)
  for i, c in suite.cases {
    if !fixed.contains(c.id) &&
      !blocked.contains(c.id) &&
      cost + c.cost <= suite.budget {
      gains[i] = s.gain(i)
      if gains[i] > 0 {
        s.pool.push(i)
      }
    }
  }
  s.pool.sort_by((a, b) => compare_density(suite, gains, a, b))
  let bounds = Bounds::new(suite, s.pool, gains)
  s.seed(gains, cost, score)
  for _ in s.pool {
    s.suffix.push([])
  }
  let sums = s.counts.map(_ => 0)
  for k = s.pool.length() - 1; k >= 0; k = k - 1 {
    for j in s.goals[s.pool[k]] {
      sums[j] += 1
    }
    s.suffix[k] = sums.copy()
  }
  s.visit(bounds, 0, cost, score)
  s.best.sort()
  let plan = suite.describe(
    s.best.map(i => suite.cases[i].id),
    s.unexplored < 0,
    s.visits,
  )
  (plan, s.score.max(s.unexplored))
}

///|
/// Maximize weighted coverage, then minimize total cost and finally case count.
/// If the search budget expires, the returned selection is still feasible.
pub fn select_cases(
  suite : Suite,
  limit~ : Int32 = 50000,
) -> Plan raise InputError {
  let (plan, _) = solve(suite, limit)
  plan
}
