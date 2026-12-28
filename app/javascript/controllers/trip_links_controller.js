import { Controller } from "@hotwired/stimulus"

// Keep each link usable as soon as the guest picks dates, even before
// submitting the comparison form. Rails provides the trusted listing URLs.
export default class extends Controller {
  static targets = ["form", "listing", "detail"]
  static values = { today: String }

  connect() {
    this.update()
  }

  detailTargetConnected(link) {
    // Leaflet adds the popup links after the initial render.
    if (this.hasFormTarget) this.setDetails(link, this.selection)
  }

  update() {
    const trip = this.selection
    this.detailTargets.forEach(link => this.setDetails(link, trip))
    this.listingTargets.forEach(card => {
      const link = card.querySelector(".airbnb-button")
      const fits = !trip.guests || trip.guests <= Number(card.dataset.capacity)
      link.hidden = !fits
      card.querySelector("[data-capacity-notice]").hidden = fits
      if (!fits) {
        link.removeAttribute("href")
        return
      }
      const url = new URL(card.dataset.airbnbUrl)
      if (trip.check_in) {
        url.searchParams.set("check_in", trip.check_in)
        url.searchParams.set("check_out", trip.check_out)
      }
      if (trip.guests) url.searchParams.set("adults", trip.guests)
      link.href = url.href
    })
  }

  get selection() {
    const fields = new FormData(this.formTarget)
    const start = fields.get("search[check_in]")
    const end = fields.get("search[check_out]")
    const guests = Number(fields.get("search[guests]"))
    const trip = {}
    if (start >= this.todayValue && end > start) {
      trip.check_in = start
      trip.check_out = end
    }
    if (Number.isSafeInteger(guests) && guests > 0) trip.guests = guests
    return trip
  }

  setDetails(link, trip) {
    const url = new URL(link.href)
    url.search = new URLSearchParams(trip)
    link.href = url.href
  }
}
