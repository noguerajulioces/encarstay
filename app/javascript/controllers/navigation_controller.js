import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  track({ params: { goal } }) {
    window.plausible?.(goal)
  }
}
