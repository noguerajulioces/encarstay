import { useId, useState } from "react"
import { ActivityHeatmap } from "@/registry/components/activity-heatmap/activity-heatmap"
import { AnimatedCounter } from "@/registry/components/animated-counter/animated-counter"
import { Avatar } from "@/registry/components/avatar/avatar"
import { AvatarGroup } from "@/registry/components/avatar-group/avatar-group"
import { Badge } from "@/registry/components/badge/badge"
import { BarChart } from "@/registry/components/bar-chart/bar-chart"
import { BrushChart } from "@/registry/components/brush-chart/brush-chart"
import { Button } from "@/registry/components/button/button"
import { Card } from "@/registry/components/card/card"
import { CardStack } from "@/registry/components/card-stack/card-stack"
import { Carousel } from "@/registry/components/carousel/carousel"
import { ChatThread } from "@/registry/components/chat-thread/chat-thread"
import { CodeBlock } from "@/registry/components/code-block/code-block"
import { DonutChart } from "@/registry/components/donut-chart/donut-chart"
import { EmptyState } from "@/registry/components/empty-state/empty-state"
import { FilterToolbar, type FilterChip } from "@/registry/components/filter-toolbar/filter-toolbar"
import { Gauge } from "@/registry/components/gauge/gauge"
import { ImageCompare } from "@/registry/components/image-compare/image-compare"
import { JsonViewer } from "@/registry/components/json-viewer/json-viewer"
import { Kbd } from "@/registry/components/kbd/kbd"
import { LineChart } from "@/registry/components/line-chart/line-chart"
import { MetricCard } from "@/registry/components/metric-card/metric-card"
import { Pagination } from "@/registry/components/pagination/pagination"
import { PlanMatrix } from "@/registry/components/plan-matrix/plan-matrix"
import { ReorderableList, type ReorderableItem } from "@/registry/components/reorderable-list/reorderable-list"
import { Ridgeline } from "@/registry/components/ridgeline/ridgeline"
import { SlopeChart } from "@/registry/components/slope-chart/slope-chart"
import { SortableDataTable } from "@/registry/components/sortable-data-table/sortable-data-table"
import { Sparkline } from "@/registry/components/sparkline/sparkline"
import { StatusDot } from "@/registry/components/status-dot/status-dot"
import { Streamgraph } from "@/registry/components/streamgraph/streamgraph"
import { Timeline } from "@/registry/components/timeline/timeline"
import { Treemap } from "@/registry/components/treemap/treemap"
import { TreeTable } from "@/registry/components/tree-table/tree-table"
import { TreeView } from "@/registry/components/tree-view/tree-view"
import { WaffleChart } from "@/registry/components/waffle-chart/waffle-chart"
import { picture } from "./pictures"

const team = ["Ana Ríos", "Leo Paz", "Luz Vera", "Omar Silva", "Ema Costa", "Ivo Sol"].map(name => ({ name, src: picture(name) }))
const stays = [
  { name: "Casa Lapacho", zone: "Costanera", guests: 4, price: 420000, nights: 26, previous: 18, sky: "#96ced5", wall: "#f4bf8e" },
  { name: "Loft del Sol", zone: "Centro", guests: 2, price: 240000, nights: 15, previous: 22, sky: "#ed9a88", wall: "#faf2d4" },
  { name: "Villa Serena", zone: "San José", guests: 6, price: 560000, nights: 21, previous: 12, sky: "#a4b6ef", wall: "#f5e6bf" },
  { name: "Casa del Río", zone: "Costanera", guests: 6, price: 510000, nights: 18, previous: 27, sky: "#edc29a", wall: "#ed9777" },
  { name: "Nido Verde", zone: "Centro", guests: 4, price: 340000, nights: 12, previous: 15, sky: "#97d1bc", wall: "#fff3dc" },
  { name: "Estudio Sur", zone: "San José", guests: 2, price: 280000, nights: 24, previous: 24, sky: "#dfb3cf", wall: "#f8c598" },
]
type Stay = typeof stays[number]
const zones = [...new Set(stays.map(stay => stay.zone))].map(name => {
  const homes = stays.filter(stay => stay.zone === name)
  return { name, homes, nights: homes.reduce((sum, home) => sum + home.nights, 0) }
})
const price = (amount: number) => "Gs. " + amount.toLocaleString("es-PY")
const description = (stay: Stay) => `${stay.zone} · ${stay.guests} huéspedes`
const booking = {
  alojamiento: stays[0]!.name,
  fechas: { entrada: "2026-12-12", salida: "2026-12-15" },
  huéspedes: 4,
  servicios: ["Cochera", "Piscina", "Wifi", "Patio", "Parrilla", "Lavandería"],
  total: { moneda: "PYG", importe: 3 * stays[0]!.price },
  confirmada: true,
}

