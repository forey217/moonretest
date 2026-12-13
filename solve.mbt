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
  mut stopped : Bool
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
fn Search::visit(self : Search, k : Int32, cost : Int32, score : Int32) -> Unit {
  if self.visits >= self.limit {
    self.stopped = true
    return
  }
  self.visits += 1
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
  if k == self.pool.length() {
    return
  }
  // Even buying every remaining case cannot cover more than this.
  let mut upper = score
  for j, n in self.suite.needs {
    let open = n.copies - self.counts[j]
    if open > 0 {
      upper += n.weight *
        (if open < self.suffix[k][j] { open } else { self.suffix[k][j] })
    }
  }
  if upper < self.score ||
    (
      upper == self.score &&
      (
        cost > self.cost ||
        (cost == self.cost && self.chosen.length() >= self.best.length())
      )
    ) {
    return
  }
  let i = self.pool[k]
  let next = cost + self.suite.cases[i].cost
  let gain = self.gain(i)
  if gain > 0 && next <= self.suite.budget {
    self.chosen.push(i)
    for j in self.goals[i] {
      self.counts[j] += 1
    }
    self.visit(k + 1, next, score + gain)
    for j in self.goals[i] {
      self.counts[j] -= 1
    }
    ignore(self.chosen.pop())
  }
  if !self.stopped {
    self.visit(k + 1, cost, score)
  }
}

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
pub fn select_cases(
  suite : Suite,
  limit~ : Int32 = 50000,
) -> Plan raise InputError {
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
    stopped: false,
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
    } else if !blocked.contains(c.id) {
      s.pool.push(i)
    }
  }
  // Build a useful incumbent even if the caller allows only one DFS node.
  let density = suite.cases.map(c => {
    if c.cost == 0 {
      0.0
    } else {
      c.cost.to_double()
    }
  })
  for i in s.pool {
    density[i] = s.gain(i).to_double() /
      (if density[i] == 0 { 0.0000001 } else { density[i] })
  }
  s.pool.sort_by((a, b) => {
    if density[a] == density[b] {
      a.compare(b)
    } else {
      density[b].compare(density[a])
    }
  })
  s.best = s.chosen.copy()
  s.cost = cost
  s.score = score
  let base = s.counts.copy()
  for i in s.pool {
    let gain = s.gain(i)
    if gain > 0 && s.cost + suite.cases[i].cost <= suite.budget {
      s.best.push(i)
      s.score += gain
      s.cost += suite.cases[i].cost
      for j in s.goals[i] {
        s.counts[j] += 1
      }
    }
    s.suffix.push([])
  }
  for j, v in base {
    s.counts[j] = v
  }
  let sums = base.map(_ => 0)
  for k = s.pool.length() - 1; k >= 0; k = k - 1 {
    for j in s.goals[s.pool[k]] {
      sums[j] += 1
    }
    s.suffix[k] = sums.copy()
  }
  s.visit(0, cost, score)
  s.best.sort()
  suite.describe(s.best.map(i => suite.cases[i].id), !s.stopped, s.visits)
}
