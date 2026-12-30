import { Controller } from "@hotwired/stimulus"
import { application } from "controllers/application"

const fold = text => text.normalize("NFD").replace(/\p{M}/gu, "").replaceAll("-", " ").toLowerCase().trim()
const pressed = (button, active) => button.setAttribute("aria-pressed", String(active))
const isPressed = button => button.getAttribute("aria-pressed") === "true"

application.register("uiarc", class extends Controller {
  static values = { user: String, preview: String }
  static targets = [
    "search", "group", "filter", "count", "saved", "selectionBar", "notice", "copy", "list", "empty", "dialog", "title", "purpose",
    "bookmark", "dark", "mobile", "area", "source", "position", "stage", "progress", "frameTemplate"
  ]

  connect() {
    this.activeFilter = "all"
    this.prefix = "uiarc:" + this.userValue + ":"
    this.pieces = Array.from(this.element.querySelectorAll("article[data-slug]"), card => {
      const { slug, kind, group, area, source } = card.dataset
      const title = card.querySelector("h2").textContent.trim()
      const purpose = card.querySelector("p").textContent
      const text = fold([slug, title, purpose, area, card.querySelector("footer span").textContent].join(" "))
      return { card, slug, kind, group, area, source, title, purpose, text, button: card.querySelector(".uiarc-bookmark") }
    })
    this.bookmarks = new Set()
    this.sync()
  }

  disconnect() {
    this.removeFrame()
    this.template = null
  }

  filter(event) {
    const value = event.currentTarget.dataset.filter
    this.activeFilter = value === "saved" && this.activeFilter === "saved" ? "all" : value
    if (this.activeFilter === "saved") this.searchTarget.value = this.groupTarget.value = ""
    if (value === "block" || (value === "ui" && this.groupTarget.value === "blocks")) this.groupTarget.value = ""
    this.search()
  }

  category() {
    const group = this.groupTarget.value
    if (group && (this.activeFilter === "block" || (this.activeFilter === "ui" && group === "blocks"))) this.activeFilter = "all"
    this.search()
  }

  reset() {
    this.activeFilter = "all"
    this.searchTarget.value = this.groupTarget.value = ""
    this.search()
    this.searchTarget.focus()
  }

  search() {
    if (this.element.getBoundingClientRect().top < 0) this.element.scrollIntoView({ block: "start" })
    this.apply()
  }

  apply() {
    const terms = fold(this.searchTarget.value).split(/\s+/)
    const group = this.groupTarget.value
    const matches = {
      all: () => true,
      ui: piece => piece.kind === "ui",
      block: piece => piece.kind === "block",
      used: piece => !!piece.area,
      unused: piece => !piece.area,
      saved: piece => this.bookmarks.has(piece.slug)
    }[this.activeFilter]

    this.results = this.pieces.filter(piece => {
      piece.card.hidden = !matches(piece) || (group && piece.group !== group) || !terms.every(term => piece.text.includes(term))
      return !piece.card.hidden
    })
    const count = this.results.length
    this.filterTargets.forEach(button => pressed(button, button.dataset.filter === this.activeFilter))
    this.countTarget.textContent = count === 1 ? "1 resultado" : count + " resultados"
    this.emptyTarget.hidden = count !== 0
    const noneSaved = this.activeFilter === "saved" && !this.bookmarks.size
    this.emptyTarget.querySelector("h2").textContent = noneSaved ? "Todavía no guardaste ejemplos" : "No encontramos ejemplos"
    this.emptyTarget.querySelector("p").textContent = noneSaved
      ? "Usá el marcador de cada tarjeta para volver a verla acá."
      : "Probá con otra palabra o cambiá los filtros."
    this.savedTarget.textContent = this.bookmarks.size
    this.selectionBarTarget.hidden = !this.temporary && this.activeFilter !== "saved"
    this.copyTarget.hidden = this.activeFilter !== "saved" || !count
    this.listTarget.hidden = true
    this.noticeTarget.textContent = this.temporary
      ? "El navegador bloqueó el almacenamiento. Los cambios se perderán al salir de la galería."
      : "Tus guardados se conservan en este navegador para tu cuenta."
  }

  async copyList() {
    const selection = this.results
    const names = selection.map(piece => "- " + piece.title + " (" + piece.slug + ")")
    const text = ["UIArc · Encar Stays", ...names].join("\n")
    try {
      await navigator.clipboard.writeText(text)
      if (selection === this.results) this.noticeTarget.textContent = "Lista copiada al portapapeles."
    } catch {
      if (selection !== this.results) return
      this.noticeTarget.textContent = "Copiá la lista seleccionada."
      this.listTarget.value = text
      this.listTarget.hidden = false
      this.listTarget.select()
    }
  }

  sync(event) {
    if (event?.key && !event.key.startsWith(this.prefix)) return
    if (!this.temporary) {
      try {
        this.bookmarks = new Set(this.pieces.filter(piece => localStorage.getItem(this.prefix + piece.slug) === "1").map(piece => piece.slug))
      } catch {
        this.temporary = true
      }
    }
    this.pieces.forEach(piece => this.mark(piece))
    this.apply()
  }

  save(event) {
    const card = event.currentTarget.closest("article")
    const piece = card ? this.pieces.find(candidate => candidate.card === card) : this.active
    const key = this.prefix + piece.slug
    const save = !this.bookmarks.has(piece.slug)
    if (save) this.bookmarks.add(piece.slug)
    else this.bookmarks.delete(piece.slug)
    try {
      if (save) localStorage.setItem(key, "1")
      else localStorage.removeItem(key)
    } catch {
      this.temporary = true
    }
    this.mark(piece)
    this.apply()
    if (card?.hidden) this.searchTarget.focus()
  }

  mark(piece) {
    const saved = this.bookmarks.has(piece.slug)
    const label = saved ? "Quitar de guardados" : "Guardar en este navegador"
    pressed(piece.button, saved)
    piece.button.title = label
    if (piece === this.active) {
      pressed(this.bookmarkTarget, saved)
      this.bookmarkTarget.title = label
    }
  }

  open(event) {
    const card = event.currentTarget.closest("article")
    this.selection = this.results
    pressed(this.darkTarget, document.body.classList.contains("work-dark"))
    this.dialogTarget.showModal()
    this.show(this.selection.findIndex(piece => piece.card === card))
  }

  previous() { if (this.selection.length > 1) this.show(this.index - 1) }
  next() { if (this.selection.length > 1) this.show(this.index + 1) }

  show(index) {
    const size = this.selection.length
    this.index = (index + size) % size
    const piece = this.active = this.selection[this.index]
    this.titleTarget.textContent = piece.title
    this.purposeTarget.textContent = piece.purpose
    this.sourceTarget.href = this.sourceTarget.dataset.base + piece.source
    this.areaTarget.textContent = piece.area ? " · Adaptado en " + piece.area : ""
    this.positionTarget.textContent = (this.index + 1) + " de " + size
    this.positionTarget.parentElement.querySelectorAll("button").forEach(button => button.disabled = size === 1)
    this.mark(piece)
    this.restart()
  }

  async loadTemplate() {
    const response = await fetch(this.previewValue, {
      mode: "same-origin", redirect: "error", headers: { Accept: "text/plain" }, signal: AbortSignal.timeout(20000)
    })
    if (response.status !== 200 || response.headers.get("content-type")?.split(";")[0] !== "text/plain") {
      throw new Error("Respuesta inesperada")
    }
    return response.text()
  }

  async restart() {
    this.removeFrame()
    const { title, slug, group } = this.active
    const frame = this.frame = this.frameTemplateTarget.content.firstElementChild.cloneNode()
    frame.title = "Ejemplo de " + title
    this.progressTarget.textContent = "Cargando ejemplo…"
    this.progressTarget.hidden = false
    this.stageTarget.setAttribute("aria-busy", "true")
    try {
      if (![slug, group].every(value => typeof value === "string" && /^[a-z0-9-]+$/.test(value))) throw new Error("Ejemplo inválido")
      this.template ??= this.loadTemplate().catch(error => {
        this.template = null
        throw error
      })
      const template = await this.template
      if (frame !== this.frame) return
      frame.srcdoc = template.replace("__EXAMPLE__", slug).replace("__CATEGORY__", group).replace("__THEME__", this.mode)
      this.stageTarget.append(frame)
      this.timer = setTimeout(() => this.failed(), 12000)
    } catch {
      if (frame === this.frame) this.failed()
    }
  }

  receive(event) {
    if (!this.frame?.contentWindow || event.source !== this.frame.contentWindow || event.origin !== "null") return
    const { type, name, theme } = event.data ?? {}
    if (type === "example-ready" && name === this.active.slug) {
      clearTimeout(this.timer)
      this.stageTarget.removeAttribute("aria-busy")
      this.progressTarget.hidden = true
      this.sendTheme()
    } else if (type === "example-error" && name === this.active.slug) {
      this.failed()
    } else if (type === "sync-theme" && ["dark", "light"].includes(theme)) {
      pressed(this.darkTarget, theme === "dark")
    } else if (type === "close-example") {
      this.close()
    }
  }

  get mode() { return isPressed(this.darkTarget) ? "dark" : "light" }

  sendTheme() {
    this.frame?.contentWindow?.postMessage({ type: "set-theme", theme: this.mode }, "*")
  }

  theme() {
    pressed(this.darkTarget, !isPressed(this.darkTarget))
    this.sendTheme()
  }

  resize() {
    pressed(this.mobileTarget, this.stageTarget.classList.toggle("is-mobile"))
  }

  failed() {
    this.removeFrame()
    this.progressTarget.hidden = false
    this.progressTarget.textContent = "No se pudo cargar el ejemplo. Usá Reiniciar o recargá la página si tu sesión venció."
  }

  removeFrame() {
    clearTimeout(this.timer)
    this.frame?.remove()
    this.frame = null
    this.stageTarget.removeAttribute("aria-busy")
  }

  backdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  close() {
    this.dialogTarget.close()
  }

  clear() {
    if (this.dialogTarget.open) return
    this.removeFrame()
    if (this.active?.card.hidden) this.searchTarget.focus()
    this.active = null
  }
})
