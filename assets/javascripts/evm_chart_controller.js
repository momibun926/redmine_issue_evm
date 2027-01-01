// Charts of the EVM plugin, drawn with the Chart.js of Redmine.
//
// Written the same way as Redmine's own charts (for example
// app/javascript/controllers/reports/details_controller.js): a Stimulus
// controller that reads its data from a <template> as JSON and loads
// Chart.js lazily from Redmine's importmap. The markup is made by
// EvmChartHelper#evm_chart_tag:
//
//   <div data-controller="evm-chart" data-evm-chart-kind-value="project">
//     <template data-evm-chart-target="data">{"labels": [...], "series": {...}, ...}</template>
//     <canvas data-evm-chart-target="canvas"></canvas>
//   </div>
//
// Kinds: "project" (main EVM chart), "basic" (breakdown by version, parent
// issue or tracker), "assignee" (breakdown by assignee) and "performance"
// (SPI, CPI and CR). Labels are dates as "YYYY-MM-DD".
import { Controller } from "@hotwired/stimulus"
import { application } from "controllers/application"

// The series that is hidden at first
const EAC_DAILY = "eac_daily"
// The size of the main chart on paper (A4 landscape, 277mm wide): sharper than the screen
const PRINT_SIZE = { width: 1040, height: 620, pixelRatio: 2 }
const NO_FILL = "rgba(0, 0, 0, 0)"

// Colors of the values, the same as the cards of the main page
// (the --evm-pv, --evm-ev and --evm-ac variables of issue_evm.css).
const COLORS = {
  pv: "#2a5885", ev: "#1c8c6a", ac: "#d4761a", bac: "#8a96a3", baseline: "#5c6670",
  spi: "#2a5885", cpi: "#8a5cb8", cr: "#2b2f33"
}
// The lines of the values are told apart by the shape of their points too, not by the color
// only. The filled shapes and the hollow one differ in monochrome as well.
const POINT_SHAPES = {
  pv_actual: "circle", ev: "triangle", ac: "rect",
  spi: "circle", cpi: "triangle", cr: "rect"
}
const HOLLOW_SHAPES = ["triangle"]
// At most about this many shapes on a line, so that a long project stays readable
const SHAPES_PER_LINE = 24
// The series that take their color from the color scheme of the page (CSS variables)
const SCHEME_COLORS = {
  pv_actual: "--evm-pv", ev: "--evm-ev", ac: "--evm-ac", pv_daily: "--evm-pv",
  eac: "--evm-ac", ac_forecast: "--evm-ac", ev_forecast: "--evm-ev"
}
// Dashed lines (BAC and the forecasts): thin, and each forecast has its own dashes.
const DASHED = { borderDash: [6, 4], borderWidth: 1.5 }

// A line of the chart. Options are Chart.js dataset options.
function line(key, label, color, options = {}) {
  return {
    key: key,
    dataset: Object.assign({
      type: "line", label: label, borderColor: color, backgroundColor: color,
      borderWidth: 2, pointRadius: 1, tension: 0, spanGaps: true, fill: false
    }, options)
  }
}

// A dashed line without points (BAC).
function dashedLine(key, label, color) {
  return line(key, label, color, Object.assign({ pointRadius: 0, backgroundColor: NO_FILL }, DASHED))
}

// A color with transparency: "#2a5885" and 0.25 -> "rgba(42, 88, 133, 0.25)"
function faint(hex, alpha) {
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16))
  return `rgba(${r}, ${g}, ${b}, ${alpha})`
}

// A dashed line of a forecast (and of the daily EAC). The thin dashes, not a faint color,
// tell that it is an estimate: a faint line is hard to see.
function forecastLine(key, label, color, options = {}) {
  const forecast = dashedLine(key, label, color)
  Object.assign(forecast.dataset, options)
  return forecast
}

// The name of a series that is a word, in the language of the user
// (data.seriesLabels, from the locale); abbreviations such as PV stay as they are.
function word(data, key, fallback) {
  return (data.seriesLabels || {})[key] || fallback
}