function View({ stay, night = false }: { stay: Stay, night?: boolean }) {
  const sky = useId()
  return <svg viewBox="0 0 480 240" width="100%" height="100%" style={{ display: "block" }} preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <defs>
      <linearGradient id={sky} x2="0" y2="1">
        <stop stopColor={night ? "#172457" : stay.sky} />
        <stop offset="1" stopColor={night ? "#977aa0" : "#fff0c7"} />
      </linearGradient>
    </defs>
    <rect width="480" height="240" fill={`url(#${sky})`} />
    <circle cx={night ? 382 : 100} cy="69" r={night ? 18 : 32} fill="#fff0bd" />
    {night && <path d="M58 84h3m77-26h3m56-26h4m65 18h3m59-24h4m87 30h3m22 32h3" stroke="white" strokeWidth="2" />}
    <path d="M0 111Q55 75 119 108T269 111T480 90V173H0Z" fill={night ? "#333766" : "#7faaa7"} />
    <path d="M0 129Q96 103 233 128T480 114V174H0Z" fill={night ? "#212955" : "#3c787b"} />
    <path d="M0 146H480V240H0Z" fill={night ? "#323b68" : "#78b7b5"} />
    <path d="M0 153H65M86 158h95M337 153h86M52 171h64m279-7h85" fill="none" stroke="#ffeed3" opacity=".6" strokeWidth="2" />
    <path d="M0 190Q85 158 224 170T480 176V240H0Z" fill={night ? "#22224b" : "#5a8060"} />
    <path d="M154 174V96L242 57L341 96V174Z" fill={night ? "#50436a" : stay.wall} />
    <path d="M242 57L341 96V174H242Z" fill="#362449" opacity=".19" />
    <path d="M138 101L242 55L357 101" fill="none" stroke={night ? "#191d3d" : "#944636"} strokeWidth="10" strokeLinejoin="round" />
    <path d="M177 174V116a19 19 0 0 1 38 0V174ZM257 114H323V156H257Z" fill={night ? "#ffcd7b" : "#174454"} />
    <path d="M279 114V156M301 114V156" stroke={night ? "#423762" : stay.wall} strokeWidth="3" />
    <path d="M177 174H215L304 240H104Z" fill={night ? "#575173" : "#efd1a1"} />
    <path d="M0 173Q39 139 78 181Q111 94 153 183Q183 170 181 197L119 240H0ZM245 195Q284 160 331 185Q365 137 390 168Q426 113 480 163V240H303Z" fill={night ? "#131c38" : "#1e5146"} />
  </svg>
}

function StayTile({ stay }: { stay: Stay }) {
  return <div style={{ borderRadius: "var(--radius-panel)", overflow: "hidden", background: "var(--surface)" }}>
    <div style={{ height: 142 }}><View stay={stay} /></div>
    <div style={{ display: "grid", gap: 4, padding: 14, lineHeight: 1.3 }}>
      <strong>{stay.name}</strong>
      <span className="hint" style={{ textAlign: "left" }}>{description(stay)}</span>
      <small>{price(stay.price)} por noche</small>
    </div>
  </div>
}

