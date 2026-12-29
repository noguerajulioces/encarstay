import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["role", "description", "credential", "fields", "choice", "custom", "model", "hint", "router"]
  static values = { role: String }

  connect() {
    this.changeRole()
  }

  changeRole() {
    if (this.hasRoleTarget) {
      this.roleValue = this.roleTarget.value
      this.descriptionTarget.textContent = this.roleTarget.selectedOptions[0].dataset.description
    }
    if (!this.hasCredentialTarget) return

    this.hintTarget.hidden = !this.research
    for (const option of this.credentialTarget.options) {
      option.disabled = this.research && option.dataset.search === "false"
    }
    if (this.credentialTarget.selectedOptions[0]?.disabled) this.credentialTarget.value = ""
    this.change()
  }

  change(event) {
    const selected = this.credentialTarget.selectedOptions[0]
    this.routerTarget.hidden = selected?.dataset.provider !== "openrouter"
    const models = JSON.parse(selected?.dataset.models || "[]")
    const current = event ? "" : this.modelTarget.value
    this.fieldsTarget.hidden = models.length === 0
    this.choiceTarget.replaceChildren(...models.map(id => new Option(id, id)))
    if (!this.research && models.length) this.choiceTarget.add(new Option("Otro modelo…", "custom"))
    if (models.includes(current)) this.choiceTarget.value = current
    else if (current && !this.research) this.choiceTarget.value = "custom"
    this.choose()
  }

  choose(event) {
    const value = this.choiceTarget.value
    const custom = value === "custom"
    this.customTarget.hidden = !custom
    this.modelTarget.required = custom
    if (!custom) this.modelTarget.value = value
    else if (event) {
      this.modelTarget.value = ""
      this.modelTarget.focus()
    }
  }

  get research() {
    return this.roleValue === "research"
  }
}
