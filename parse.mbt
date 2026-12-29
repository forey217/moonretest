///|
/// Keep numeric tokens until validation so a rounded Double cannot disguise
/// a fractional amount (for example 1.00000000000000001).
fn require_integers(value : Json) -> Unit raise InputError {
  match value {
    Number(_, repr=Some(raw)) =>
      for ch in raw {
        guard ch == '-' || (ch >= '0' && ch <= '9') else {
          raise Bad("expected an integer token")
        }
      }
    Array(items) =>
      for item in items {
        require_integers(item)
      }
    Object(fields) =>
      for _, field in fields {
        require_integers(field)
      }
    _ => ()
  }
}

///|
fn parse_request(request : String) -> Json raise {
  guard request.length() <= 3000000 else { raise Bad("request too large") }
  let data = @json.parse(
    request,
    reject_duplicate_keys=true,
    preserve_number_repr=true,
  )
  require_integers(data)
  data
}
