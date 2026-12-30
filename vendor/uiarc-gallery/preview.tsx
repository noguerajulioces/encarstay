import { useEffect, type ComponentType } from "react"
import { createRoot } from "react-dom/client"
import { ArcProvider, ArcImg, type ArcImageProps } from "@/lib/arc-provider"
import "@/registry/foundation.css"
import "./baseline.css"
import { picture } from "./pictures"
import type descriptions from "./descriptions.json"
import { blocks } from "./blocks"
import { controls } from "./controls"
import { data } from "./data"
import { inputs } from "./inputs"

const examples: Record<string, ComponentType> = {
  ...blocks, ...controls, ...data, ...inputs
} satisfies Record<keyof typeof descriptions, ComponentType>

function LocalImage(props: ArcImageProps) {
  return <ArcImg {...props} src={/^(data:image\/|blob:)/.test(props.src) ? props.src : picture(props.alt || "ES")} />
}

const html = document.documentElement
const name = html.dataset.example ?? ""
const container = document.getElementById("root")!

function Preview() {
  useEffect(() => {
    parent.postMessage({ type: "example-ready", name }, "*")
  }, [])

  if (!Object.hasOwn(examples, name)) throw new Error("Ejemplo desconocido")
  const Example = examples[name]
  return <ArcProvider image={LocalImage}>
    <div className="demo"><Example /></div>
  </ArcProvider>
}

document.addEventListener("submit", event => event.preventDefault())
document.addEventListener("click", event => {
  if (event.target instanceof Element && event.target.closest("a[href]")) event.preventDefault()
})
document.addEventListener("keydown", event => {
  if (event.key === "Escape" && !event.defaultPrevented && !document.querySelector('[role="dialog"],[role="listbox"],[role="menu"],[data-state="open"]')) {
    parent.postMessage({ type: "close-example" }, "*")
  }
})
window.addEventListener("message", event => {
  if (event.source === parent && event.data?.type === "set-theme" && ["light", "dark"].includes(event.data.theme)) {
    html.dataset.theme = event.data.theme
  }
})
new MutationObserver(() => parent.postMessage({ type: "sync-theme", theme: html.dataset.theme }, "*"))
  .observe(html, { attributes: true, attributeFilter: ["data-theme"] })

const root = createRoot(container, {
  onUncaughtError(error) {
    console.error(error)
    const notice = document.createElement("p")
    notice.className = "example-error"
    notice.role = "alert"
    notice.textContent = "No pudimos cargar esta pieza. Usá Reiniciar para volver a intentarlo."
    container.replaceChildren(notice)
    parent.postMessage({ type: "example-error", name }, "*")
  }
})
root.render(<Preview />)
