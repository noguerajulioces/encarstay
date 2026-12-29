import { useRef, useState, useSyncExternalStore, type ReactNode } from "react"
import {
  Archive, BedDouble, Bell, CalendarDays, Check, CheckCheck, ChevronLeft, ChevronRight,
  Clock3, Heart, House, Info, List, MapPin, Minus, Pencil, Plus, RotateCcw, Sparkles,
  Star, ThumbsUp, Trash2, Users,
} from "lucide-react"
import { Accordion } from "@/registry/components/accordion/accordion"
import { ActionButton } from "@/registry/components/action-button/action-button"
import { ActionSwap } from "@/registry/components/action-swap/action-swap"
import { Alert } from "@/registry/components/alert/alert"
import { AnnouncementBar } from "@/registry/components/announcement-bar/announcement-bar"
import { BottomSheet, BottomSheetClose } from "@/registry/components/bottom-sheet/bottom-sheet"
import { Breadcrumb } from "@/registry/components/breadcrumb/breadcrumb"
import { Button } from "@/registry/components/button/button"
import { ButtonGroup } from "@/registry/components/button-group/button-group"
import { ConfirmMorph } from "@/registry/components/confirm-morph/confirm-morph"
import { ContextMenu } from "@/registry/components/context-menu/context-menu"
import { CookieConsent } from "@/registry/components/cookie-consent/cookie-consent"
import { CopyButton } from "@/registry/components/copy-button/copy-button"
import { Countdown } from "@/registry/components/countdown/countdown"
import { Dialog, DialogClose, DialogContent, DialogTrigger } from "@/registry/components/dialog/dialog"
import { Drawer, DrawerClose, DrawerContent, DrawerTrigger } from "@/registry/components/drawer/drawer"
import { DropdownMenu } from "@/registry/components/dropdown-menu/dropdown-menu"
import { ExpandableCard } from "@/registry/components/expandable-card/expandable-card"
import { ExpandableText } from "@/registry/components/expandable-text/expandable-text"
import { FloatingButtonGroup } from "@/registry/components/floating-button-group/floating-button-group"
import { HoldToConfirm } from "@/registry/components/hold-to-confirm/hold-to-confirm"
import { HoverCard, HoverCardProfile } from "@/registry/components/hover-card/hover-card"
import { IconMorph } from "@/registry/components/icon-morph/icon-morph"
import { InViewTitle } from "@/registry/components/in-view-title/in-view-title"
import { OnboardingChecklist } from "@/registry/components/onboarding-checklist/onboarding-checklist"
import { Popover, PopoverClose, PopoverContent, PopoverTrigger } from "@/registry/components/popover/popover"
import { Progress } from "@/registry/components/progress/progress"
import { Reactions } from "@/registry/components/reactions/reactions"
import { ResizablePanel, ResizablePanels } from "@/registry/components/resizable-panels/resizable-panels"
import { ScrollArea } from "@/registry/components/scroll-area/scroll-area"
import { Skeleton } from "@/registry/components/skeleton/skeleton"
import { SlotText } from "@/registry/components/slot-text/slot-text"
import { SplitButton } from "@/registry/components/split-button/split-button"
import { Stepper } from "@/registry/components/stepper/stepper"
import { SwipeActions, SwipeActionsRow } from "@/registry/components/swipe-actions/swipe-actions"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/registry/components/tabs/tabs"
import { TextMorph } from "@/registry/components/text-morph/text-morph"
import { TextReveal } from "@/registry/components/text-reveal/text-reveal"
import { TextShimmer } from "@/registry/components/text-shimmer/text-shimmer"
import { ThemeSwitch, type Theme, type ThemeSwitchVariant } from "@/registry/components/theme-switch/theme-switch"
import Toast from "@/registry/components/toast/toast"
import { ToastStack, ToastStackProvider, useToastStack } from "@/registry/components/toast-stack/toast-stack"
import { Tooltip } from "@/registry/components/tooltip/tooltip"
import { UsageMeter } from "@/registry/components/usage-meter/usage-meter"
import { UserMenu } from "@/registry/components/user-menu/user-menu"
import { WaveText, type WaveTextHandle } from "@/registry/components/wave-text/wave-text"
import { picture } from "./pictures"

