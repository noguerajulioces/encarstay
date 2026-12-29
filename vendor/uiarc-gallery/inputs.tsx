import { useState } from "react"
import { Input } from "@/registry/components/input/input"
import { Textarea } from "@/registry/components/textarea/textarea"
import { Select } from "@/registry/components/select/select"
import { Combobox } from "@/registry/components/combobox/combobox"
import { Checkbox } from "@/registry/components/checkbox/checkbox"
import { Switch } from "@/registry/components/switch/switch"
import { MultiSelect } from "@/registry/components/multi-select/multi-select"
import { NumberField } from "@/registry/components/number-field/number-field"
import { PasswordField } from "@/registry/components/password-field/password-field"
import { SearchField } from "@/registry/components/search-field/search-field"
import { TagInput } from "@/registry/components/tag-input/tag-input"
import { FileDropzone } from "@/registry/components/file-dropzone/file-dropzone"
import { RadioGroup } from "@/registry/components/radio-group/radio-group"
import SegmentedControl from "@/registry/components/segmented-control/segmented-control"
import { Calendar, addDays } from "@/registry/components/calendar/calendar"
import { DatePicker } from "@/registry/components/date-picker/date-picker"
import { TimePicker } from "@/registry/components/time-picker/time-picker"
import { Rating } from "@/registry/components/rating/rating"
import { Slider } from "@/registry/components/slider/slider"
import { ElasticSlider } from "@/registry/components/elastic-slider/elastic-slider"
import { RangeHistogramSlider } from "@/registry/components/range-histogram-slider/range-histogram-slider"
import { RulerSlider } from "@/registry/components/ruler-slider/ruler-slider"
import { InlineEdit } from "@/registry/components/inline-edit/inline-edit"
import { ExpandingSearch } from "@/registry/components/expanding-search/expanding-search"
import { ChipGroup } from "@/registry/components/chip-group/chip-group"
import { PasswordStrength, createPasswordRules } from "@/registry/components/password-strength/password-strength"
import { SignaturePad } from "@/registry/components/signature-pad/signature-pad"
import { DateRangePicker } from "@/registry/components/date-range-picker/date-range-picker"
import { ColorPicker } from "@/registry/components/color-picker/color-picker"
import { MorphSelect } from "@/registry/components/morph-select/morph-select"
import { ScrubInput } from "@/registry/components/scrub-input/scrub-input"
import { PhoneInput } from "@/registry/components/phone-input/phone-input"
import { MoneyInput } from "@/registry/components/money-input/money-input"
import { ShortcutRecorder } from "@/registry/components/shortcut-recorder/shortcut-recorder"
import { MentionInput } from "@/registry/components/mention-input/mention-input"
import { RichTextEditor } from "@/registry/components/rich-text-editor/rich-text-editor"
import { BillingToggle, BillingPrice } from "@/registry/components/billing-toggle/billing-toggle"
import { RadioCards } from "@/registry/components/radio-cards/radio-cards"
import { ToggleGroup, ToggleGroupItem } from "@/registry/components/toggle-group/toggle-group"
import { FormField } from "@/registry/components/form-field/form-field"
import { InputGroup, InputGroupAddon, InputGroupButton, InputGroupInput } from "@/registry/components/input-group/input-group"
import { picture } from "./pictures"

const stays = [
  { id: "sauce", title: "Casa del Sauce", meta: "San José" },
  { id: "mirador", title: "Loft Mirador", meta: "Costanera" },
  { id: "patio", title: "Patio de los Lapachos", meta: "Centro" },
  { id: "brisa", title: "Brisa del Paraná", meta: "Mboi Ka’e" },
]

const amenities = [
  { value: "wifi", label: "Wifi" },
  { value: "pool", label: "Piscina" },
  { value: "garage", label: "Cochera" },
  { value: "grill", label: "Parrilla" },
  { value: "balcony", label: "Balcón" },
  { value: "ac", label: "Aire acondicionado" },
]

const agenda = [
  { value: "arrivals", label: "Llegadas", entry: "15:30 · Casa del Sauce" },
  { value: "departures", label: "Salidas", entry: "10:00 · Loft Mirador" },
  { value: "cleaning", label: "Limpieza", entry: "11:00 · Loft Mirador" },
]

