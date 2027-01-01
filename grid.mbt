///|
/// 所有时间都是同一时基上的整数分钟。每条读数覆盖 [起点, 起点 + interval)。
#derive(Eq, ToJson, FromJson)
pub(all) struct Grid {
  start : Int32
  count : Int32
  interval : Int32
  window : Int32
  step : Int32
  anchor : Int32
}

///|
#derive(Eq, ToJson)
pub(all) struct Layout {
  offset : Int32
  size : Int32
  stride : Int32
  windows : Int32
  unused_tail : Int32
}

///|
pub fn Grid::layout(self : Grid) -> Result[Layout, String] {
  guard self.start >= 0 &&
    self.anchor >= 0 &&
    self.count > 0 &&
    self.count <= 1000000 else {
    return Err(
      "起点和锚点必须为非负分钟，读数个数须在 1 至 1000000 之间",
    )
  }
  guard self.window > 0 &&
    self.window <= 1440 &&
    self.interval > 0 &&
    self.step > 0 &&
    self.window % self.step == 0 &&
    self.step % self.interval == 0 else {
    return Err(
      "窗口需在 1 至 1440 分钟之间，步长须整除窗口，采样间隔须整除步长",
    )
  }
  guard self.start.to_int64() + self.count.to_int64() * self.interval.to_int64() <=
    2147483647L else {
    return Err("时间范围超出支持的分钟数")
  }
  let delta = (self.anchor - self.start) % self.step
  guard delta % self.interval == 0 else {
    return Err("窗口起点和读数未落在同一采样格点")
  }
  let phase = (delta + self.step) % self.step / self.interval
  let offset = if phase < self.count { phase } else { self.count }
  let size = self.window / self.interval
  let stride = self.step / self.interval
  let remaining = self.count - offset
  let windows = if remaining < size {
    0
  } else {
    1 + (remaining - size) / stride
  }
  let unused_tail = if windows == 0 {
    remaining
  } else {
    (remaining - size) % stride
  }
  Ok({ offset, size, stride, windows, unused_tail, })
}
