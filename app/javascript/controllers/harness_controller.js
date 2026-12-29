import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["menu", "log", "prompt", "form", "send", "pending"]

  connect() {
    this.mobile = window.matchMedia("(max-width: 780px)")
    this.syncMenu = () => this.menuTarget.toggleAttribute("popover", this.mobile.matches)
    this.syncMenu()
    this.mobile.addEventListener("change", this.syncMenu)
    if (!this.hasPromptTarget) return

    this.resize()
    const selected = this.logTarget.querySelector(".proposal:target")
    if (selected) {
      selected.scrollIntoView({ block: "start", behavior: "instant" })
    } else if (this.logTarget.querySelector(".transcript")) {
      this.logTarget.scrollTop = this.logTarget.scrollHeight
    }
  }

  disconnect() {
    this.mobile.removeEventListener("change", this.syncMenu)
    clearTimeout(this.timer)
  }

  pendingTargetConnected(pending) {
    this.updateButton()
    this.timer = setTimeout(() => {
      const frame = pending.closest("turbo-frame")
      if (frame.src) frame.reload()
      else frame.src = pending.dataset.url
    }, 2500)
  }

  pendingTargetDisconnected() {
    clearTimeout(this.timer)
    this.updateButton()
  }

  trackReading() {
    const { scrollTop, clientHeight, scrollHeight } = this.logTarget
    this.atBottom = scrollHeight - scrollTop - clientHeight < 64
  }

  revealAnswer(event) {
    if (this.atBottom && !event.target.querySelector(".pending")) {
      event.target.querySelector(".reply")?.scrollIntoView({ block: "start", behavior: "instant" })
    }
  }

  suggest(event) {
    this.promptTarget.value = event.currentTarget.innerText.trim()
    this.resize()
    this.promptTarget.focus()
  }

  keypress(event) {
    if (event.key !== "Enter" || event.shiftKey || event.isComposing || this.mobile.matches) return

    event.preventDefault()
    if (!this.sendTarget.disabled) this.formTarget.requestSubmit(this.sendTarget)
  }

  resize() {
    this.promptTarget.style.height = "auto"
    this.promptTarget.style.height = this.promptTarget.scrollHeight + "px"
    this.updateButton()
  }

  updateButton() {
    if (!this.hasSendTarget) return
    this.sendTarget.disabled = this.sendTarget.dataset.configured !== "true" ||
      this.hasPendingTarget || !this.promptTarget.value.trim()
  }
}