const PV = line("pv_actual", "PV", COLORS.pv)
const EV = line("ev", "EV", COLORS.ev)
const AC = line("ac", "AC", COLORS.ac)

// The PV of the baseline.
function baselineLine(data) {
  return line("pv_baseline", word(data, "pv_baseline", "Baseline"), COLORS.baseline, { pointRadius: 0, borderWidth: 1.5 })
}

// The same for the breakdowns: only when a baseline is used.
function breakdownBaseline(data) {
  return ((data.series || {}).pv_baseline || []).length > 0 ? [baselineLine(data)] : []
}

// Series of each kind of chart, in the order of the legend.
const SERIES = {
  project: (data) => [
    PV, EV, AC,
    baselineLine(data),
    dashedLine("bac", "BAC", COLORS.bac),
    // Hidden at first: a click on the legend shows it (see EvmChartController#limitAxis)
    forecastLine(EAC_DAILY, word(data, EAC_DAILY, "Daily EAC"), COLORS.bac, { hidden: true }),
    // The same color as the forecast of AC, so its dashes are longer
    forecastLine("eac", "EAC", COLORS.ac, { borderDash: [14, 4] }),
    forecastLine("ac_forecast", word(data, "ac_forecast", "AC Forecast"), COLORS.ac),
    forecastLine("ev_forecast", word(data, "ev_forecast", "EV Forecast"), COLORS.ev, { borderDash: [2, 3] }),
    { key: "pv_daily",
      dataset: { type: "bar", label: word(data, "pv_daily", "PV Daily"), borderColor: faint(COLORS.pv, 0.25),
                 backgroundColor: faint(COLORS.pv, 0.25), borderWidth: 1, order: 1 } }
  ],
  basic: (data) => [PV, EV, AC, ...breakdownBaseline(data)],
  assignee: (data) => [
    PV, EV, AC, ...breakdownBaseline(data),
    line("pv_daily", data.pvDailyLabel, faint(COLORS.pv, 0.25),
         { borderWidth: 1, pointRadius: 0, stepped: true, spanGaps: false, fill: "origin", order: 1 })
  ],
  performance: () => [
    line("spi", "SPI", COLORS.spi, { pointRadius: 0, borderWidth: 2.5 }),
    line("cpi", "CPI", COLORS.cpi, { pointRadius: 0, borderWidth: 2.5 }),
    line("cr", "CR", COLORS.cr, { pointRadius: 0, borderWidth: 2.5 })
  ]
}

// The dataset of a series with the colors of the color scheme and the shape of its points.
// The series without a shape are drawn as a line in the legend (with their dashes).
function styledDataset(key, dataset, element, count) {
  const styled = Object.assign({}, dataset)
  if (SCHEME_COLORS[key]) {
    let color = pageColor(element, SCHEME_COLORS[key], dataset.borderColor)
    if (key === "pv_daily") color = faint(color, 0.25)
    styled.borderColor = color
    // the dashed lines and the line of PV per day of an assignee keep their own fill
    if (dataset.backgroundColor !== NO_FILL && !dataset.borderDash) styled.backgroundColor = color
  }
  const shape = POINT_SHAPES[key]
  if (shape) {
    const step = Math.max(1, Math.ceil(count / SHAPES_PER_LINE))
    styled.pointStyle = shape
    styled.pointRadius = (context) => context.dataIndex % step === 0 ? 4 : 0
    styled.pointHoverRadius = 6
    styled.pointBorderWidth = 2
    if (HOLLOW_SHAPES.includes(shape)) styled.pointBackgroundColor = surfaceColor(element)
  }
  return styled
}

// The mark of a series in the legend, as it looks in the chart: its line with its dashes and,
// on the lines of the values, the shape of its points; a box for bars. Chart.js draws a
// canvas given as the point style as it is.
const LEGEND_MARK = { width: 28, height: 12 }

