import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["log", "prompt", "form", "send", "pending", "picker", "route", "search", "query", "result"]

  connect() {
    if (!this.hasPromptTarget) return
    this.composerObserver = new ResizeObserver(([entry]) => {
      if (this.composerWidth === entry.contentRect.width) return
      this.composerWidth = entry.contentRect.width
      this.resize()
    })
    this.composerObserver.observe(this.formTarget)
    this.resize()
    if (!this.hasLogTarget) return

    const selected = this.logTarget.querySelector(".proposal:target")
    if (selected) selected.scrollIntoView({ block: "start", behavior: "instant" })
    else this.logTarget.scrollTop = this.logTarget.scrollHeight
  }

  disconnect() {
    this.composerObserver?.disconnect()
    clearTimeout(this.timer)
    clearTimeout(this.debounce)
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
    event.currentTarget.closest("details").open = false
    this.resize()
    this.promptTarget.focus()
  }

  keypress(event) {
    if (event.key !== "Enter" || event.shiftKey || event.isComposing || matchMedia("(max-width: 780px)").matches) return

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
    this.sendTarget.disabled = this.routeTarget.dataset.configured !== "true" ||
      this.hasPendingTarget || !this.promptTarget.value.trim()
  }

  configure(event) {
    const menu = event.currentTarget.closest("details")
    if (menu) menu.open = false
    this.pickerTarget.showModal()
  }

  routeTargetConnected() {
    if (this.hasPickerTarget && this.pickerTarget.open) {
      this.pickerTarget.close()
      this.promptTarget.focus()
    }
    this.updateButton()
  }

  clearPicker() {
    const frame = this.pickerTarget.querySelector("turbo-frame")
    frame.removeAttribute("src")
    frame.textContent = "Cargando…"
  }

  forgetKey(event) {
    event.target.querySelector("input[type=password]").value = ""
  }

  close(event) {
    event.currentTarget.closest("dialog").close()
  }

  backdrop(event) {
    if (event.target === event.currentTarget) event.target.close()
  }

  shortcut(event) {
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "k" && !document.querySelector("dialog[open]")) {
      event.preventDefault()
      this.search()
    }
  }

  search() {
    this.searchTarget.showModal()
    this.queryTarget.focus()
  }

  moveResult(event) {
    if (event.isComposing || this.debounce || this.searchTarget.querySelector("turbo-frame[busy]")) return

    const items = [this.queryTarget, ...this.resultTargets]
    const index = items.indexOf(event.target)
    if (index === -1) return

    event.preventDefault()
    items[index + (event.key === "ArrowDown" ? 1 : -1)]?.focus()
  }

  filter(event) {
    const form = event.target.form
    clearTimeout(this.debounce)
    this.debounce = setTimeout(() => {
      this.debounce = null
      form.requestSubmit()
    }, 180)
  }

  async copy(event) {
    const button = event.currentTarget
    const status = button.querySelector("[role=status]")
    const answer = button.closest(".reply").querySelector(".reply-text")
    clearTimeout(button.copyTimer)
    try {
      await navigator.clipboard.writeText(answer.innerText)
      button.dataset.copyState = "copied"
      status.textContent = "Copiado"
      button.copyTimer = setTimeout(() => {
        delete button.dataset.copyState
        status.textContent = ""
      }, 1800)
    } catch {
      delete button.dataset.copyState
      window.getSelection().selectAllChildren(answer)
      status.textContent = "Seleccionado para copiar"
    }
  }
}