const arrival = new Date(2027, 0, 15)
const prices = [
  150, 170, 190, 210, 220, 225, 230, 240, 240, 250, 255, 260, 270, 270, 275, 280,
  280, 280, 290, 290, 300, 300, 310, 315, 320, 320, 320, 330, 340, 350, 350, 360,
  370, 390, 400, 410, 420, 440, 450, 450, 455, 460, 470, 490, 515, 530, 550, 590,
  610, 620, 645, 670, 720, 750,
].map(thousands => thousands * 1000)

export const inputs = {
  "input": function ListingTitle() {
    const [title, setTitle] = useState("Loft con vista al Paraná")
    return <div className="narrow">
      <Input label="Título del anuncio" value={title} maxLength={50}
        onChange={event => setTitle(event.target.value)}
        description={`${title.length} de 50 caracteres`}
        error={title.trim() ? undefined : "Escribí el título del anuncio."} />
    </div>
  },

  "textarea": () => <div className="narrow">
    <Textarea label="Indicaciones para llegar" rows={4}
      defaultValue="La entrada está frente a la plaza. Al llegar, tocá el timbre de recepción."
      description="Estas indicaciones aparecen en la guía de bienvenida." />
  </div>,

  "select": () => <div className="narrow">
    <Select label="Idioma de la guía" defaultValue="es" options={[
      { value: "es", label: "Español" },
      { value: "pt", label: "Português" },
      { value: "en", label: "English" },
    ]} />
  </div>,

  "combobox": () => <div className="narrow">
    <Combobox label="Alojamiento" placeholder="Buscá por nombre o zona"
      emptyMessage="No encontramos alojamientos en esa zona."
      options={stays.map(stay => ({ value: stay.id, label: stay.title, keywords: [stay.meta] }))} />
  </div>,

  "checkbox": () => <div className="stack narrow">
    <Checkbox label="Preparar la cuna" description="Dejarla junto a la cama principal." defaultChecked />
    <Checkbox label="Agregar una toalla por huésped" />
  </div>,

  "switch": () => <div className="stack narrow">
    <Switch label="Mostrar el nombre del alojamiento en la TV" defaultChecked />
    <Switch label="Mostrar la clave de wifi" />
  </div>,

  "multi-select": () => <div className="narrow">
    <MultiSelect label="Servicios incluidos" placeholder="Elegí los servicios" options={amenities}
      defaultValue={["wifi", "pool", "garage"]} />
  </div>,

  "number-field": () => <div className="narrow">
    <NumberField label="Huéspedes" defaultValue={2} min={1} max={8} locale="es-PY" scrub
      description="Capacidad máxima de 8 personas."
      limitHint={edge => edge === "min" ? "Mínimo de 1 huésped" : "Máximo de 8 huéspedes"} />
  </div>,

  "password-field": () => <div className="narrow">
    <PasswordField label="Clave de wifi de prueba" defaultValue="CasaDelSauce!" autoComplete="off"
      description="Tocá el ojo para revisar la clave de ejemplo."
      messages={{ showPassword: "Mostrar la clave", hidePassword: "Ocultar la clave" }} />
  </div>,

  "search-field": function FindStay() {
    const [query, setQuery] = useState("")
    const matches = stays.filter(stay => stay.title.toLowerCase().includes(query.trim().toLowerCase()))
    return <div className="stack narrow">
      <SearchField label="Buscar alojamiento" placeholder="Nombre del alojamiento"
        value={query} onValueChange={setQuery} />
      <div className="stack" aria-live="polite">
        {matches.map(stay => <div key={stay.id} style={{ display: "flex", justifyContent: "space-between", gap: 12 }}>
          <span>{stay.title}</span><span className="hint">{stay.meta}</span>
        </div>)}
        {!matches.length && <span className="hint">No encontramos ese nombre. Probá con otra palabra.</span>}
      </div>
    </div>
  },

  "tag-input": () => <div className="narrow">
    <TagInput label="Etiquetas del alojamiento" defaultValue={["Frente al río", "Familiar"]}
      placeholder="Nueva etiqueta" description="Presioná Enter para agregar una etiqueta." />
  </div>,

  "file-dropzone": () => <div className="narrow">
    <FileDropzone label="Fotos del alojamiento" description="Arrastrá fotos o elegilas desde tu dispositivo."
      accept="image/jpeg,image/png,image/webp" maxSize={5 * 1024 * 1024} maxFiles={4}
      dropLabel="Soltá las fotos aquí" note="Hasta 4 fotos de 5 MB cada una. Se quedan en tu dispositivo."
      defaultItems={[{ id: "patio", name: "patio.jpg", size: 684120, preview: picture("Patio de los Lapachos") }]} />
  </div>,

  "radio-group": function ArrivalMethod() {
    const [method, setMethod] = useState("desk")
    return <div className="narrow">
      <RadioGroup label="Entrega de llaves" value={method} onValueChange={setMethod} options={[
        { value: "desk", label: "En recepción", description: "De 14:00 a 20:00." },
        { value: "box", label: "Caja de seguridad", description: "Disponible a partir de las 14:00." },
      ]} />
    </div>
  },

  "segmented-control": function Schedule() {
    const [view, setView] = useState("arrivals")
    return <div className="stack narrow">
      <SegmentedControl fullWidth label="Agenda de hoy" value={view} onValueChange={setView} options={agenda} />
      <div className="row" aria-live="polite">{agenda.find(item => item.value === view)?.entry}</div>
    </div>
  },

  "calendar": function ArrivalCalendar() {
    const [day, setDay] = useState(arrival)
    return <div className="stack narrow" style={{ alignItems: "center" }}>
      <div className="row" aria-live="polite">Llegada el {day.toLocaleDateString("es-PY", { dateStyle: "long" })}</div>
      <Calendar value={day} onChange={setDay} locale="es-PY" />
    </div>
  },

  "date-picker": function ArrivalDate() {
    const [day, setDay] = useState<Date | undefined>(arrival)
    return <div className="narrow">
      <DatePicker label="Fecha de llegada" placeholder="Elegí una fecha" locale="es-PY"
        value={day} onChange={setDay} />
    </div>
  },

  "time-picker": () => <div className="narrow">
    <TimePicker label="Hora estimada de llegada" defaultValue="15:30" minuteStep={15} format="24h"
      description="Hora local de Encarnación." />
  </div>,

  "rating": () => <div className="row">
    <Rating label="¿Cómo estuvo la estadía?" defaultValue={4} emptyLabel="Sin calificar"
      valueLabels={["Muy mala", "Mala", "Regular", "Buena", "Excelente"]} />
  </div>,

  "slider": () => <div className="narrow">
    <Slider label="Distancia máxima a la playa" min={100} max={2000} step={100} defaultValue={600}
      format={distance => `${distance} m`} marks={[100, 500, 1000, 1500, 2000]} />
  </div>,

  "elastic-slider": () => <div className="narrow">
    <ElasticSlider label="Volumen de la TV" defaultValue={35} format={value => `${value} %`}
      marks={[0, 25, 50, 75, 100]} />
  </div>,

  "range-histogram-slider": function NightlyRates() {
    const [range, setRange] = useState<[number, number]>([250000, 550000])
    const matches = prices.filter(price => price >= range[0] && price <= range[1])
    return <div className="stack narrow">
      <RangeHistogramSlider label="Precio por noche" data={prices} bins={24}
        min={150000} max={750000} step={5000} value={range} onValueChange={setRange}
        thumbLabels={["Precio mínimo", "Precio máximo"]}
        format={price => `₲ ${price.toLocaleString("es-PY")}`} />
      <span className="hint" aria-live="polite">{matches.length} de {prices.length} alojamientos en este rango.</span>
    </div>
  },

  "ruler-slider": () => <div className="narrow">
    <RulerSlider label="Tiempo de limpieza" min={15} max={180} defaultValue={75} step={5} majorEvery={3} spacing={14} unit="min" />
  </div>,

  "inline-edit": function RenameStay() {
    const [title, setTitle] = useState("Casa del Sauce")
    return <div className="stack narrow">
      <span className="hint">Tocá el nombre del alojamiento para editarlo.</span>
      <InlineEdit label="Nombre del alojamiento" value={title} onSave={setTitle}
        validate={name => name.trim() ? null : "Ingresá un nombre."} />
    </div>
  },

  "expanding-search": function SearchStays() {
    const [title, setTitle] = useState("Buscá un alojamiento con la lupa.")
    return <div className="stack narrow">
      <ExpandingSearch label="Buscar alojamiento" anchor="center" items={stays} suggestions={stays}
        suggestionsLabel="Alojamientos" placeholder="Nombre del alojamiento" emptyHint="Probá con otra palabra."
        onSelect={stay => setTitle(stay.title)} />
      <div className="row hint" aria-live="polite">{title}</div>
    </div>
  },

  "chip-group": function StayFilters() {
    const [filters, setFilters] = useState(["wifi", "pool"])
    return <div className="narrow">
      <ChipGroup label="Filtrar por servicios" options={amenities} value={filters} onValueChange={setFilters} />
    </div>
  },

  "password-strength": () => <div className="narrow">
    <PasswordStrength label="Contraseña de prueba" defaultValue="Brisa27" autoComplete="off"
      rules={createPasswordRules({ labels: {
        length: minimum => `Al menos ${minimum} caracteres`,
        case: "Mayúsculas y minúsculas", number: "Un número", symbol: "Un símbolo",
      } })}
      messages={{
        levels: { tooShort: "Muy corta", weak: "Débil", fair: "Regular", good: "Buena", strong: "Fuerte" },
        showPassword: "Mostrar contraseña", meterLabel: "Seguridad de la contraseña",
        noPassword: "Sin contraseña", rulesLabel: "Requisitos de la contraseña",
        ruleMet: ", cumplido", ruleNotMet: ", pendiente", remainingSuffix: "más",
        summary: ({ label, met, total }) => `${label}. Cumple ${met} de ${total} requisitos.`,
      }} />
  </div>,

  "signature-pad": () => <SignaturePad label="Firma de prueba" hint="Dibujá un trazo de prueba"
    signer="Entrega de llaves" defaultColor="blue" fileName="trazo-de-prueba" />,

  "date-range-picker": () => <div className="row">
    <DateRangePicker label="Fechas de la estadía" placeholder="Elegí las fechas" locale="es-PY"
      weekStartsOn={1} defaultValue={{ start: arrival, end: addDays(arrival, 3) }}
      presets={[2, 7, 14].map(nights => ({
        label: `${nights} noches`,
        range: today => ({ start: today, end: addDays(today, nights) }),
      }))} />
  </div>,

  "color-picker": () => <div style={{ width: "min(100%, 304px)", marginInline: "auto" }}>
    <ColorPicker label="Color de la guía" defaultValue="#117767" defaultSwatches={[
      { id: "water", color: "#117767" },
      { id: "sky", color: "#2369B4" },
      { id: "sand", color: "#D5A15C" },
      { id: "sunset", color: "#C9573B" },
    ]} />
  </div>,

  "morph-select": () => <div style={{ width: "min(100%, 272px)", marginInline: "auto" }}>
    <MorphSelect label="Alojamiento" defaultValue="mirador" searchable searchPlaceholder="Buscar por nombre"
      items={stays.map(stay => ({ value: stay.id, label: stay.title, meta: stay.meta }))} />
  </div>,

  "scrub-input": () => <div className="stack narrow">
    <ScrubInput label="Superficie" min={10} max={300} defaultValue={65} unit="m²" track pointerLock={false} />
    <span className="hint">Arrastrá la etiqueta o escribí un cálculo, como 12 × 5.</span>
  </div>,

  "phone-input": () => <div className="narrow">
    <PhoneInput label="Teléfono de prueba" defaultCountry="AR" preferredCountries={["AR", "BR"]}
      description="Probá el formato con un número ficticio." />
  </div>,

  "money-input": () => <div className="narrow">
    <MoneyInput label="Presupuesto por noche" defaultCurrency="PYG" currencies={["PYG"]}
      defaultValue={350000} locale="es-PY" min={0} step={5000} quickAdd={[10000, 25000, 50000]} />
  </div>,

  "shortcut-recorder": () => <div className="narrow">
    <ShortcutRecorder label="Atajo para abrir la agenda" defaultValue="mod+shift+j" placeholder="Grabar atajo"
      bindings={[{ label: "Buscar alojamiento", shortcut: "mod+k" }]}
      description="Tocá el campo y probá una combinación de teclas." />
  </div>,

  "mention-input": () => <div className="stack narrow">
    <MentionInput aria-label="Nota interna" placeholder="Escribí una nota para el equipo" minRows={3}
      people={[
        { id: "desk", name: "Recepción", role: "Llegadas", avatar: picture("Recepción") },
        { id: "cleaning", name: "Limpieza", role: "Habitaciones", avatar: picture("Limpieza") },
        { id: "support", name: "Mantenimiento", role: "Reparaciones", avatar: picture("Mantenimiento") },
      ]}
      channels={[
        { id: "arrivals", name: "llegadas", description: "Entrega de llaves" },
        { id: "guides", name: "guías", description: "Información para huéspedes" },
      ]} />
    <span className="hint">Usá @ para mencionar a un equipo o # para elegir un canal.</span>
  </div>,

  "rich-text-editor": () => <div className="stack">
    <RichTextEditor aria-label="Guía de bienvenida" placeholder="Escribí la guía del alojamiento"
      blockHint="Escribí / para elegir el formato"
      defaultMarkdown={"## Bienvenidos a Casa del Sauce\n\nLa recepción abre a las **14:00**. Al salir, dejá las llaves en el mostrador.\n\n- Wifi en toda la casa\n- Toallas en el placard"} />
    <span className="hint">Seleccioná texto para cambiar el formato o escribí / en una línea nueva.</span>
  </div>,

  "billing-toggle": function StayRate() {
    const [period, setPeriod] = useState("night")
    const week = period === "week"
    return <div className="stack narrow" style={{ alignItems: "center" }}>
      <BillingToggle label="Duración de la estadía" value={period} onValueChange={setPeriod} options={[
        { value: "night", label: "Por noche" },
        { value: "week", label: "Semanal", badge: "−20 %" },
      ]} />
      <BillingPrice amount={week ? 280 : 50} was={week ? 350 : undefined} currency="US$"
        period={week ? "por semana" : "por noche"} />
    </div>
  },

  "radio-cards": () => <RadioCards aria-label="Tipo de alojamiento" defaultValue="loft" options={[
    { value: "room", label: "Habitación", description: "Baño privado y acceso al patio.", meta: "2 huéspedes" },
    { value: "loft", label: "Loft", description: "Cocina equipada y balcón al río.", meta: "3 huéspedes" },
    { value: "house", label: "Casa", description: "Dos dormitorios, parrilla y cochera.", meta: "6 huéspedes" },
  ]} />,

  "toggle-group": () => <div className="stack narrow" style={{ alignItems: "center" }}>
    <span className="hint">Idiomas disponibles en la guía</span>
    <ToggleGroup type="multiple" label="Idiomas de la guía" defaultValue={["es", "pt"]}>
      <ToggleGroupItem value="es" label="Español">ES</ToggleGroupItem>
      <ToggleGroupItem value="pt" label="Portugués">PT</ToggleGroupItem>
      <ToggleGroupItem value="en" label="Inglés">EN</ToggleGroupItem>
    </ToggleGroup>
  </div>,

  "form-field": function WelcomeMessage() {
    const [message, setMessage] = useState("Te damos la bienvenida a Casa del Sauce.")
    const error = !message.trim() ? "Escribí un saludo." : message.length > 52 ? "Acortá el saludo." : undefined
    return <div className="narrow">
      <FormField label="Saludo en la TV" maxLength={52} error={error}
        success={!error && "El saludo cabe en la pantalla."}>
        <input value={message} onChange={event => setMessage(event.target.value)} />
      </FormField>
    </div>
  },

  "input-group": function GuideCode() {
    const [code, setCode] = useState("SAUCE")
    return <div className="narrow">
      <FormField label="Código de la guía">
        {control => <InputGroup>
          <InputGroupAddon variant="segment">ES-</InputGroupAddon>
          <InputGroupInput {...control} value={code} placeholder="Código"
            onChange={event => setCode(event.target.value.toUpperCase())} />
          <InputGroupButton onClick={() => setCode(code ? "" : "SAUCE")}>{code ? "Borrar" : "Restaurar"}</InputGroupButton>
        </InputGroup>}
      </FormField>
    </div>
  },
}
