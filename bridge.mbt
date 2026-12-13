///|
fn execute(request : String) -> Json raise {
  guard request.length() <= 3000000 else { raise Bad("request too large") }
  guard @json.parse(request) is Object(fields) &&
    fields.get("input") is Some(data) else {
    raise Bad("expected input")
  }
  let input : Suite = @json.from_json(data)
  if fields.get("audit") is Some(value) {
    let plan : Plan = @json.from_json(value)
    audit(input, plan)
    return Json::boolean(true)
  }
  if fields.get("selected") is Some(ids) {
    return evaluate(input, @json.from_json(ids)).to_json()
  }
  let limit : Int32 = @json.from_json(
    fields.get("limit").unwrap_or(Json::number(50000)),
  )
  select_cases(input, limit~).to_json()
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
