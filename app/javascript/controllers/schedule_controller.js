import { Controller } from "@hotwired/stimulus"

// Shows the first run while the host chooses days. Dates use Paraguay wall time, carried as UTC.
export default class extends Controller {
  static targets = ["day", "hour", "preview"]
  static values = { now: String }

  connect() {
    this.preview()
  }

  preview() {
    const days = this.dayTargets.filter((day) => day.checked).map((day) => Number(day.value))
    const now = new Date(`${this.nowValue}Z`)
    const runs = [...Array(8).keys()].map((offset) =>
      new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + offset, this.hourTarget.value)))
    const next = runs.find((run) => run > now && days.includes(run.getUTCDay() || 7))
    this.previewTarget.textContent = next ? `Próxima ejecución: ${this.format(next)}.` : "Elegí al menos un día."
  }

  format(run) {
    const date = new Intl.DateTimeFormat("es", { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" }).format(run)
    return `${date.replace(",", "")} a las ${this.hourTarget.selectedOptions[0].text}`
  }
}