function legendMark(dataset, type, surface) {
  const canvas = document.createElement("canvas")
  Object.assign(canvas, LEGEND_MARK)
  const ctx = canvas.getContext("2d")
  const { width, height } = LEGEND_MARK
  if ((dataset.type || type) === "bar") {
    ctx.fillStyle = dataset.backgroundColor
    ctx.fillRect(4, 1, width - 8, height - 2)
    return canvas
  }
  ctx.strokeStyle = dataset.borderColor
  ctx.lineWidth = 2
  ctx.setLineDash(dataset.borderDash || [])
  ctx.beginPath()
  ctx.moveTo(0, height / 2)
  ctx.lineTo(width, height / 2)
  ctx.stroke()
  if (POINT_SHAPES[dataset.key]) drawShape(ctx, dataset, width / 2, height / 2, surface)
  return canvas
}

function drawShape(ctx, dataset, x, y, surface) {
  const shape = POINT_SHAPES[dataset.key]
  ctx.setLineDash([])
  ctx.fillStyle = HOLLOW_SHAPES.includes(shape) ? surface : dataset.borderColor
  ctx.beginPath()
  if (shape === "circle") ctx.arc(x, y, 4, 0, 2 * Math.PI)
  if (shape === "rect") ctx.rect(x - 4, y - 4, 8, 8)
  if (shape === "triangle") {
    ctx.moveTo(x, y - 5)
    ctx.lineTo(x + 5, y + 4)
    ctx.lineTo(x - 5, y + 4)
    ctx.closePath()
  }
  ctx.fill()
  ctx.stroke()
}

// The labels of the legend: the ones of Chart.js, each with the mark of its series.
function legendLabels(chart) {
  const defaults = chart.constructor.defaults.plugins.legend.labels
  return defaults.generateLabels(chart).map((item) =>
    Object.assign(item, {
      pointStyle: legendMark(chart.data.datasets[item.datasetIndex], chart.config.type, surfaceColor(chart.canvas))
    }))
}

// "YYYY-MM-DD" as a local date (no time zone shift).
function parseDate(label) {
  const [year, month, day] = label.split("-").map(Number)
  return new Date(year, month - 1, day)
}

// A function that formats a label ("YYYY-MM-DD") in the language of the page
// (Intl.DateTimeFormat options).
function dateFormat(options) {
  const format = new Intl.DateTimeFormat(document.documentElement.lang || undefined, options)
  return (label) => format.format(parseDate(label))
}

// Vertical line of the basis date and horizontal lines (SPI = 1, working
// hours of a day), drawn over the datasets. Replaces chartjs-plugin-annotation.
const guideLines = {
  id: "evmGuideLines",
  afterDatasetsDraw(chart, _args, options) {
    const { ctx, chartArea, scales } = chart
    ctx.save()
    const index = chart.data.labels.indexOf(options.basisDate)
    if (index >= 0) {
      const x = scales.x.getPixelForValue(index)
      drawLine(ctx, x, chartArea.top, x, chartArea.bottom, "darkred", 1)
      drawTag(ctx, options.basisDateLabel, x, chartArea.top)
    }
    for (const guide of options.horizontal || []) {
      const y = scales.y.getPixelForValue(guide.value)
      if (y >= chartArea.top && y <= chartArea.bottom) {
        drawLine(ctx, chartArea.left, y, chartArea.right, y, guide.color, guide.width, guide.dash)
        if (guide.label) drawNote(ctx, guide.label, chartArea.left + 6, y + 14, guide.color)
      }
    }
    ctx.restore()
  },
  // The band of "late" under the threshold, behind the lines.
  beforeDatasetsDraw(chart, _args, options) {
    const band = options.band
    if (!band) return
    const { ctx, chartArea, scales } = chart
    const top = Math.max(chartArea.top, Math.min(chartArea.bottom, scales.y.getPixelForValue(band.value)))
    ctx.save()
    ctx.fillStyle = band.color
    ctx.fillRect(chartArea.left, top, chartArea.right - chartArea.left, chartArea.bottom - top)
    ctx.restore()
  }
}

