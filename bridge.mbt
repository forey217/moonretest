///|
fn execute(request : String) -> Json raise {
  guard parse_request(request) is Object(fields) &&
    fields.get("input") is Some(data) else {
    raise Bad("expected input")
  }
  let options = fields.length() -
    1 -
    (if fields.contains("timings") { 1 } else { 0 })
  let reviewing = fields.get("review") is Some(True)
  guard options == 0 ||
    (
      options == 1 &&
      (
        fields.contains("audit") ||
        fields.contains("selected") ||
        fields.contains("limit") ||
        reviewing
      )
    ) ||
    (options == 2 && reviewing && fields.contains("limit")) else {
    raise Bad("unexpected or conflicting option")
  }
  let original : Suite = @json.from_json(data)
  guard data == original.to_json() else {
    raise Bad("unknown input field or noninteger")
  }
  let input = if fields.get("timings") is Some(records) {
    let timings : Array[Timing] = @json.from_json(records)
    guard records == @json.to_json(timings) else {
      raise Bad("unexpected timing field")
    }
    original.with_timings(timings)
  } else {
    original
  }
  if fields.get("audit") is Some(value) {
    let plan : Plan = @json.from_json(value)
    guard value == plan.to_json() else {
      raise Bad("unknown result field or noninteger")
    }
    audit(input, plan)
    return Json::boolean(true)
  }
  if fields.get("selected") is Some(ids) {
    return evaluate(input, @json.from_json(ids)).to_json()
  }
  let limit : Int32 = @json.from_json(
    fields.get("limit").unwrap_or(Json::number(50000)),
  )
  if fields.get("limit") is Some(v) && v != Json::number(limit.to_double()) {
    raise Bad("expected integer limit")
  }
  if reviewing {
    @json.to_json(review(input, limit~))
  } else {
    select_cases(input, limit~).to_json()
  }
}

///|
pub fn run_json(request : String) -> String {
  try {
    let result = execute(request)
    Json::object(Map([("ok", Json::boolean(true)), ("result", result)])).stringify()
  } catch {
    e => {
      let message = match e {
        InputError::Bad(s) => s
        _ => "invalid JSON or field type"
      }
      Json::object(
        Map([("ok", Json::boolean(false)), ("error", Json::string(message))]),
      ).stringify()
    }
  }
}