const stays = ["Loft del río", "Casa Lapacho", "Balcón del Sur"]
const rates = [280000, 320000, 410000]
const amount = (value: number) => `₲ ${value.toLocaleString("es-PY")}`
const pause = () => new Promise<void>(resolve => window.setTimeout(resolve, 700))
const display = {
  fontFamily: "var(--font-display)", fontSize: "clamp(1.4rem, 5vw, 2rem)",
  fontWeight: 500, letterSpacing: "var(--tracking-display)", lineHeight: 1.2,
}
const card = {
  padding: 18, border: "1px solid var(--border)", borderRadius: "var(--radius-panel)",
  color: "var(--foreground)", background: "var(--surface)",
}

function StayDetails() {
  return <div className="stack">
    <div><strong>{stays[0]}</strong><div className="hint" style={{ textAlign: "start" }}>Costanera de Encarnación</div></div>
    <div style={{ display: "grid", gap: 10 }}>
      {[
        [<CalendarDays size={16} />, "Del 12 al 15 de febrero"],
        [<Users size={16} />, "2 huéspedes"],
        [<Clock3 size={16} />, "Entrada desde las 15 h"],
      ].map(([icon, label]) => <div key={String(label)} style={{ display: "flex", gap: 8, alignItems: "center" }}>{icon}{label}</div>)}
    </div>
    <div style={{ display: "flex", justifyContent: "space-between", gap: 12 }}>
      <span>3 noches</span><strong>{amount(3 * rates[0])}</strong>
    </div>
  </div>
}

function observeTheme(notify: () => void) {
  const observer = new MutationObserver(notify)
  observer.observe(document.documentElement, { attributeFilter: ["data-theme"] })
  return () => observer.disconnect()
}

function ThemePreview({ variant }: { variant: ThemeSwitchVariant }) {
  const theme = useSyncExternalStore(observeTheme, (): Theme => document.documentElement.dataset.theme === "dark" ? "dark" : "light")
  return <div className="row">
    <ThemeSwitch variant={variant} iconOnly theme={theme} onThemeChange={next => { document.documentElement.dataset.theme = next }}
      label={theme === "dark" ? "Usar tema claro" : "Usar tema oscuro"} />
    <span aria-live="polite">{theme === "dark" ? "Tema oscuro" : "Tema claro"}</span>
  </div>
}

function Replay({ children }: { children: ReactNode }) {
  const [run, setRun] = useState(0)
  return <div className="stack" style={{ alignItems: "center", textAlign: "center" }}>
    <div style={display} key={run}>{children}</div>
    <Button variant="secondary" size="sm" onClick={() => setRun(run + 1)}><RotateCcw size={15} />Repetir</Button>
  </div>
}

function Notifications() {
  const { toast, count, dismiss } = useToastStack()
  const [index, setIndex] = useState(0)
  function notify() {
    toast({ title: "Nueva reserva", description: `${stays[index]} · 3 noches`, type: "success" })
    setIndex((index + 1) % stays.length)
  }
  return <div className="row">
    <Button onClick={notify}><Bell size={16} />Agregar aviso</Button>
    <Button variant="secondary" onClick={() => dismiss()} disabled={!count}>Cerrar todos</Button>
    <ToastStack label="Avisos de reservas" position="bottom-center" />
  </div>
}

