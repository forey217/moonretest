///|
/// Recompute every witness. Replay the bounded search if optimality is claimed.
pub fn audit(s : Suite, p : Plan) -> Unit raise InputError {
  s.validate()
  guard (p.explored > 0 || (!p.optimal && p.explored == 0)) &&
    p.explored <= 2000000 &&
    s.describe(p.selected, p.optimal, p.explored) == p else {
    raise Bad("evidence does not match the selected cases")
  }
  if p.optimal {
    let best = select_cases(s, limit=p.explored)
    guard best.optimal &&
      best.score == p.score &&
      best.cost == p.cost &&
      best.selected.length() == p.selected.length() else {
      raise Bad("unverified optimum")
    }
  }
}

///|
/// Score a supplied CI selection without running the optimizer.
pub fn evaluate(s : Suite, ids : Array[String]) -> Plan raise InputError {
  s.validate()
  s.describe(ids, false, 0)
}
