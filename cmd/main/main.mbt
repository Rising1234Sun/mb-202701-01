///|
/// Node 的参数含解释器和脚本名，其他后端只含程序名。
#cfg(target="js")
const Offset : Int32 = 2

///|
#cfg(not(target="js"))
const Offset : Int32 = 1

///|
fn main {
  let args = @env.args()
  if args.length() == Offset + 1 &&
    (args[Offset] == "--help" || args[Offset] == "-h") {
    println("电表需量复核。无参数运行内置示例。")
    println("moon run cmd/main -- '<JSON>'")
    println(
      "moon build --target js --release bridge && node report.cjs 输入.json [读数.csv]",
    )
    return
  }
  let result = if args.length() <= Offset {
    let demo =
      #|{"grid":{"start":0,"count":6,"interval":5,"window":15,"step":5,"anchor":0},"meters":[{"id":"车间","unit":"W","readings":[0,0,12000,12000,12000,0]}],"at":5}
    @meterpeak.report(demo)
  } else if args.length() == Offset + 1 {
    @meterpeak.report(args[Offset])
  } else {
    Err("只接受一个 JSON 参数，使用 --help 查看文件用法")
  }
  match result {
    Ok(v) => println(v.stringify())
    Err(msg) => {
      println(({ "error": Json(msg) } : Json).stringify())
      @env.exit(2)
    }
  }
}
