///|
fn output(result : Result[Json, String]) -> String {
  match result {
    Ok(v) => v.stringify()
    Err(e) => ({ "error": Json(e) } : Json).stringify()
  }
}

///|
/// 将和命令行一致的结果交给 Node 或浏览器显示。
#export_name("meterpeak")
pub fn run(input : String) -> String {
  output(@meterpeak.report(input))
}

///|
#export_name("metercsv")
pub fn with_csv(input : String, rows : String) -> String {
  output(@meterpeak.report(input, csv=rows))
}
