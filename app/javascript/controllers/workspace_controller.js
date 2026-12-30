import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sidebar", "nav", "toggle", "area", "opener", "menu", "modifier"]

  connect() {
    this.mobile = window.matchMedia("(max-width: 780px)")
    this.compact = this.element.classList.contains("is-compact")
    if (this.hasModifierTarget && /Mac|iPhone|iPad/.test(navigator.platform)) this.modifierTarget.textContent = "⌘"
    this.reset = () => this.layout(false)
    this.mobile.addEventListener("change", this.reset)
    this.navObserver = new ResizeObserver(() => this.fadeEdges())
    this.navObserver.observe(this.navTarget)
    this.reset()
    this.sidebarTarget.querySelector('[aria-current="page"]')?.scrollIntoView({ block: "nearest", behavior: "instant" })
  }

  disconnect() {
    this.navObserver.disconnect()
    this.mobile.removeEventListener("change", this.reset)
  }

  fadeEdges() {
    const nav = this.navTarget
    const fade = distance => Math.min(16, Math.max(0, distance)) + "px"
    nav.style.setProperty("--fade-top", fade(nav.scrollTop))
    nav.style.setProperty("--fade-bottom", fade(nav.scrollHeight - nav.clientHeight - nav.scrollTop))
  }

  toggle() {
    if (this.mobile.matches) {
      this.layout(!this.areaTarget.inert)
      if (this.areaTarget.inert) this.toggleTarget.focus()
      else this.openerTarget.focus()
    } else {
      this.compact = !this.compact
      this.remember("sidebar", this.compact ? "compact" : "expanded")
      this.layout(false)
    }
  }

  close(event) {
    if (event.target.closest("dialog[open]")) return
    const open = this.menuTargets.find(menu => menu.open)
    if (open) {
      open.open = false
      open.querySelector("summary").focus()
    } else if (this.areaTarget.inert) {
      this.toggle()
    }
  }

  dismiss(event) {
    this.menuTargets.forEach(menu => {
      if (!menu.contains(event.target)) menu.open = false
    })
  }

  layout(drawer) {
    const compact = !this.mobile.matches && this.compact
    this.element.classList.toggle("is-compact", compact)
    this.element.classList.toggle("has-drawer", drawer)
    this.sidebarTarget.inert = this.mobile.matches && !drawer
    this.areaTarget.inert = drawer
    this.openerTarget.setAttribute("aria-expanded", drawer)
    this.toggleTarget.setAttribute("aria-expanded", !compact)
    this.toggleTarget.ariaLabel = this.toggleTarget.title = compact ? "Abrir barra lateral" : "Cerrar barra lateral"
  }

  toggleTheme(event) {
    const dark = document.body.classList.toggle("work-dark")
    event.currentTarget.setAttribute("aria-checked", dark)
    this.remember("theme", dark ? "dark" : "light")
  }

  remember(key, value) {
    const secure = location.protocol === "https:" ? "; Secure" : ""
    document.cookie = `work_${key}=${value}; Path=/; SameSite=Lax; Max-Age=31536000${secure}`
  }
}