export const controls = {
  button: function Buttons() {
    const [booked, setBooked] = useState(false)
    return <div className="stack narrow">
      <div className="row">
        <Button disabled={booked} onClick={() => setBooked(true)}><CalendarDays size={16} />Reservar</Button>
        <Button variant="secondary" onClick={() => setBooked(false)} disabled={!booked}>Cancelar</Button>
      </div>
      <div role="status" className="hint row">{stays[0]} · {booked ? "Reserva confirmada" : "Disponible"}</div>
    </div>
  },

  "action-button": () => <div className="row">
    <ActionButton label="Guardar tarifa" pendingLabel="Guardando" successLabel="Tarifa guardada" onAction={pause} />
  </div>,

  "action-swap": () => <div className="row">
    <ActionSwap onAction={pause} failureLabel="Reintentar" states={[
      { id: "new", label: "Guardar alojamiento", pendingLabel: "Quitando", icon: <Heart size={16} /> },
      { id: "saved", label: "En favoritos", pendingLabel: "Guardando", icon: <Heart size={16} fill="currentColor" />, tone: "accent" },
    ]} />
  </div>,

  "split-button": function Publish() {
    const [status, setStatus] = useState("Hay cambios sin guardar")
    return <div className="stack">
      <div className="row">
        <SplitButton label="Guardar cambios" icon={<Check size={16} />} onClick={() => setStatus("Cambios guardados")} actions={[
          { label: "Guardar borrador", icon: <Pencil size={16} />, onSelect: () => setStatus("Borrador guardado") },
          { label: "Guardar y publicar", icon: <House size={16} />, onSelect: () => setStatus("Alojamiento publicado") },
          { label: "Descartar cambios", icon: <Trash2 size={16} />, destructive: true, onSelect: () => setStatus("Cambios descartados") },
        ]} />
      </div>
      <span className="row hint" role="status">{stays[1]} · {status}</span>
    </div>
  },

  "button-group": function StayPicker() {
    const [index, setIndex] = useState(0)
    return <div className="stack">
      <div className="row" aria-live="polite"><House size={18} />{stays[index]}</div>
      <div className="row">
        <ButtonGroup label="Elegir alojamiento" items={[
          { id: "prev", label: "Anterior", icon: <ChevronLeft size={16} />, onSelect: () => setIndex((index + stays.length - 1) % stays.length) },
          { id: "next", label: "Siguiente", icon: <ChevronRight size={16} />, onSelect: () => setIndex((index + 1) % stays.length) },
        ]} menu={{ label: "Todos los alojamientos", items: stays.map((label, i) => ({ id: String(i), label, disabled: index === i, onSelect: () => setIndex(i) })) }} />
      </div>
    </div>
  },

  "floating-button-group": function FavoriteList() {
    const [view, setView] = useState("list")
    const [favorite, setFavorite] = useState(false)
    return <div className="stack" style={{ alignItems: "center" }}>
      <div className="hint" role="status">{view === "list" ? "Lista" : "Mapa"} · {favorite ? "Solo favoritos" : "Todos los alojamientos"}</div>
      <FloatingButtonGroup variant="floating" iconOnly label="Vista de alojamientos" items={[
        { id: "list", label: "Lista", icon: <List size={17} />, pressed: view === "list", onSelect: () => setView("list") },
        { id: "map", label: "Mapa", icon: <MapPin size={17} />, pressed: view === "map", onSelect: () => setView("map") },
        { type: "separator" },
        { id: "favorite", label: "Solo favoritos", icon: <Heart size={17} />, pressed: favorite, onSelect: () => setFavorite(!favorite) },
      ]} />
    </div>
  },

  "dropdown-menu": function StayMenu() {
    const [selected, setSelected] = useState(stays[0])
    return <div className="row">
      <DropdownMenu label={selected} icon={<House size={16} />} items={stays.map(label => ({
        label, onSelect: () => setSelected(label), icon: label === selected ? <Check size={16} /> : <BedDouble size={16} />,
      }))} />
    </div>
  },

  "context-menu": function Context() {
    const [pinned, setPinned] = useState(false)
    const [alerts, setAlerts] = useState(true)
    return <div className="narrow">
      <ContextMenu label="Opciones del alojamiento" items={[
        { id: "pinned", label: "Destacar alojamiento", checked: pinned, onSelect: () => setPinned(!pinned) },
        { id: "alerts", label: "Avisos de reserva", checked: alerts, onSelect: () => setAlerts(!alerts) },
      ]}>
        <div className="stack" style={{ ...card, cursor: "context-menu" }}>
          <div className="row"><House size={18} /><strong>{stays[2]}</strong>
            {pinned && <Star size={16} fill="currentColor" aria-label="Destacado" />}
            {alerts && <Bell size={16} aria-label="Avisos activos" />}
          </div>
          <div className="hint row">Tocá la tarjeta o hacé clic derecho.</div>
        </div>
      </ContextMenu>
    </div>
  },

  "copy-button": () => <div className="row">
    <span className="hint">Código de reserva</span>
    <code>ES-0247</code><CopyButton iconOnly label="Copiar código" value="ES-0247" />
  </div>,

  "theme-switch": () => <ThemePreview variant="reveal" />,
  "theme-switch-split": () => <ThemePreview variant="split" />,
  "theme-switch-rise": () => <ThemePreview variant="rise" />,

  "hold-to-confirm": function Hold() {
    const [removed, setRemoved] = useState(false)
    return <div className="stack" style={{ alignItems: "center" }}>
      <HoldToConfirm label="Mantener para eliminar" confirmedLabel="Borrador eliminado" tone="danger"
        confirmed={removed} onConfirm={() => setRemoved(true)} />
      {removed ? <Button variant="secondary" size="sm" onClick={() => setRemoved(false)}>Recuperar borrador</Button>
        : <span className="hint">Borrador de {stays[0]}</span>}
    </div>
  },

  "swipe-actions": function Reservations() {
    const [rows, setRows] = useState(stays)
    const [read, setRead] = useState<string[]>([])
    return <div className="narrow stack">
      <SwipeActions label="Consultas de huéspedes">
        {rows.map(name => <SwipeActionsRow key={name} label={name} leading={[{
          label: read.includes(name) ? "No leído" : "Leído", icon: <CheckCheck size={16} />, tone: "accent", keepRow: true,
          onSelect: () => setRead(read.includes(name) ? read.filter(stay => stay !== name) : [...read, name]),
        }]} trailing={[{
          label: "Archivar", icon: <Archive size={16} />, onSelect: () => setRows(rows.filter(stay => stay !== name)),
        }]}>
          <div style={{ fontWeight: read.includes(name) ? 400 : 550 }}>{name}</div>
          <div className="hint" style={{ textAlign: "start" }}>{read.includes(name) ? "Consulta leída" : "Consulta nueva"}</div>
        </SwipeActionsRow>)}
      </SwipeActions>
      {rows.length === 0 && <span role="status" className="row">Todas las consultas están archivadas.</span>}
      <div className="row">
        {rows.length === stays.length && read.length === 0
          ? <span className="hint">Deslizá una fila o usá su menú.</span>
          : <Button variant="secondary" size="sm" onClick={() => { setRows(stays); setRead([]) }}>Restablecer consultas</Button>}
      </div>
    </div>
  },

  reactions: () => <div className="stack" style={{ alignItems: "center" }}>
    <span>La terraza ya está lista para la temporada.</span>
    <Reactions label="Reacciones al anuncio" options={[
      { id: "love", label: "Me encanta", icon: Heart },
      { id: "like", label: "Me gusta", icon: ThumbsUp },
      { id: "great", label: "Genial", icon: Sparkles },
    ]} defaultValue={[
      { id: "love", count: 5, reacted: true },
      { id: "like", count: 3, reacted: false },
    ]} />
  </div>,

  "user-menu": function Account() {
    const [section, setSection] = useState("Cuenta de ejemplo")
    const [active, setActive] = useState(true)
    return <div className="stack" style={{ alignItems: "center" }}>
      {active ? <UserMenu align="center" showName showTheme={false}
        user={{ name: "Equipo Costa", email: "equipo@example.invalid", avatarSrc: picture("Equipo Costa"), plan: "Anfitrión" }}
        items={[
          { label: "Alojamientos", icon: <House size={16} />, onSelect: () => setSection("3 alojamientos activos") },
          { label: "Calendario", icon: <CalendarDays size={16} />, onSelect: () => setSection("2 llegadas esta semana") },
        ]}
        onSignOut={() => { setActive(false); setSection("Sesión de ejemplo cerrada") }} />
        : <Button onClick={() => { setActive(true); setSection("Cuenta de ejemplo") }}>Volver a entrar</Button>}
      <span className="hint" role="status">{section}</span>
    </div>
  },

  "icon-morph": function Icons() {
    const [selected, setSelected] = useState<string[]>([])
    return <div className="row">
      {([["heart", "Favorito"], ["bell", "Avisos"], ["plus", "Agregar"], ["menu", "Menú"]] as const).map(([name, label]) => {
        const active = selected.includes(name)
        return <Button key={name} variant="secondary" iconOnly aria-label={label} aria-pressed={active}
          onClick={() => setSelected(active ? selected.filter(item => item !== name) : [...selected, name])}>
          <IconMorph name={name} state={active} size={19} />
        </Button>
      })}
    </div>
  },

  "confirm-morph": () => <div className="row">
    <ConfirmMorph label="Archivar" icon={<Archive size={16} />} prompt="¿Archivar?" tone="neutral"
      confirmLabel="Sí" cancelLabel="Volver" pendingLabel="Archivando" doneLabel="Archivado"
      undoLabel="Deshacer" undoingLabel="Restaurando" onConfirm={pause} onUndo={pause} />
  </div>,

  accordion: () => <div className="narrow">
    <Accordion items={[
      { title: "¿A qué hora puedo entrar?", content: "La entrada es a partir de las 15 h. Avisanos si llegás antes." },
      { title: "¿Hay estacionamiento?", content: "Cada departamento tiene una cochera cubierta." },
      { title: "¿Qué incluye la estadía?", content: "Incluye sábanas, toallas, wifi y la limpieza al salir." },
    ]} />
  </div>,

  drawer: () => <div className="row">
    <Drawer>
      <DrawerTrigger asChild><Button><CalendarDays size={16} />Ver reserva</Button></DrawerTrigger>
      <DrawerContent title="Reserva ES-0247" description="Estadía confirmada">
        <div className="stack">
          <StayDetails />
          <DrawerClose asChild><Button variant="secondary">Cerrar</Button></DrawerClose>
        </div>
      </DrawerContent>
    </Drawer>
  </div>,

  dialog: function ChangeTime() {
    const [early, setEarly] = useState(false)
    const next = early ? "15 h" : "13 h"
    return <div className="stack" style={{ alignItems: "center" }}>
      <span role="status">Entrada a las {early ? "13 h" : "15 h"}</span>
      <Dialog>
        <DialogTrigger asChild><Button><Clock3 size={16} />Cambiar horario</Button></DialogTrigger>
        <DialogContent title="Cambiar la hora de entrada" description={`La entrada a ${stays[0]} quedará para las ${next}.`}>
          <div className="row" style={{ justifyContent: "flex-end" }}>
            <DialogClose asChild><Button variant="secondary">Cancelar</Button></DialogClose>
            <DialogClose asChild><Button onClick={() => setEarly(!early)}>Confirmar</Button></DialogClose>
          </div>
        </DialogContent>
      </Dialog>
    </div>
  },

  "bottom-sheet": () => <div className="row">
    <BottomSheet title="Tu próxima estadía" closeLabel="Cerrar" detents={[0.6, 0.9]}
      trigger={<Button><BedDouble size={16} />Ver estadía</Button>}>
      <div className="stack">
        <StayDetails />
        <BottomSheetClose asChild><Button variant="secondary">Listo</Button></BottomSheetClose>
      </div>
    </BottomSheet>
  </div>,

  popover: function Occupancy() {
    const [guests, setGuests] = useState(2)
    return <div className="row">
      <Popover>
        <PopoverTrigger asChild>
          <Button variant="secondary"><Users size={16} />{guests === 1 ? "1 huésped" : `${guests} huéspedes`}</Button>
        </PopoverTrigger>
        <PopoverContent align="center" aria-label="Cantidad de huéspedes">
          <div className="stack">
            <div className="row">
              <Button variant="secondary" size="sm" iconOnly aria-label="Quitar huésped" disabled={guests <= 1} onClick={() => setGuests(guests - 1)}><Minus size={16} /></Button>
              <output>{guests}</output>
              <Button variant="secondary" size="sm" iconOnly aria-label="Agregar huésped" disabled={guests >= 6} onClick={() => setGuests(guests + 1)}><Plus size={16} /></Button>
            </div>
            <PopoverClose asChild><Button size="sm">Listo</Button></PopoverClose>
          </div>
        </PopoverContent>
      </Popover>
    </div>
  },

  tooltip: function Rates() {
    const [showExtras, setShowExtras] = useState(false)
    return <div className="row">
      <span>{amount(rates[1] + (showExtras ? 60000 : 0))}</span>
      <Tooltip content={showExtras ? "Ver solo la tarifa por noche" : "Sumar la limpieza de ₲ 60.000"}>
        <Button variant="secondary" iconOnly aria-label="Incluir limpieza" aria-pressed={showExtras}
          onClick={() => setShowExtras(!showExtras)}><Info size={16} /></Button>
      </Tooltip>
      <span className="hint">{showExtras ? "Con limpieza" : "Por noche"}</span>
    </div>
  },

  tabs: () => <div className="narrow">
    <Tabs defaultValue="stay">
      <TabsList aria-label="Información de la estadía">
        <TabsTrigger value="stay">Estadía</TabsTrigger>
        <TabsTrigger value="rules">Reglas</TabsTrigger>
        <TabsTrigger value="arrival">Llegada</TabsTrigger>
      </TabsList>
      <TabsContent value="stay"><StayDetails /></TabsContent>
      <TabsContent value="rules">No se permite fumar. Respetá el descanso de los vecinos de 22 a 8 h.</TabsContent>
      <TabsContent value="arrival">Entrá por el acceso de la costanera. El equipo de recepción te entrega las llaves a partir de las 15 h.</TabsContent>
    </Tabs>
  </div>,

  "expandable-card": () => <ExpandableCard title="Resumen de tu reserva" description="12 al 15 de febrero · 3 noches"
    width={340} expandedWidth={430}><StayDetails /></ExpandableCard>,

  "expandable-text": () => <div className="narrow">
    <ExpandableText lines={3} moreLabel="Leer más" lessLabel="Ver menos">
      El balcón da al río y recibe sol durante la mañana. En la cocina hay cafetera, horno y utensilios para cuatro personas.
      Si querés ir a la playa, podés salir por el jardín y seguir el paseo de la costanera. En la entrada vas a encontrar
      dos sillas plegables y una sombrilla para llevar.
    </ExpandableText>
  </div>,

  breadcrumb: function Path() {
    const sections = ["Panel", "Alojamientos", stays[1], "Tarifas"]
    const [depth, setDepth] = useState(sections.length)
    return <div className="stack" style={{ alignItems: "center" }}>
      <Breadcrumb ariaLabel="Ubicación actual" items={sections.slice(0, depth).map((label, i) => ({ label, onClick: () => setDepth(i + 1) }))} />
      {depth < sections.length && <Button size="sm" variant="secondary" onClick={() => setDepth(depth + 1)}>
        {sections[depth]}<ChevronRight size={16} />
      </Button>}
    </div>
  },

  "hover-card": () => <div className="row">
    <span className="hint">Tu anfitrión</span>
    <HoverCard align="center" content={<HoverCardProfile name="Equipo Costa" role="Anfitrión de Encar Stays"
      avatar={picture("Equipo Costa")} bio="Te recibimos en la costanera y te ayudamos a planear tu estadía."
      stats={[{ label: "Estadías", value: 82 }, { label: "Calificación", value: "4,9" }]} />}>
      <Button variant="secondary"><img src={picture("Equipo Costa")} width="22" height="22" alt="" style={{ borderRadius: "50%" }} />Equipo Costa</Button>
    </HoverCard>
  </div>,

  "resizable-panels": function Panels() {
    const [index, setIndex] = useState(0)
    return <div className="stack">
      <div style={{ ...card, overflow: "hidden", padding: 0, height: 230 }}>
        <ResizablePanels label="Alojamientos y tarifas">
          <ResizablePanel id="stays" label="Alojamientos" defaultSize={42} minSize={100} collapsible>
            <div style={{ display: "grid", gap: 6, padding: 10, overflow: "auto" }}>
              {stays.map((name, i) => <Button variant={index === i ? "secondary" : "ghost"} key={name}
                aria-pressed={i === index} style={{ padding: 6, whiteSpace: "normal" }} onClick={() => setIndex(i)}>{name}</Button>)}
            </div>
          </ResizablePanel>
          <ResizablePanel id="details" label="Tarifas" defaultSize={58} minSize={120}>
            <div className="stack" style={{ padding: 16, overflow: "auto" }}>
              <House size={20} color="var(--link-accent)" />
              <strong>{stays[index]}</strong>
              <span className="hint" style={{ textAlign: "start" }}>{amount(rates[index])} por noche</span>
            </div>
          </ResizablePanel>
        </ResizablePanels>
      </div>
      <span className="hint row">Arrastrá el divisor para ajustar los paneles.</span>
    </div>
  },

  "scroll-area": () => <div className="narrow">
    <ScrollArea label="Próximas llegadas" maxHeight={228} scrollbars="always" fade={24} style={{ ...card, padding: 0 }}>
      {Array.from({ length: 12 }, (_, index) => <div key={index} style={{
        display: "flex", alignItems: "center", gap: 10, padding: "14px 20px", borderBottom: "1px solid var(--border)",
      }}>
        <CalendarDays size={16} color="var(--text-muted)" />
        <span>{stays[index % stays.length]}</span>
        <span className="hint" style={{ marginLeft: "auto" }}>{index + 12} feb.</span>
      </div>)}
    </ScrollArea>
  </div>,

  alert: function Notice() {
    const [open, setOpen] = useState(true)
    return <div className="stack narrow">
      <Alert title="La reserva cambió de horario" tone="warning" open={open} onDismiss={() => setOpen(false)}>
        La entrada a {stays[1]} será a partir de las 16 h.
      </Alert>
      {!open && <Button variant="secondary" onClick={() => setOpen(true)}>Volver a mostrar el aviso</Button>}
    </div>
  },

  toast: function Notification() {
    const [open, setOpen] = useState(true)
    return <div className="stack" style={{ alignItems: "center" }}>
      <Toast title="Tarifa guardada" description={`${stays[0]} · ${amount(rates[0])} por noche`} open={open} onOpenChange={setOpen} duration={6000} />
      <Button variant="secondary" onClick={() => setOpen(!open)}>{open ? "Cerrar aviso" : "Mostrar aviso"}</Button>
    </div>
  },

  "toast-stack": () => <ToastStackProvider duration={8000} limit={5}><Notifications /></ToastStackProvider>,

  progress: function Preparation() {
    const [ready, setReady] = useState(50)
    return <div className="stack narrow">
      <Progress label="Preparación del alojamiento" value={ready} showValue />
      <div className="row">
        <Button variant="secondary" disabled={!ready} onClick={() => setReady(0)}>Reiniciar</Button>
        <Button disabled={ready === 100} onClick={() => setReady(ready + 25)}>{ready === 100 ? "Todo listo" : "Completar tarea"}</Button>
      </div>
    </div>
  },

  skeleton: function Loading() {
    const [loading, setLoading] = useState(true)
    return <div className="stack narrow">
      <Skeleton avatar lines={2} label="Cargando información" loading={loading}>
        <div className="row" style={{ justifyContent: "flex-start" }}>
          <img src={picture("Equipo Costa")} alt="" width="42" height="42" style={{ borderRadius: "50%" }} />
          <div><strong>Equipo Costa</strong><div className="hint" style={{ textAlign: "start" }}>Tu anfitrión en {stays[1]}</div></div>
        </div>
      </Skeleton>
      <div className="row"><Button variant="secondary" onClick={() => setLoading(!loading)}>{loading ? "Ver anfitrión" : "Simular carga"}</Button></div>
    </div>
  },

  "usage-meter": () => <div className="narrow">
    <UsageMeter label="Archivos de los alojamientos" limit={10} unit="GB" freeLabel="Disponible" overLabel="Excedente"
      segments={[
        { id: "photos", label: "Fotos", value: 4.8 },
        { id: "video", label: "Videos", value: 2.1 },
        { id: "plans", label: "Planos", value: 0.6 },
      ]} />
  </div>,

  "onboarding-checklist": () => <div className="narrow">
    <OnboardingChecklist title="Prepará el alojamiento" doneTitle="Listo para recibir huéspedes" defaultCompleted={["photos"]} steps={[
      { id: "photos", title: "Elegir las fotos", description: "Revisá la portada del anuncio.", actionLabel: "Aprobar portada", onAction: pause },
      { id: "rate", title: "Confirmar la tarifa", description: `${amount(rates[1])} por noche para dos huéspedes.`, actionLabel: "Confirmar tarifa", onAction: pause },
      { id: "arrival", title: "Revisar la llegada", description: "Entrada a las 15 h y salida a las 11 h.", actionLabel: "Aceptar horarios", onAction: pause },
    ]} />
  </div>,

  stepper: function BookingSteps() {
    const [step, setStep] = useState(1)
    const steps = [
      { id: "dates", label: "Fechas", description: "12 al 15 de febrero" },
      { id: "guests", label: "Huéspedes", description: "2 personas" },
      { id: "review", label: "Resumen", description: `3 noches en ${stays[0]}` },
    ]
    return <div className="stack narrow">
      <Stepper label="Pasos de la reserva" steps={steps} current={step} onStepSelect={setStep}
        orientation="vertical" details="current" completeLabel="Estadía confirmada" />
      <div className="row">
        <Button variant="secondary" onClick={() => setStep(0)} disabled={step === 0}>Reiniciar</Button>
        <Button onClick={() => setStep(step + 1)} disabled={step === steps.length}>
          {["Continuar", "Revisar", "Confirmar", "Confirmada"][step]}
        </Button>
      </div>
    </div>
  },

  countdown: function Timer() {
    const [target, setTarget] = useState(() => Date.now() + 90000)
    return <div className="stack" style={{ alignItems: "center" }}>
      <div className="hint">Tiempo para confirmar la reserva</div>
      <Countdown label="Tiempo restante" variant="compact" target={target} units={["minutes", "seconds"]} completeLabel="El plazo terminó" />
      <div className="row">
        <Button variant="secondary" size="sm" onClick={() => setTarget(Date.now() + 5000)}>Ver últimos 5 s</Button>
        <Button variant="ghost" size="sm" onClick={() => setTarget(Date.now() + 90000)}>Reiniciar</Button>
      </div>
    </div>
  },

  "cookie-consent": function Preferences() {
    const [summary, setSummary] = useState("Podés probar las preferencias sin guardar cookies.")
    return <div className="stack" style={{ textAlign: "center" }}>
      <span className="hint" role="status">{summary}</span>
      <CookieConsent showReopenButton categories={[
        { id: "required", label: "Necesarias", description: "Mantienen la sesión activa.", required: true },
        { id: "language", label: "Preferencias", description: "Recuerdan tu idioma." },
        { id: "stats", label: "Estadísticas", description: "Permiten contar visitas." },
      ]} labels={{
        message: "Las cookies opcionales recuerdan tu idioma y nos ayudan a contar visitas.",
        customize: "Configurar", acceptAll: "Aceptar todas", rejectAll: "Solo necesarias", save: "Guardar",
        preferencesTitle: "Preferencias de cookies", preferencesDescription: "Elegí qué cookies querés permitir.",
        reopen: "Revisar cookies", alwaysOn: "Siempre activas", close: "Cerrar preferencias",
      }} onChange={values => {
        const choices = [values?.language && "Preferencias", values?.stats && "Estadísticas"].filter(Boolean)
        setSummary(choices.length ? `Opcionales activas · ${choices.join(" y ")}` : "Solo cookies necesarias")
      }} />
    </div>
  },

  "announcement-bar": function Announcements() {
    const [open, setOpen] = useState(true)
    return <div className="stack">
      <AnnouncementBar open={open} onOpenChange={setOpen} label="Novedades" controls messages={[
        { id: "hours", message: "La recepción abre a las 8 h." },
        { id: "pool", message: "La piscina estará abierta hasta las 20 h." },
        { id: "luggage", message: "Podés dejar tu equipaje antes de la entrada." },
      ]} />
      {!open && <div className="row"><Button variant="secondary" onClick={() => setOpen(true)}>Volver a ver las novedades</Button></div>}
    </div>
  },

  "text-reveal": () => <Replay><TextReveal as="p" text="Un balcón frente al Paraná" /></Replay>,

  "in-view-title": () => <Replay><InViewTitle variant="word" text="Tu próxima estadía en Encarnación" /></Replay>,

  "text-morph": function ChangingTitle() {
    const [index, setIndex] = useState(0)
    return <div className="stack" style={{ alignItems: "center" }}>
      <div style={display} aria-live="polite"><TextMorph>{stays[index]}</TextMorph></div>
      <Button variant="secondary" size="sm" onClick={() => setIndex((index + 1) % stays.length)}>
        Siguiente alojamiento<ChevronRight size={15} />
      </Button>
    </div>
  },

  "text-shimmer": function Search() {
    const [searching, setSearching] = useState(true)
    return <div className="stack" style={{ alignItems: "center" }}>
      <div aria-live="polite" style={{ fontSize: "clamp(1rem, 4vw, 1.25rem)" }}>
        <TextShimmer active={searching}>{searching ? "Buscando alojamientos…" : "3 alojamientos disponibles"}</TextShimmer>
      </div>
      <Button variant="secondary" size="sm" onClick={() => setSearching(!searching)}>
        {searching ? "Ver resultado" : "Buscar de nuevo"}
      </Button>
    </div>
  },

  "wave-text": function Greeting() {
    const ref = useRef<WaveTextHandle>(null)
    return <div className="stack" style={{ alignItems: "center" }}>
      <WaveText ref={ref} text="¡Buen viaje!" style={display} />
      <Button variant="secondary" size="sm" onClick={() => ref.current?.play()}><RotateCcw size={15} />Repetir</Button>
    </div>
  },

  "slot-text": function NightlyRate() {
    const [nights, setNights] = useState(3)
    return <div className="stack" style={{ alignItems: "center" }}>
      <span className="hint">{stays[0]} · {amount(rates[0])} por noche</span>
      <SlotText value={nights * rates[0]} format={amount} announce style={display} />
      <div className="row">
        <Button iconOnly variant="secondary" aria-label="Quitar una noche" disabled={nights <= 1} onClick={() => setNights(nights - 1)}><Minus size={16} /></Button>
        <output>{nights === 1 ? "1 noche" : `${nights} noches`}</output>
        <Button iconOnly variant="secondary" aria-label="Agregar una noche" disabled={nights >= 14} onClick={() => setNights(nights + 1)}><Plus size={16} /></Button>
      </div>
    </div>
  },
}
