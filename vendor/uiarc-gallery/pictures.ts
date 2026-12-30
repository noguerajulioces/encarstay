const tones = [
  ["#ffd9be","#aa453b"], ["#d4ecff","#12569d"], ["#d8f3e4","#166855"],
  ["#e4d9ff","#6345a0"], ["#fde9bb","#8b5624"], ["#ffdce5","#993d61"]
]

export function svg(markup: string) {
  return "data:image/svg+xml;charset=utf-8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160">' + markup + '</svg>')
}

export function picture(name: string) {
  const words = name.replace(/[^\p{L}\p{N} ]/gu," ").trim().split(/\s+/)
  const initials = words.slice(0,2).map(part => part[0]).join("").toUpperCase() || "ES"
  const tone = Array.from(name).reduce((n,letter) => (n * 31 + letter.charCodeAt(0)) % 811, 0)
  const [light,dark] = tones[tone % tones.length]
  return svg('<rect width="160" height="160" rx="22" fill="'+light+'"/><text x="80" y="102" text-anchor="middle" fill="'+dark+'" font-family="Arial,sans-serif" font-size="60" font-weight="600">'+initials+'</text>')
}

const profiles = ["Emma C", "Marcos J", "Jazmín B", "Olivia B", "Sofía R", "Iván S", "Ana W", "Clara N", "Ava M", "Dani K", "Julia R", "Mateo A", "Tomás H", "Andrés W", "Nadia C", "Diana F"]
export const v2Avatars = profiles.map(picture)
export function v2Avatar(seed: string | number) {
  return typeof seed === "number" ? v2Avatars[Math.abs(Math.trunc(seed)) % v2Avatars.length] : picture(seed)
}