const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"]
const channels = [
  { key: "web", label: "Sitio web", bookings: [28, 21, 17, 26, 13, 21, 36, 26, 18, 21, 24, 42] },
  { key: "chat", label: "WhatsApp", bookings: [16, 24, 13, 11, 16, 12, 21, 19, 11, 17, 23, 28] },
  { key: "portal", label: "Portales", bookings: [19, 11, 14, 11, 8, 10, 18, 11, 12, 16, 19, 21] },
  { key: "desk", label: "Recepción", bookings: [8, 10, 6, 4, 7, 3, 9, 6, 3, 5, 7, 9] },
]
const monthly = months.map((label, i) => ({
  key: label, label, axisLabel: label.slice(0, 3),
  values: Object.fromEntries(channels.map(channel => [channel.key, channel.bookings[i]!])),
  value: channels.reduce((sum, channel) => sum + channel.bookings[i]!, 0),
}))
const dayLabel = new Intl.DateTimeFormat("es-PY", { day: "numeric", month: "long", timeZone: "UTC" })
const visits = Array.from({ length: 365 }, (_, i) => {
  const date = Date.UTC(2026, 0, i + 1)
  const weekend = [5, 6].includes(new Date(date).getUTCDay())
  const value = Math.round(44 + 23 * Math.cos(i / 29) + 12 * Math.sin(i / 9) + (weekend ? 24 : 0) + i * 31 % 19)
  return { date, value }
})
const activity = visits.map(({ date, value }) => ({ date: new Date(date).toISOString().slice(0, 10), count: Math.max(0, Math.round((value - 20) / 11)) }))

function ChannelShare({ chart: Chart }: { chart: typeof DonutChart | typeof WaffleChart }) {
  const [month, setMonth] = useState(11)
  const data = channels.map(({ key, label, bookings }) => ({ key, label, value: bookings[month]! }))
  return <div className="stack">
    <div className="row">
      <strong>Reservas por canal</strong>
      {[9, 10, 11].map(i => <Button key={i} size="sm" variant={month === i ? "primary" : "secondary"} aria-pressed={month === i} onClick={() => setMonth(i)}>{months[i]}</Button>)}
    </div>
    <Chart data={data} label={`Reservas de ${months[month]!.toLowerCase()} por canal`} unit="reservas" />
  </div>
}

