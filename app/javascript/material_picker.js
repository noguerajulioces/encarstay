import { Controller } from "@hotwired/stimulus"
import { application } from "controllers/application"

const normalize = text => text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase().trim()

application.register("combobox", class extends Controller {
  static targets = ["select", "editor", "input", "clear", "popup", "list", "empty"]

  connect() {
    this.close()
    this.selectTarget.hidden = true
    this.editorTarget.hidden = false
    // A saved draft arrives as a Turbo Stream option while the host may be navigating the list.
    this.observer = new MutationObserver(() => {
      if (this.popupTarget.hidden) this.close()
      else this.search({ activeValue: this.listTarget.querySelector("[data-active]")?.dataset.value })
    })
    this.observer.observe(this.selectTarget, { childList: true, subtree: true })
  }

  disconnect() {
    this.observer.disconnect()
  }

  open() {
    if (!this.popupTarget.hidden) return
    this.inputTarget.value = ""
    this.search()
  }

  close() {
    const label = this.selectTarget.selectedOptions[0]?.label || ""
    this.inputTarget.value = label
    this.inputTarget.title = label
    this.inputTarget.setAttribute("aria-expanded", "false")
    this.inputTarget.removeAttribute("aria-activedescendant")
    this.clearTarget.hidden = !this.selectTarget.value
    this.popupTarget.hidden = true
  }

  leave(event) {
    if (!this.element.contains(event.relatedTarget)) this.close()
  }

  outside(event) {
    if (!this.popupTarget.hidden && !this.element.contains(event.target)) this.close()
  }

  retainFocus(event) {
    if (event.target.closest("[role=option]")) event.preventDefault()
  }

  search({ activeValue } = {}) {
    this.popupTarget.hidden = false
    this.inputTarget.setAttribute("aria-expanded", "true")
    const query = normalize(this.inputTarget.value)
    const choices = Array.from(this.selectTarget.options).filter(option => !option.disabled && normalize(option.label).includes(query))
    let active
    this.listTarget.replaceChildren(...choices.map(option => {
      const item = document.createElement("div")
      item.id = `${this.listTarget.id}_${option.index}`
      item.setAttribute("role", "option")
      item.setAttribute("aria-selected", option.selected)
      item.dataset.value = option.value
      item.textContent = option.label
      if (option.value === activeValue) active = item
      return item
    }))
    this.emptyTarget.hidden = choices.length > 0
    this.highlight(active || this.listTarget.querySelector('[aria-selected="true"]') || this.listTarget.firstElementChild)
  }

  highlight(item) {
    this.listTarget.querySelector("[data-active]")?.removeAttribute("data-active")
    if (!item) return this.inputTarget.removeAttribute("aria-activedescendant")
    item.toggleAttribute("data-active", true)
    this.inputTarget.setAttribute("aria-activedescendant", item.id)
    item.scrollIntoView({ block: "nearest" })
  }

  key(event) {
    if (event.isComposing) return
    if (this.popupTarget.hidden) {
      if (["Enter", "ArrowDown", "ArrowUp"].includes(event.key)) {
        event.preventDefault()
        this.open()
      }
      return
    }
    if (!["ArrowDown", "ArrowUp", "Enter", "Escape"].includes(event.key)) return
    event.preventDefault()
    const item = this.listTarget.querySelector("[data-active]")
    if (event.key === "Escape") {
      event.stopPropagation()
      this.close()
      this.inputTarget.select()
    }
    if (event.key === "Enter" && item) this.choose(item.dataset.value)
    if (event.key === "ArrowDown") this.highlight(item?.nextElementSibling || this.listTarget.firstElementChild)
    if (event.key === "ArrowUp") this.highlight(item?.previousElementSibling || this.listTarget.lastElementChild)
  }

  pick(event) {
    const item = event.target.closest("[role=option]")
    if (item) this.choose(item.dataset.value)
  }

  clear() {
    this.choose("")
  }

  choose(value) {
    this.inputTarget.focus()
    this.selectTarget.value = value
    this.selectTarget.dispatchEvent(new Event("change", { bubbles: true }))
    this.inputTarget.select()
  }
})
