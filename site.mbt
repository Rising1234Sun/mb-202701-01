///|
#derive(Eq, ToJson)
pub(all) struct Share {
  id : String
  summary : Summary
  at_site_peak_wm : Int64?
}

///|
#derive(Eq, ToJson)
pub(all) struct Site {
  simultaneous : Summary
  meters : Array[Share]
  separate_total_wm : Int64?
}

///|
fn assemble(
  grid : Grid,
  meters : Array[Meter],
) -> Result[(Layout, Array[Int64], Array[Array[Int64]]), String] {
  let layout = match grid.layout() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  guard meters.length() >= 1 &&
    meters.length() <= 512 &&
    grid.count <= 1000000 / meters.length() else {
    return Err("需要 1 至 512 张表，读数总数不得超过一百万")
  }
  let aggregate = Array::make(grid.count, 0L)
  let columns = []
  let ids : Map[String, Bool] = Map([])
  for meter in meters {
    guard !ids.contains(meter.id) else {
      return Err("重复表名 \{meter.id}")
    }
    ids[meter.id] = true
    let column = match convert(grid, meter) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    columns.push(column)
    for i, v in column {
      if v < 0L {
        aggregate[i] = -1L
      } else if aggregate[i] >= 0L {
        aggregate[i] += v
      }
    }
  }
  Ok((layout, aggregate, columns))
}

///|
/// 在同一时间格上叠加。时段内任意一路缺读时，该时段不参与站点排名。
pub fn audit(grid : Grid, meters : Array[Meter]) -> Result[Site, String] {
  let (layout, aggregate, columns) = match assemble(grid, meters) {
    Ok(q) => q
    Err(e) => return Err(e)
  }
  let simultaneous = sweep(grid, layout, aggregate)
  let shares = []
  let mut all_present = true
  let mut separate = 0L
  for i, col in columns {
    let summary = sweep(grid, layout, col)
    match summary.peak {
      None => all_present = false
      Some(p) => separate += p.watt_minutes
    }
    let at_site_peak_wm = match simultaneous.peak {
      None => None
      Some(p) => {
        let k = (p.starts[0] - grid.start) / grid.interval
        let mut wm = 0L
        for j in k..<(k + layout.size) {
          wm += col[j]
        }
        Some(wm)
      }
    }
    shares.push(Share::{ id: meters[i].id, summary, at_site_peak_wm, })
  }
  Ok({
    simultaneous,
    meters: shares,
    separate_total_wm: if all_present {
      Some(separate)
    } else {
      None
    },
  })
}