export const data = {
  "avatar": function Host() {
    const [online, setOnline] = useState(true)
    return <div className="row">
      <Avatar {...team[0]!} size="xl" status={online ? "online" : "offline"} />
      <div><strong>Ana Ríos</strong><div className="hint">Anfitriona de Casa Lapacho</div></div>
      <Button size="sm" variant="secondary" onClick={() => setOnline(!online)}>{online ? "Salir de línea" : "Conectarme"}</Button>
    </div>
  },
  "avatar-group": function Hosts() {
    const [all, setAll] = useState(false)
    return <div className="row">
      <AvatarGroup members={team} label="Anfitriones" max={all ? team.length : 3} size="lg" />
      <Button size="sm" variant="secondary" onClick={() => setAll(!all)}>{all ? "Ver menos" : "Ver a los seis"}</Button>
    </div>
  },
  "badge": () => <div className="row">
    <Badge tone="success" dot>Confirmada</Badge><Badge tone="warning" dot>Pendiente de pago</Badge>
    <Badge tone="info" dot>En curso</Badge><Badge tone="danger" variant="outline">Cancelada</Badge>
  </div>,
  "card": function Listing() {
    const [saved, setSaved] = useState(false)
    const stay = stays[0]!
    return <div className="narrow">
      <Card title={stay.name} description={description(stay)} media={<div style={{ width: "100%", aspectRatio: "2" }}><View stay={stay} /></div>}
        meta={`${price(stay.price)} por noche`} status="Disponible"
        action={<Button size="sm" variant={saved ? "secondary" : "primary"} aria-pressed={saved} onClick={() => setSaved(!saved)}>{saved ? "Guardada" : "Guardar"}</Button>}
        details="Dos dormitorios, patio con parrilla y cochera. Entrada desde las 15:00 y salida hasta las 11:00." />
    </div>
  },
  "metric-card": function Occupancy() {
    const [summer, setSummer] = useState(true)
    return <div className="narrow stack">
      <MetricCard label={summer ? "Ocupación en enero" : "Ocupación en junio"} value={summer ? 87 : 57} suffix="%"
        context={summer ? "27 de 31 noches reservadas en Casa Lapacho" : "17 de 30 noches reservadas en Casa Lapacho"} change={summer ? "+9 pp" : "-4 pp"} />
      <div className="row"><Button variant="secondary" size="sm" onClick={() => setSummer(!summer)}>{summer ? "Ver junio" : "Ver enero"}</Button></div>
    </div>
  },
  "empty-state": function NoResults() {
    const [filtered, setFiltered] = useState(true)
    return filtered ? <EmptyState title="No hay casas para ocho personas" description="Quitá el filtro de capacidad para ver los alojamientos disponibles."
      action={<Button size="sm" onClick={() => setFiltered(false)}>Quitar filtro</Button>} />
      : <div className="stack"><div className="row">{stays.map(stay => <Badge key={stay.name}>{stay.name} · {stay.guests} personas</Badge>)}</div>
        <div className="row"><Button variant="secondary" size="sm" onClick={() => setFiltered(true)}>Buscar para ocho personas</Button></div></div>
  },
  "tree-view": () => <div className="narrow">
    <TreeView aria-label="Alojamientos por zona" defaultExpandedIds={["Costanera"]}
      nodes={zones.map(({ name, homes }) => ({ id: name, label: name, children: homes.map(stay => ({ id: stay.name, label: stay.name })) }))} />
  </div>,
  "pagination": function Pages() {
    const [page, setPage] = useState(1)
    return <div className="narrow stack">
      <div aria-live="polite"><StayTile stay={stays[page - 1]!} /></div>
      <div className="row"><Pagination page={page} pageCount={stays.length} label="Alojamientos" onPageChange={setPage} /></div>
    </div>
  },
  "filter-toolbar": function FilteredHomes() {
    const [filters, setFilters] = useState<FilterChip[]>([{ id: "zone", label: "Zona", value: "Costanera" }])
    const matching = stays.filter(stay => filters.every(filter => filter.value === (filter.id === "zone" ? stay.zone : String(stay.guests))))
    return <div className="stack">
      <FilterToolbar filters={filters} label="Filtros de alojamiento" onRemove={id => setFilters(filters.filter(f => f.id !== id))} onClearAll={() => setFilters([])}
        addFilter={{ label: "Filtrar", fields: [
          { id: "zone", label: "Zona", options: zones.map(zone => zone.name) },
          { id: "guests", label: "Capacidad", options: ["2", "4", "6"] },
        ], onAdd: chip => setFilters([...filters.filter(f => f.id !== chip.id), chip]) }} />
      <div className="row" role="status">
        {matching.length ? matching.map(stay => <Badge key={stay.name}>{stay.name} · {stay.guests} personas</Badge>) : "No hay coincidencias. Probá con otra zona."}
      </div>
    </div>
  },
  "sortable-data-table": () => <SortableDataTable rows={stays} rowKey="name" caption="Alojamientos" selectable
    itemName={{ one: "alojamiento", other: "alojamientos" }} defaultSort={{ key: "price", direction: "asc" }}
    columns={[
      { key: "name", label: "Alojamiento", sortable: true },
      { key: "zone", label: "Zona", sortable: true },
      { key: "guests", label: "Personas", sortable: true },
      { key: "price", label: "Por noche", sortable: true, render: (_, stay) => price(stay.price) },
    ]} />,
  "sparkline": () => <div className="narrow">
    <Sparkline label="Reservas de diciembre" value={String(monthly[11]!.value)} data={monthly.map(m => m.value)} labels={months} tone="success" change="+27" />
  </div>,
  "gauge": function BookedNights() {
    const [nights, setNights] = useState(24)
    return <div className="narrow stack">
      <Gauge label="Ocupación de abril" detail={`${nights} de 30 noches reservadas`} value={nights} max={30}
        thresholds={[{ from: 0, label: "Baja", tone: "warning" }, { from: 12, label: "Media", tone: "accent" }, { from: 22, label: "Alta", tone: "success" }]} />
      <input aria-label="Noches reservadas" type="range" min={0} max={30} value={nights} style={{ accentColor: "var(--accent)" }} onChange={e => setNights(e.target.valueAsNumber)} />
    </div>
  },
  "animated-counter": function Total() {
    const [nights, setNights] = useState(3)
    return <div className="stack">
      <div className="row"><AnimatedCounter value={nights * stays[0]!.price} locale="es-PY" prefix="Gs. " label="Total en Casa Lapacho" animateOnView /></div>
      <div className="row">
        <Button size="sm" variant="secondary" disabled={nights === 1} onClick={() => setNights(nights - 1)}>Quitar noche</Button>
        <span>{nights} {nights === 1 ? "noche" : "noches"}</span>
        <Button size="sm" disabled={nights === 30} onClick={() => setNights(nights + 1)}>Sumar noche</Button>
      </div>
    </div>
  },
  "code-block": () => <CodeBlock filename="reserva.json" language="json" code={JSON.stringify(booking, null, 2)} maxLines={10} />,
  "reorderable-list": function CleaningRoute() {
    const [items, setItems] = useState<ReorderableItem[]>(() => stays.slice(0, 4).map(stay => ({ id: stay.name, title: stay.name, detail: stay.zone })))
    return <div className="narrow stack"><strong>Orden de limpieza</strong><ReorderableList label="Orden de limpieza" items={items} onReorder={setItems} /></div>
  },
  "image-compare": () => <ImageCompare label="Casa Lapacho de día y de noche" labels={["Día", "Noche"]} aspectRatio="2 / 1"
    before={<View stay={stays[0]!} />} after={<View stay={stays[0]!} night />} />,
  "carousel": () => <Carousel label="Alojamientos en Encarnación" slideLabel={(i, count) => `Alojamiento ${i + 1} de ${count}`}>
    {stays.map(stay => <StayTile key={stay.name} stay={stay} />)}
  </Carousel>,
  "card-stack": function Favorites() {
    const [saved, setSaved] = useState<string[]>([])
    return <div className="stack">
      <CardStack items={stays} getKey={stay => stay.name} getLabel={stay => stay.name} renderCard={stay => <StayTile stay={stay} />}
        label="Elegí tus alojamientos favoritos" labels={{ left: "Pasar", right: "Guardar" }} outcomes={{ left: "Omitido", right: "Guardado" }}
        onDecide={(stay, decision) => { if (decision === "right") setSaved(names => [...names, stay.name]) }}
        onUndo={stay => setSaved(names => names.filter(name => name !== stay.name))} onReset={() => setSaved([])}
        renderEmpty={reset => <Button size="sm" variant="secondary" onClick={reset}>Volver a elegir</Button>} />
      <div className="row hint" role="status">{saved.length ? saved.join(" · ") : "Deslizá a la derecha para guardar."}</div>
    </div>
  },
  "bar-chart": () => <BarChart label="Reservas mensuales" data={monthly} period="2026" unit="reservas" categoryLabel="Mes" averageLabel="Promedio mensual" valueLabel="Total" />,
  "activity-heatmap": function Requests() {
    const [date, setDate] = useState("2026-12-18")
    const count = activity.find(day => day.date === date)!.count
    return <div className="stack">
      <ActivityHeatmap label="Consultas por día" days={activity} period="2026" locale="es-PY" unit={{ one: "consulta", other: "consultas" }}
        weekStartsOn={1} selectedDate={date} onSelectDate={setDate} />
      <div className="hint" role="status">{dayLabel.format(new Date(date))} · {count} {count === 1 ? "consulta" : "consultas"}</div>
    </div>
  },
  "timeline": () => <Timeline label="Historial de la reserva" locale="es-PY" timeZone="America/Asuncion"
    now={Date.UTC(2026, 11, 17)} defaultExpanded={["checkin"]} events={[
      { id: "checkout", at: "2026-12-15T10:48:00-03:00", title: "Salida registrada", meta: "Casa Lapacho", tone: "success", detail: "El equipo de limpieza recibió las llaves." },
      { id: "checkin", at: "2026-12-12T15:10:00-03:00", actor: "Ana Ríos", avatar: picture("Ana Ríos"), title: "recibió al grupo", detail: "Se alojaron cuatro personas por tres noches." },
      { id: "paid", at: "2026-12-12T14:50:00-03:00", title: "Saldo pagado", meta: "Gs. 630.000", tone: "success", detail: "El pago completó el total de Gs. 1.260.000." },
      { id: "booked", at: "2026-12-03T11:05:00-03:00", title: "Reserva confirmada", detail: "Se recibió la seña de Gs. 630.000." },
    ]} />,
  "line-chart": () => <div className="stack">
    <strong>Reservas directas en 2026</strong>
    <LineChart label="Reservas directas por mes" categoryLabel="Mes" data={monthly} unit="reservas" series={[
      { key: "web", label: "Sitio web", area: true },
      { key: "chat", label: "WhatsApp", dashed: true },
    ]} />
  </div>,
  "donut-chart": () => <ChannelShare chart={DonutChart} />,
  "streamgraph": () => <div className="stack">
    <strong>Origen de las reservas en 2026</strong>
    <Streamgraph label="Reservas por canal y mes" categoryLabel="Mes" unit="reservas" data={monthly} series={channels} />
  </div>,
  "brush-chart": () => <div className="stack">
    <strong>Visitas al sitio en 2026</strong>
    <BrushChart label="Visitas diarias al sitio" data={visits} unit="visitas" formatDate={d => dayLabel.format(d)}
      defaultRange={[Date.UTC(2026, 8, 1), Date.UTC(2026, 11, 30)]}
      annotations={[{ date: Date.UTC(2026, 10, 4), label: "Nueva galería", description: "Publicamos fotos de los seis alojamientos." }]} />
    <p className="hint">Mové los extremos de la franja inferior para elegir las fechas.</p>
  </div>,
  "ridgeline": () => <div className="stack">
    <strong>Noches por reserva según la zona</strong>
    <Ridgeline label="Noches por reserva" rowHeight={58} domain={[0,14]} tint={false} series={[
      { id: "centro", label: "A", values: [1, 1, 2, 2, 2, 2, 2, 3, 3, 3, 4, 5, 7] },
      { id: "playa", label: "B", values: [1, 2, 3, 3, 3, 4, 4, 4, 5, 5, 6, 6, 7, 9] },
      { id: "rio", label: "C", values: [2, 3, 3, 4, 5, 5, 6, 6, 6, 7, 7, 7, 8, 10, 12] },
    ]} />
    <div className="row hint"><span>A · Centro</span><span>B · San José</span><span>C · Costanera</span></div>
  </div>,
  "treemap": () => <div className="stack">
    <strong>Noches reservadas en diciembre</strong>
    <Treemap label="Noches reservadas por zona" height={290} formatValue={n => `${n} noches`}
      colorLabel="Ocupación" formatColor={n => `${Math.round(n)}%`}
      data={{ id: "all", label: "Encarnación", children: zones.map(({ name, homes }) => ({
        id: name, label: name, children: homes.map(home => ({ id: home.name, label: home.name, value: home.nights, color: home.nights / 31 * 100 })),
      })) }} />
    <p className="hint">Elegí una zona para ver sus alojamientos.</p>
  </div>,
  "waffle-chart": () => <ChannelShare chart={WaffleChart} />,
  "slope-chart": () => <div className="stack">
    <strong>Noches reservadas por alojamiento</strong>
    <SlopeChart label="Noches reservadas por alojamiento" startLabel="Noviembre" endLabel="Diciembre" highlightKey={stays[0]!.name}
      data={stays.map(home => ({ key: home.name, label: home.name, start: home.previous, end: home.nights }))} />
  </div>,
  "json-viewer": () => <JsonViewer label="Datos de la reserva" data={booking} rootName="reserva" defaultExpandDepth={2} pageSize={5} />,
  "tree-table": () => <TreeTable<{ name: string, nights: number }> label="Noches reservadas por zona y alojamiento" selectable
    rowLabel={row => row.name} defaultExpanded={["Costanera", "Centro"]} defaultSelected={["Casa Lapacho"]}
    rows={zones.map(zone => ({ id: zone.name, data: zone, children: zone.homes.map(home => ({ id: home.name, data: home })) }))}
    columns={[
      { id: "name", header: "Alojamiento", cell: row => row.name, sortValue: row => row.name, width: "minmax(0, 1fr)" },
      { id: "nights", header: "Noches", cell: row => row.nights, sortValue: row => row.nights, width: "92px", align: "end" },
    ]} />,
  "chat-thread": function Chat() {
    const [now] = useState(() => Date.now())
    return <div style={{ width: "min(100%, 520px)", height: "clamp(320px, 78dvh, 490px)", margin: "auto" }}>
      <ChatThread label="Conversación de prueba" locale="es-PY" currentUserId="host" placeholder="Escribí un mensaje de prueba"
        participants={[{ id: "host", name: "Encar Stays", avatar: picture("Encar Stays") }, { id: "guest", name: "Ana Ríos", avatar: picture("Ana Ríos") }]}
        defaultMessages={[
          { id: "first", authorId: "guest", text: "¡Hola! Llegamos a Encarnación a las dos.", createdAt: now - 410000 },
          { id: "second", authorId: "guest", text: "¿Podemos dejar las valijas antes de entrar?", createdAt: now - 390000 },
          { id: "third", authorId: "host", text: "Sí, pueden dejarlas en recepción desde el mediodía.", createdAt: now - 280000, status: "read", reactions: [{ emoji: "❤️", count: 1 }] },
          { id: "last", authorId: "guest", text: "¡Gracias! Nos vemos en un rato.", createdAt: now - 120000 },
        ]}
        readBy={{ guest: "third" }}
        labels={{
          send: "Enviar", attach: "Adjuntar archivos", attachments: "Archivos adjuntos", removeFile: name => `Quitar ${name}`,
          sending: "Enviando", sent: "Enviado", delivered: "Entregado", read: "Leído", failed: "Falló el envío", retry: "Reintentar",
          readBy: names => `Leído por ${names.join(", ")}`, today: "Hoy", yesterday: "Ayer", typing: names => `${names.join(", ")} está escribiendo`,
          newMessages: n => n === 1 ? "Un mensaje nuevo" : `${n} mensajes nuevos`, jumpToLatest: "Ir al último mensaje", unknownAuthor: "Huésped",
          addReaction: "Añadir reacción", reactions: "Reacciones", reactWith: emoji => `Reaccionar con ${emoji}`,
          reactionCount: (emoji, n, mine) => `${emoji} · ${n}${mine ? ", incluida tu reacción" : ""}`,
        }} />
    </div>
  },
  "plan-matrix": () => <PlanMatrix label="Compará las tarifas por noche" defaultPlan="flex"
    plans={[
      { id: "base", name: "Básica", price: price(390000) },
      { id: "flex", name: "Flexible", price: price(420000), featured: true },
      { id: "plus", name: "Con desayuno", price: price(460000) },
    ]}
    groups={[
      { id: "services", label: "Servicios incluidos", rows: [
        { label: "Wifi", values: { base: true, flex: true, plus: true } },
        { label: "Cochera", values: { base: false, flex: true, plus: true } },
        { label: "Desayuno", values: { base: false, flex: false, plus: true } },
      ] },
      { id: "terms", label: "Condiciones", rows: [
        { label: "Cambio de fechas", values: { base: false, flex: true, plus: true } },
        { label: "Hora de salida", values: { base: "10:00", flex: "11:00", plus: "12:00" } },
      ] },
    ]} />,
  "kbd": function Shortcuts() {
    const [index, setIndex] = useState(0)
    const move = (amount: number) => setIndex(i => (i + amount + stays.length) % stays.length)
    return <div className="narrow stack">
      <div role="status"><StayTile stay={stays[index]!} /></div>
      <div className="row">
        <Button variant="secondary" size="sm" onClick={() => move(-1)}><Kbd keys="left" listen onTrigger={() => move(-1)} /> Anterior</Button>
        <Button variant="secondary" size="sm" onClick={() => move(1)}>Siguiente <Kbd keys="right" listen onTrigger={() => move(1)} /></Button>
      </div>
    </div>
  },
  "status-dot": function Availability() {
    const states = [
      { status: "online", label: "Disponible" }, { status: "busy", label: "En una visita" },
      { status: "away", label: "En pausa" }, { status: "offline", label: "Fuera de horario" },
    ]
    const [state, setState] = useState(0)
    return <div className="row">
      <strong>Recepción</strong><StatusDot {...states[state]!} announce size="lg" />
      <Button size="sm" variant="secondary" onClick={() => setState((state + 1) % states.length)}>Cambiar estado</Button>
    </div>
  },
}
