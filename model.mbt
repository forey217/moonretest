///|
#derive(FromJson, ToJson, Eq)
pub(all) struct Need {
  id : String
  copies : Int32
  weight : Int32
}

///|
#derive(FromJson, ToJson, Eq)
pub(all) struct Case {
  id : String
  cost : Int32
  covers : Array[String]
}

///|
#derive(FromJson, ToJson, Eq)
pub(all) struct Suite {
  needs : Array[Need]
  cases : Array[Case]
  mandatory : Array[String]
  excluded : Array[String]
  budget : Int32
}

///|
#derive(FromJson, ToJson, Eq)
pub(all) struct Evidence {
  need : String
  witnesses : Array[String]
  missing : Int32
  available : Int32
}

///|
#derive(FromJson, ToJson, Eq)
pub(all) struct Plan {
  selected : Array[String]
  cost : Int32
  score : Int32
  target : Int32
  evidence : Array[Evidence]
  optimal : Bool
  explored : Int32
}

///|
pub extend Need with Eq::{equal, not_equal}

///|
pub extend Need with ToJson::{to_json}

///|
pub extend Need with @json.FromJson::{from_json}

///|
pub extend Case with Eq::{equal, not_equal}

///|
pub extend Case with ToJson::{to_json}

///|
pub extend Case with @json.FromJson::{from_json}

///|
pub extend Suite with Eq::{equal, not_equal}

///|
pub extend Suite with ToJson::{to_json}

///|
pub extend Suite with @json.FromJson::{from_json}

///|
pub extend Evidence with Eq::{equal, not_equal}

///|
pub extend Evidence with ToJson::{to_json}

///|
pub extend Evidence with @json.FromJson::{from_json}

///|
pub extend Plan with Eq::{equal, not_equal}

///|
pub extend Plan with ToJson::{to_json}

///|
pub extend Plan with @json.FromJson::{from_json}
