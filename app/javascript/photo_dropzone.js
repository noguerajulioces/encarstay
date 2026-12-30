import { Controller } from "@hotwired/stimulus"
import { application } from "controllers/application"

const MB = 1024 * 1024
const megabytes = new Intl.NumberFormat("es-PY", { maximumFractionDigits: 1, style: "unit", unit: "megabyte" })

application.register("photo-dropzone", class extends Controller {
  static targets = ["prompt", "input", "list", "row", "error", "status"]

  static get shouldLoad() {
    try {
      return new DataTransfer().files instanceof FileList
    } catch {
      return false
    }
  }

  connect() {
    this.accepted = new Set(this.inputTarget.accept.split(","))
    this.photos = new Map()
    this.listTarget.replaceChildren()
    if (this.inputTarget.files.length) this.select()
    this.promptTarget.hidden = false
  }

  disconnect() {
    for (const photo of this.photos.values()) URL.revokeObjectURL(photo.url)
    this.photos.clear()
  }

  drag(event) {
    if (!event.dataTransfer.types.includes("Files")) return
    event.preventDefault()
    event.dataTransfer.dropEffect = "copy"
    event.currentTarget.toggleAttribute("data-dragging", true)
  }

  leave(event) {
    event.currentTarget.removeAttribute("data-dragging")
  }

  drop(event) {
    event.preventDefault()
    this.leave(event)
    this.add(event.dataTransfer.files)
  }

  select() {
    this.add(this.inputTarget.files)
  }

  add(files) {
    let warning = ""
    for (const file of files) {
      if (!this.accepted.has(file.type) || !file.size) {
        warning = "Se omitieron los archivos vacíos o de formato no admitido."
        continue
      }
      const key = `${file.name}-${file.size}-${file.lastModified}`
      if (this.photos.has(key)) {
        warning ||= "Esa foto ya está en la lista."
        continue
      }

      const url = URL.createObjectURL(file)
      this.photos.set(key, { file, url })
      const row = this.rowTarget.content.cloneNode(true)
      row.querySelector("img").src = url
      row.querySelector("strong").textContent = file.name
      row.querySelector("small").textContent = file.size < MB ? `${Math.ceil(file.size / 1024)} KB` : megabytes.format(file.size / MB)
      const button = row.querySelector("button")
      button.value = key
      button.setAttribute("aria-label", `Quitar ${file.name}`)
      this.listTarget.append(row)
    }
    this.errorTarget.textContent = warning
    this.sync()
  }

  remove({ currentTarget }) {
    const row = currentTarget.closest("li")
    const neighbor = row.nextElementSibling || row.previousElementSibling
    URL.revokeObjectURL(this.photos.get(currentTarget.value).url)
    this.photos.delete(currentTarget.value)
    row.remove()
    this.errorTarget.textContent = ""
    this.sync()
    const next = neighbor?.querySelector("button") || this.inputTarget
    next.focus()
  }

  sync() {
    const transfer = new DataTransfer()
    for (const photo of this.photos.values()) transfer.items.add(photo.file)
    this.inputTarget.files = transfer.files
    const count = this.photos.size
    this.statusTarget.textContent = count === 1 ? "1 foto seleccionada" : `${count} fotos seleccionadas`
  }
})
