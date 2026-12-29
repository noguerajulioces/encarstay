import { Controller } from "@hotwired/stimulus"
import { application } from "controllers/application"

// Native date fields represent civil dates at UTC midnight, even across time-zone changes.
const DAY = 86400000
const dateLabel = new Intl.DateTimeFormat("es-PY", { dateStyle: "full", timeZone: "UTC" })
const monthLabel = new Intl.DateTimeFormat("es-PY", { month: "long", year: "numeric", timeZone: "UTC" })
const shortDate = new Intl.DateTimeFormat("es-PY", { day: "numeric", month: "long", timeZone: "UTC" })
const iso = date => date.toISOString().slice(0, 10)
const weekday = date => (date.getUTCDay() + 6) % 7

application.register("night-range", class extends Controller {
  static targets = ["start", "end", "picker", "heading", "days", "summary", "clear"]
  static values = { month: String, today: String }

  connect() {
    this.refresh()
  }

  refresh() {
    const initial = this.todayValue.startsWith(this.monthValue.slice(0, 7)) ? this.todayValue : this.monthValue
    this.render(new Date(this.startTarget.value || initial))
    this.pickerTarget.hidden = false
  }

  edit(event) {
    this.render(event.target.valueAsDate || this.cursor)
  }

  pick(event) {
    const day = event.target.closest("button")?.value
    if (!day) return
    if (this.startTarget.value && !this.endTarget.value && day > this.startTarget.value) {
      this.endTarget.value = day
    } else {
      this.startTarget.value = day
      this.endTarget.value = ""
    }
    this.render(new Date(day), true)
  }

  preview(event) {
    const start = this.startTarget.value
    if (!start || this.endTarget.value) return
    const end = event.target.closest("button")?.value
    for (const button of this.daysTarget.querySelectorAll("button")) {
      button.parentElement.toggleAttribute("data-preview", start < button.value && button.value < end)
    }
  }

  clear() {
    this.startTarget.value = this.endTarget.value = ""
    this.render(this.cursor)
    this.startTarget.focus()
  }

  previous() { this.shiftMonth(-1) }
  next() { this.shiftMonth(1) }

  shiftMonth(delta, focus = false) {
    const date = new Date(this.cursor)
    date.setUTCMonth(date.getUTCMonth() + delta + 1, 0)
    date.setUTCDate(Math.min(date.getUTCDate(), this.cursor.getUTCDate()))
    this.render(date, focus)
  }

  move(event) {
    const offset = weekday(this.cursor)
    const days = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -7, ArrowDown: 7, Home: -offset, End: 6 - offset }
    if (Object.hasOwn(days, event.key)) {
      event.preventDefault()
      this.render(new Date(+this.cursor + days[event.key] * DAY), true)
    } else if (event.key === "PageUp" || event.key === "PageDown") {
      event.preventDefault()
      this.shiftMonth(event.key === "PageUp" ? -1 : 1, true)
    }
  }

  render(cursor, focus = false) {
    if (cursor.getUTCFullYear() < 1 || cursor.getUTCFullYear() > 9999) return
    this.cursor = cursor
    const start = this.startTarget.value
    const end = this.endTarget.value
    const nights = (this.endTarget.valueAsNumber - this.startTarget.valueAsNumber) / DAY
    this.endTarget.min = start ? iso(new Date(this.startTarget.valueAsNumber + DAY)) : ""
    this.clearTarget.hidden = !start && !end

    let summary = start ? "Elegí el primer día sin bloqueo." : "Elegí la primera noche."
    if (nights > 0) {
      summary = `${nights} ${nights === 1 ? "noche" : "noches"} · El ${shortDate.format(this.endTarget.valueAsDate)} queda fuera del bloqueo.`
    } else if (nights <= 0) {
      summary = "La fecha final debe ser posterior al inicio."
    }
    this.summaryTarget.textContent = summary
    this.summaryTarget.toggleAttribute("data-error", nights <= 0)

    const date = new Date(cursor)
    date.setUTCDate(1)
    this.headingTarget.textContent = monthLabel.format(date)
    this.daysTarget.replaceChildren()
    let row = this.daysTarget.insertRow()
    for (let i = 0; i < weekday(date); i++) row.insertCell()
    while (date.getUTCMonth() === cursor.getUTCMonth()) {
      if (row.cells.length === 7) row = this.daysTarget.insertRow()
      const key = iso(date)
      const cell = row.insertCell()
      const selected = key === start || (start && start < key && key < end)
      cell.setAttribute("aria-selected", !!selected)
      if (key === start) cell.dataset.edge = "start"
      if (key === end && nights > 0) cell.dataset.edge = "end"

      const button = document.createElement("button")
      button.type = "button"
      button.value = key
      button.textContent = date.getUTCDate()
      button.tabIndex = +date === +cursor ? 0 : -1
      if (key === this.todayValue) button.setAttribute("aria-current", "date")
      const state = cell.dataset.edge === "end" ? ", fin del bloqueo, noche excluida" : selected ? ", noche seleccionada" : ""
      button.setAttribute("aria-label", dateLabel.format(date) + state)
      cell.append(button)
      date.setUTCDate(date.getUTCDate() + 1)
    }
    if (focus) this.daysTarget.querySelector('[tabindex="0"]').focus()
  }
})