// A small text at the left end of a horizontal line (the threshold of late).
function drawNote(ctx, text, x, y, color) {
  ctx.font = "11px sans-serif"
  ctx.fillStyle = color
  ctx.textAlign = "left"
  ctx.textBaseline = "alphabetic"
  ctx.fillText(text, x, y)
}

// A straight line from (x1, y1) to (x2, y2), solid unless dash is given.
function drawLine(ctx, x1, y1, x2, y2, color, width, dash = []) {
  ctx.beginPath()
  ctx.strokeStyle = color
  ctx.lineWidth = width
  ctx.setLineDash(dash)
  ctx.moveTo(x1, y1)
  ctx.lineTo(x2, y2)
  ctx.stroke()
  ctx.setLineDash([])
}

// Label of the basis date at the top of its line: white text on a dark box.
function drawTag(ctx, text, x, top) {
  if (!text) return
  ctx.font = "bold 12px sans-serif"
  const width = ctx.measureText(text).width + 12
  const height = 20
  ctx.fillStyle = "rgba(0, 0, 0, 0.8)"
  ctx.beginPath()
  if (ctx.roundRect) {
    ctx.roundRect(x - width / 2, top, width, height, 6)
  } else {
    ctx.rect(x - width / 2, top, width, height)
  }
  ctx.fill()
  ctx.fillStyle = "white"
  ctx.textAlign = "center"
  ctx.textBaseline = "middle"
  ctx.fillText(text, x, top + height / 2)
}

// A color of the page (a CSS variable of .evm-page, so that the color scheme
// of the setting applies), or the fallback outside of it.
function pageColor(element, name, fallback) {
  const value = getComputedStyle(element).getPropertyValue(name).trim()
  return value || fallback
}

// The background of the page, for the inside of the hollow shapes
function surfaceColor(element) {
  return pageColor(element, "--evm-surface", "#fff")
}

// The thresholds of late of SPI, CPI and CR: one line for each value, with the
// names of the indicators that have it ("SPI, CPI: 0.90 or less is late").
function thresholdLines(data, element) {
  const thresholds = data.thresholds || {}
  const byValue = {}
  for (const name of ["spi", "cpi", "cr"]) {
    if (typeof thresholds[name] !== "number") continue
    ;(byValue[thresholds[name]] = byValue[thresholds[name]] || []).push(name.toUpperCase())
  }
  const color = pageColor(element, "--evm-late-line", "#d4521a")
  return Object.entries(byValue).map(([value, names]) => ({
    value: Number(value), color: color, width: 1.5, dash: [6, 4],
    label: (data.thresholdLabel || "{names}: {value}")
      .replace("{names}", names.join(", ")).replace("{value}", Number(value).toFixed(2))
  }))
}

// The band under the threshold, when SPI, CPI and CR have the same one.
function thresholdBand(data, element) {
  const values = Object.values(data.thresholds || {}).filter((value) => typeof value === "number")
  if (values.length === 0 || new Set(values).size !== 1) return null
  const color = pageColor(element, "--evm-late-band", "rgba(255, 227, 214, 0.6)")
  return { value: values[0], color: color }
}

// The horizontal lines of a kind of chart: SPI = 1 and the thresholds of late
// (performance), the working hours of a day (assignee), none for the others.
function horizontalLines(kind, data, element) {
  if (kind === "performance") {
    return [{ value: 1, color: "#8a96a3", width: 1 }].concat(thresholdLines(data, element))
  }
  if (kind === "assignee") return [{ value: data.workingHours, color: "red", width: 1 }]
  return []
}

