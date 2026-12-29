///|
/// Observed case durations in the same integer unit as the suite budget.
#derive(FromJson, ToJson, Eq)
pub(all) struct Timing {
  id : String
  samples : Array[Int32]
}

///|
/// Replace observed costs with the nearest-rank 90th percentile. Missing
/// observations keep their declared cost. No caller-owned array is sorted.
pub fn Suite::with_timings(
  self : Suite,
  timings : Array[Timing],
) -> Suite raise InputError {
  guard timings.length() <= self.cases.length() && self.cases.length() <= 512 else {
    raise Bad("too many timing records")
  }
  let indexes = unique(self.cases.map(c => c.id))
  ignore(unique(timings.map(t => t.id)))
  let cases = self.cases.copy()
  for timing in timings {
    guard indexes.get(timing.id) is Some(i) else {
      raise Bad("unknown timing case " + timing.id)
    }
    guard !timing.samples.is_empty() &&
      timing.samples.length() <= 512 &&
      timing.samples.iter().all(d => d >= 0 && d <= 1000000) else {
      raise Bad("invalid duration samples for " + timing.id)
    }
    guard cases[i].cost >= 0 && cases[i].cost <= 1000000 else {
      raise Bad("cost out of range for " + timing.id)
    }
    let sorted = timing.samples.copy()
    sorted.sort()
    let rank = (9 * sorted.length() + 9) / 10
    cases[i] = { ..cases[i], cost: sorted[rank - 1], }
  }
  let result = { ..self, cases, }
  result.validate()
  result
}

///|
/// Cheapest additions for ONE need while keeping the current selection.
/// An unavailable copy requires new coverage, even with unlimited time.
#derive(ToJson, Eq)
pub(all) struct Gap {
  need : String
  additions : Array[String]
  extra_cost : Int32
  extra_budget : Int32
  unavailable : Int32
}

///|
/// The best achievable score lies in [plan.score, score_ceiling]. Matching
/// endpoints alone do not certify either tie-break objective.
#derive(ToJson, Eq)
pub(all) struct Review {
  plan : Plan
  score_ceiling : Int32
  gaps : Array[Gap]
}

///|
/// Run the same search as select_cases and explain remaining gaps. Overlapping
/// cases can appear in more than one suggestion, so costs are not additive.
pub fn review(suite : Suite, limit~ : Int32 = 50000) -> Review raise InputError {
  let (plan, score_ceiling) = solve(suite, limit)
  let selected = unique(plan.selected)
  let excluded = unique(suite.excluded)
  let index = unique(suite.needs.map(n => n.id))
  let candidates : Array[Array[Int32]] = suite.needs.map(_ => [])
  for i, c in suite.cases {
    if selected.contains(c.id) || excluded.contains(c.id) {
      continue
    }
    for goal in c.covers {
      candidates[index[goal]].push(i)
    }
  }
  let gaps : Array[Gap] = []
  for j, e in plan.evidence {
    if e.missing == 0 {
      continue
    }
    let options = candidates[j]
    options.sort_by((a, b) => {
      let diff = suite.cases[a].cost - suite.cases[b].cost
      if diff != 0 {
        diff
      } else {
        a.compare(b)
      }
    })
    let mut extra_cost = 0
    let additions = []
    for i in options {
      if additions.length() == e.missing {
        break
      }
      additions.push(suite.cases[i].id)
      extra_cost += suite.cases[i].cost
    }
    gaps.push({
      need: e.need,
      additions,
      extra_cost,
      extra_budget: (extra_cost + plan.cost - suite.budget).max(0),
      unavailable: e.missing - additions.length(),
    })
  }
  { plan, score_ceiling, gaps, }
}
