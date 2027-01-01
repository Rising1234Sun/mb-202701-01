///|
fn json_grid() -> String {
  (
    #|{"start":0,"count":6,"interval":5,"window":15,"step":5,"anchor":0}
  )
}

///|
test "稠密的数组输入产生两套报告、窗口和回查" {
  let payload =
    #|{"grid":{"start":0,"count":6,"interval":5,"window":15,"step":5,"anchor":0},"meters":[{"id":"甲","unit":"W","readings":[0,0,12000,12000,12000,0]}],"at":5}
  let out = match @meterpeak.report(payload) {
    Ok(v) => v
    Err(e) => fail(e)
  }
  assert_true(
    out
    is {
      "source": "index",
      "result": {
        "fixed": { "simultaneous": { "valid": 2, .. }, .. },
        "rolling": {
          "simultaneous": { "peak": { "starts": [10], .. }, .. },
          ..
        },
        ..
      },
      "selected": {
        "start": 5,
        "stop": 20,
        "sources": [{ "lines": [2, 3, 4], .. }],
        ..
      },
      ..
    },
  )
}

///|
test "CSV 指向原文件，峰值和手选窗口能够回查" {
  let payload =
    #|{"grid":{"start":0,"count":3,"interval":5,"window":15,"step":5,"anchor":0},"ids":["A"],"csv":"minute,meter,unit,value\n5,A,Wh,250\n0,A,Wh,0\n10,A,Wh,500\n"}
  let out = match @meterpeak.report(payload) {
    Ok(v) => v
    Err(e) => fail(e)
  }
  assert_true(
    out
    is {
      "source": "csv",
      "first_fixed": {
        "average_w": 3000,
        "sources": [{ "lines": [3, 2, 4], .. }],
        ..
      },
      "first_rolling": { "start": 0, .. },
      "selected": Null,
      ..
    },
  )
}

///|
test "严格数值、键和互斥输入" {
  let g = json_grid()
  for
    extra in [
      (
        #|,"unexpected":0
      ),
      (
        #|,"at":0.00000000000000000001
      ),
      (
        #|,"at":1e-400
      ),
      (
        #|,"csv":"x","ids":["A"]
      ),
      (
        #|,"at":null
      ),
      (
        #|,"at":5,"at":0
      ),
      (
        #|,"at":20
      ),
    ] {
    let payload = "{\"grid\":" +
      g +
      ",\"meters\":[{\"id\":\"A\",\"unit\":\"W\",\"readings\":[0,1,null,3,4,5]}]" +
      extra +
      "}"
    assert_true(@meterpeak.report(payload) is Err(_))
  }
}

///|
test "拒绝在数组中混用非整数、未知单位或未知键" {
  let g = json_grid()
  for
    item in [
      (
        #|{"id":"A","unit":"W","readings":[0,1.000000000000001,2,3,4,5]}
      ),
      (
        #|{"id":"A","unit":"W","readings":[0,1,2,3,4,5],"scale":2}
      ),
      (
        #|{"id":"A","unit":"kWh","readings":[0,1,2,3,4,5]}
      ),
      (
        #|{"id":"A","unit":"W","readings":[0,null,true,3,4,5]}
      ),
    ] {
    assert_true(
      @meterpeak.report("{\"grid\":" + g + ",\"meters\":[" + item + "]}")
      is Err(_),
    )
  }
}

///|
test "文件模式不用在 JSON 里转义 CSV，且不允许两个数据源" {
  let cfg = "{\"grid\":" + json_grid() + ",\"ids\":[\"A\"]}"
  let rows = csv("5,A,Wh,100\n10,A,Wh,200\n0,A,Wh,700")
  let r = @meterpeak.report(cfg, csv=rows).unwrap()
  assert_true(r is { "first_rolling": { "average_w": 4000, .. }, .. })
  assert_true(
    @meterpeak.report(
      "{\"grid\":" + json_grid() + ",\"ids\":[\"A\"],\"csv\":\"\"}",
      csv=rows,
    )
    is Err(_),
  )
}
