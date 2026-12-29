import { useState } from "react"
import { SignupForm } from "@/registry/blocks/signup-form/signup-form"
import { LogoMarquee } from "@/registry/blocks/logo-marquee/logo-marquee"
import { PlanComparison } from "@/registry/blocks/plan-comparison/plan-comparison"
import { PageHeader } from "@/registry/blocks/page-header/page-header"
import { EmptyStates } from "@/registry/blocks/empty-states/empty-states"
import { LoginCentered } from "@/registry/blocks/login-centered/login-centered"
import { SiteFooter } from "@/registry/blocks/site-footer/site-footer"
import { FaqSection } from "@/registry/blocks/faq-section/faq-section"
import { ContactSection } from "@/registry/blocks/contact-section/contact-section"
import { ComparisonTable } from "@/registry/blocks/comparison-table/comparison-table"
import { StatsBand } from "@/registry/blocks/stats-band/stats-band"
import { CtaSection } from "@/registry/blocks/cta-section/cta-section"
import { CommandPalette } from "@/registry/components/command-palette/command-palette"
import { NotificationCenter } from "@/registry/components/notification-center/notification-center"
import { OtpInput } from "@/registry/components/otp-input/otp-input"
import { picture, svg } from "./pictures"

function Code() {
  const [code,setCode] = useState("")
  const done = code.length === 6
  return <div className="narrow stack"><OtpInput label="Verificá tu ingreso" description="Usá el código de prueba 482913." value={code} onChange={setCode}
    error={done && code !== "482913" ? "Revisá los seis números." : undefined} />
    <output className="hint">{code === "482913" && "Código de prueba verificado."}</output></div>
}

function Palette() {
  const [choice,setChoice] = useState("")
  return <div className="stack">
    <CommandPalette items={[
      {id:"nuevo",label:"Nuevo chat",group:"Equipo de bots",shortcut:"⌘ N"},
      {id:"agenda",label:"Revisar la agenda local",group:"Equipo de bots",keywords:["eventos","festivales"]},
      {id:"redaccion",label:"Preparar un borrador para el blog",group:"Equipo de bots",keywords:["redacción","post"]},
      {id:"calendario",label:"Ver el calendario",group:"Administración"},
      {id:"casas",label:"Buscar un alojamiento",group:"Administración"},
      {id:"reservas",label:"Ver próximas reservas",group:"Administración"}
    ]} label="Acciones de Encar Stays" placeholder="Buscá un comando…" onSelect={item=>setChoice(item.label)} onClose={()=>parent.postMessage({type:"close-example"},"*")}/>
    <output className="hint">{choice ? "Elegiste «" + choice + "»." : "Navegá con las flechas y elegí con Enter."}</output>
  </div>
}

function Notifications() {
  const [open,setOpen] = useState(true)
  return <div className="stack" style={{minHeight:"min(440px, 78dvh)",alignItems:"center"}}>
    <NotificationCenter label="Notificaciones" open={open} onOpenChange={setOpen} notifications={[
      { id:"1",title:"Agenda local",time:"2 min",description:"Encontré 3 actividades para el fin de semana.",tone:"info",actor:{name:"Agenda local",photo:picture("Agenda local")} },
      { id:"2",title:"Artículo listo para revisar",time:"24 min",description:"Una tarde junto al río Paraná",tone:"success" },
      { id:"3",title:"Reserva actualizada",time:"1 h",description:"La fecha de ingreso cambió al 18 de enero.",tone:"warning" },
      { id:"4",title:"Calendario conectado",time:"Ayer",description:"Loft del Centro",read:true }
    ]} />
    {!open && <p className="hint">Abrí la campana para ver las novedades.</p>}
  </div>
}

function Footer() {
  const [selected,setSelected] = useState("")
  return <div className="stack">
    <SiteFooter brand={{name:"Encar Stays"}} tagline="Alojamientos en Encarnación." columns={[
      {title:"Descubrí",links:[{label:"Alojamientos"},{label:"Agenda local"},{label:"Guía de la ciudad"}]},
      {title:"Tu viaje",links:[{label:"Mis reservas"},{label:"Contacto"},{label:"Preguntas frecuentes"}]}
    ]} legal={[{label:"Privacidad"},{label:"Condiciones"}]} socials={[]} status={{label:"Atención disponible"}}
      newsletter={{title:"Ideas para tu próximo viaje",description:"Recibí la agenda del mes.",placeholder:"viajes@example.test"}}
      onNavigate={link=>setSelected(link.label)} />
    <output className="hint">{selected && "Elegiste «" + selected + "»."}</output>
  </div>
}

