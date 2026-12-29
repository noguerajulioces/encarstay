import { Controller } from "@hotwired/stimulus"
import { application } from "controllers/application"

application.register("income-chart", class extends Controller {
  static targets = ["amount", "month", "slider", "bar"]

  connect() {
    this.sliderTarget.hidden = false
    this.read()
  }

  start(event) {
    event.preventDefault()
    this.sliderTarget.focus({ preventScroll: true })
    this.sliderTarget.setPointerCapture(event.pointerId)
    this.move(event)
  }

  move(event) {
    if (event.pointerType !== "mouse" && !event.buttons) return

    // Each month owns the full width of its column, including the two end columns.
    const slider = this.sliderTarget
    const { left, width } = slider.getBoundingClientRect()
    const month = 1 + Math.floor((event.clientX - left) / width * slider.max)
    if (slider.valueAsNumber !== month) {
      slider.valueAsNumber = month
      this.read()
    }
  }

  reset() {
    this.sliderTarget.value = this.sliderTarget.max
    this.read()
  }

  read() {
    const slider = this.sliderTarget
    const bar = this.barTargets[slider.valueAsNumber - 1]
    const { month, amount } = bar.dataset
    this.monthTarget.textContent = month
    this.amountTarget.textContent = amount
    slider.setAttribute("aria-valuetext", `${month}, USD ${amount}`)
    this.element.querySelector("[data-active]")?.removeAttribute("data-active")
    bar.toggleAttribute("data-active", true)
  }
})
