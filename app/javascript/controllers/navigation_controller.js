import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  airbnb({ button, type, currentTarget, params: { property, source } }) {
    if (!currentTarget.hasAttribute("href") || (type === "auxclick" && button !== 1)) return

    window.plausible?.("Airbnb listing click", { props: { property, source } })
  }

  track({ params: { goal } }) {
    window.plausible?.(goal)
  }
}