function Places() {
  const marks = [
    "M20 78L80 20L140 78V135H98V98H62V135H20Z",
    "M80 12L150 136H10ZM80 65L105 110H55Z",
    "M20 140V68A60 60 0 0 1 140 68V140H104V68A24 24 0 0 0 56 68V140Z",
    "M8 80L80 8L152 80L80 152ZM48 80L80 112L112 80L80 48Z",
    "M14 134A120 120 0 0 1 134 14V54A80 80 0 0 1 54 134ZM78 141A63 63 0 0 1 141 78V141Z",
    "M80 10L98 62L150 80L98 98L80 150L62 98L10 80L62 62Z"
  ]
  const colors = ["#366cf3","#dd613f","#906cd6","#168567","#cb517b","#976218"]
  return <LogoMarquee title="Colección de alojamientos" description="Casas, dúplex y departamentos en Encarnación." brands={
    ["Ribera","Mirador","El Portal","Centro","Costa","Luz del Sur"].map((name,i)=>({
      name, color:colors[i], icon:svg('<path fill-rule="evenodd" d="'+marks[i]+'"/>')
    }))
  }/>
}

export const blocks = {
  "signup-form": SignupForm,
  "login-centered": () => <LoginCentered demoEmail="viaje@example.test" demoCode="482913"/>,
  "plan-comparison": PlanComparison,
  "empty-states": EmptyStates,
  "page-header": PageHeader,
  "notification-center": Notifications,
  "command-palette": Palette,
  "otp-input": Code,
  "logo-marquee": Places,
  "site-footer": Footer,
  "contact-section": ()=><ContactSection title="Hablemos de tu estadía" description="Consultá por una reserva, un alojamiento o tu próxima visita." topics={["Fechas disponibles","Cambios en mi reserva","Cómo llegar"]}/>,
  "faq-section": ()=><FaqSection title="Antes de llegar" description="Información para preparar tu estadía." contact={null} items={[
    {question:"¿A qué hora puedo ingresar?",answer:"En este alojamiento podés entrar desde las 15:00. La salida es hasta las 11:00."},
    {question:"¿Dónde encuentro la dirección?",answer:"Abrí el detalle de tu reserva y buscá la sección «Cómo llegar»."},
    {question:"¿Puedo dejar el auto?",answer:"El departamento incluye una cochera cubierta para un vehículo."},
    {question:"¿Hay actividades cerca?",answer:"La costanera queda a cinco cuadras. En la agenda local podés ver los eventos del fin de semana."}
  ]}/>,
  "comparison-table": ()=><ComparisonTable title="Compará alojamientos" description="Elegí según el tamaño de tu grupo y los servicios que necesitás." columns={[
    {id:"loft",name:"Loft",caption:"Centro",highlight:true},{id:"casa",name:"Casa",caption:"Ribera"},{id:"duplex",name:"Dúplex",caption:"Mirador"}
  ]} sections={[
    {id:"sitio",title:"Espacio",rows:[
      {id:"capacidad",feature:"Huéspedes",values:{loft:"2",casa:"6",duplex:"4"}},
      {id:"habitaciones",feature:"Dormitorios",values:{loft:"1",casa:"3",duplex:"2"}},
      {id:"terraza",feature:"Terraza privada",values:{loft:false,casa:true,duplex:true}}
    ]},
    {id:"servicios",title:"Servicios",rows:[
      {id:"wifi",feature:"Wi-Fi",values:{loft:true,casa:true,duplex:true}},
      {id:"garaje",feature:"Cochera",values:{loft:false,casa:true,duplex:true}},
      {id:"piscina",feature:"Piscina",values:{loft:false,casa:true,duplex:false}}
    ]}
  ]} cta={{label:"Elegir loft",doneLabel:"Loft seleccionado"}}/>,
  "stats-band": ()=><StatsBand title="Enero en números" description="Resumen de los alojamientos de Encarnación." locale="es-PY" layout="divided" stats={[
    {label:"Reservas",value:86,detail:"12 más que en diciembre",visual:{kind:"trend",values:[35,42,32,44,51,54,68,62,74,86]}},
    {label:"Ocupación",value:82,suffix:"%",detail:"Promedio mensual",visual:{kind:"uptime",days:[90,80,100,100,95,78,74,95,100,86,56,60,75,97,86,100,92,74,66,81,92,99,90,70,89,100,100,86,75,91,84]}},
    {label:"Estadía habitual",value:4,suffix:"\u00a0noches",detail:"Mediana de las reservas",visual:{kind:"distribution",bins:[6,14,20,19,12,8,4,2,1],max:9,marker:4}}
  ]}/>,
  "cta-section": ()=><CtaSection title="Un fin de semana junto al río" description="Descubrí alojamientos a pasos de la Costanera de Encarnación." primaryAction={{label:"Ver disponibilidad",confirmedLabel:"Fechas consultadas"}} secondaryAction={null} note="Elegí tus fechas y el tamaño de tu grupo." faces={["Ana","María","Martín"].map(picture)}/>
}