// Chart.js configuration of a chart.
function chartConfig(kind, data, element) {
  const series = data.series || {}
  const tick = dateFormat({ month: "short", day: "numeric" })
  const title = dateFormat({ year: "numeric", month: "short", day: "numeric", weekday: "short" })
  return {
    type: kind === "project" ? "bar" : "line",
    data: {
      labels: data.labels,
      datasets: SERIES[kind](data).map(({ key, dataset }) =>
        Object.assign(styledDataset(key, dataset, element, data.labels.length),
                      { key: key, data: series[key] || [] }))
    },
    options: {
      // The box of the chart (.evm-chart) decides the height: on a narrow screen a fixed
      // ratio of 4.5 makes the chart very low (see issue_evm.css).
      maintainAspectRatio: false,
      // no motion for those who asked the device to reduce it
      animation: window.matchMedia("(prefers-reduced-motion: reduce)").matches ? false : undefined,
      interaction: { mode: "nearest", intersect: false },
      scales: {
        x: {
          grid: { display: false },
          ticks: { maxRotation: 0, autoSkipPadding: 24, callback(value) { return tick(this.getLabelForValue(value)) } }
        },
        y: {
          min: kind === "performance" ? undefined : 0,
          border: { display: false }
        }
      },
      plugins: {
        legend: { position: "bottom", labels: { usePointStyle: true, pointStyleWidth: LEGEND_MARK.width, generateLabels: legendLabels } },
        tooltip: { callbacks: { title: (items) => title(items[0].label) } },
        evmGuideLines: {
          basisDate: data.basisDate,
          basisDateLabel: data.basisDateLabel,
          horizontal: horizontalLines(kind, data, element),
          band: kind === "performance" ? thresholdBand(data, element) : null
        }
      }
    },
    plugins: [guideLines]
  }
}

// The Stimulus controller "evm-chart": draws the chart when its element is
// connected, and destroys it when the element is removed.
//
// The daily EAC of the first days can stretch the axis. While it is shown, the
// axis has an upper limit (data.yMax, ChartDataMaker.eac_daily_axis_max): the
// part above it is cut by the chart, and the note below the chart says so.
class EvmChartController extends Controller {
  static targets = ["data", "canvas"]
  static values = { kind: String }

  connect() {
    const data = JSON.parse(this.dataTarget.content.textContent)
    // It is loaded lazily at runtime, as in Redmine's own charts
    import("chart.js").then((chart) => {
      // the element can have left the page while the library was loading
      if (this.chart || !this.element.isConnected) return
      const config = chartConfig(this.kindValue, data, this.element)
      const toggle = chart.default.defaults.plugins.legend.onClick
      config.options.plugins.legend.onClick = (event, item, legend) => {
        this.limitAxis(legend.chart, item, data.yMax)
        toggle.call(legend, event, item, legend)
      }
      this.chart = new chart.default(this.canvasTarget, config)
    })
  }

  // Before a click on the legend shows or hides the daily EAC: the upper limit of the axis and its note.
  limitAxis(chart, item, yMax) {
    if (typeof yMax !== "number" || chart.data.datasets[item.datasetIndex].key !== EAC_DAILY) return
    const shown = !chart.isDatasetVisible(item.datasetIndex)
    chart.options.scales.y.max = shown ? yMax : undefined
    const note = this.element.parentElement.querySelector(".evm-chart-note")
    if (note) note.hidden = !shown
  }

  // The main chart is printed in the size of the page (evm_main_print.css), also when another tab
  // hides it on the screen: the browser does not draw it again for the print by itself.
  beforePrint() {
    if (!this.chart || this.kindValue !== "project") return
    this.chart.stop()
    this.chart.options.devicePixelRatio = PRINT_SIZE.pixelRatio
    this.chart.resize(PRINT_SIZE.width, PRINT_SIZE.height)
    this.chart.update("none")
  }

  afterPrint() {
    if (!this.chart || this.kindValue !== "project") return
    this.chart.options.devicePixelRatio = undefined
    this.chart.resize()
    this.chart.update("none")
  }

  disconnect() {
    if (this.chart) this.chart.destroy()
    this.chart = null
  }
}

application.register("evm-chart", EvmChartController)
