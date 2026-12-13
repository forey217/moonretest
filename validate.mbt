///|
pub suberror InputError {
  Bad(String)
}

///|
fn unique(ids : Array[String]) -> Map[String, Int32] raise InputError {
  let m : Map[String, Int32] = Map([])
  for i, id in ids {
    guard !id.trim().is_empty() && id.length() <= 128 && !m.contains(id) else {
      raise Bad("empty, long or repeated id " + id)
    }
    m[id] = i
  }
  m
}

///|
pub fn Suite::validate(self : Suite) -> Unit raise InputError {
  guard self.needs.length() <= 512 &&
    self.cases.length() <= 512 &&
    self.budget >= 0 &&
    self.budget <= 1000000000 else {
    raise Bad("size or budget out of range")
  }
  let goals = unique(self.needs.map(x => x.id))
  for n in self.needs {
    guard n.copies >= 1 && n.copies <= 32 && n.weight >= 1 && n.weight <= 10000 else {
      raise Bad("bad weight or copies for " + n.id)
    }
  }
  let ids = unique(self.cases.map(x => x.id))
  for c in self.cases {
    guard c.cost >= 0 && c.cost <= 1000000 else {
      raise Bad("cost out of range for " + c.id)
    }
    ignore(unique(c.covers))
    for id in c.covers {
      guard goals.contains(id) else { raise Bad("unknown requirement " + id) }
    }
  }
  let banned = unique(self.excluded)
  for id in self.excluded {
    guard ids.contains(id) else { raise Bad("unknown exclusion " + id) }
  }
  ignore(unique(self.mandatory))
  let mut cost = 0
  for id in self.mandatory {
    guard ids.contains(id) && !banned.contains(id) else {
      raise Bad("unknown or excluded mandatory case " + id)
    }
    cost += self.cases[ids[id]].cost
  }
  guard cost <= self.budget else { raise Bad("mandatory cases exceed budget") }
}
