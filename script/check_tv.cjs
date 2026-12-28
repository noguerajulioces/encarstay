const { chromium } = require("playwright-core")
const assert = require("node:assert/strict")
const fs = require("node:fs")

const baseURL = "http://127.0.0.1:4389"
const executablePath = process.env.TV_TEST_CHROMIUM
const homes = [
  ["Quinta Privada con Entorno Natural", "Valentina"],
  ["Cabaña Amplia con Piscina", "João"],
  ["Depto. con Balcón y Vista al Río", "Sofía"],
  ["Loft con Piscina Privada", "Alex"],
  ["Estudio junto a la Costanera", "María"]
]

async function page(context) {
  await context.route("**/*", route =>
    route.request().url().startsWith(baseURL + "/") ? route.continue() : route.abort())
  const tab = context.pages()[0] || await context.newPage()
  tab.setDefaultTimeout(25000)
  return tab
}

async function startTV(profile, offline = false) {
  return page(await chromium.launchPersistentContext(profile, {
    executablePath, baseURL, offline, viewport: { width: 1280, height: 720 },
    args: ["--kiosk", "--disable-background-networking"]
  }))
}

async function run() {
  const session = fs.mkdtempSync("tmp/test-tv-")
  const browser = await chromium.launch({ executablePath })
  const devices = []
  try {
    const admin = await page(await browser.newContext({ baseURL, viewport: { width: 390, height: 844 } }))
    await admin.goto("/admin/session/new")
    await admin.locator("[name=email]").fill("admin@reservas.test")
    await admin.locator("[name=password]").fill("password")
    await admin.locator("[type=submit]").first().click()
    await admin.waitForURL("**/admin")
    const guides = new Set()
    for (const [i, [home, guest]] of homes.entries()) {
      const profile = session + "/" + i
      const tv = await startTV(profile)
      const label = session + "-" + i
      const card = admin.locator("article").filter({ hasText: label })
      devices.push({ tv, card, profile, guest })
      await tv.goto("/tv")
      const code = await tv.locator("[data-pairing-code]").textContent()
      await admin.goto("/admin/screens")
      await admin.locator("input[name=code]").fill(code.trim())
      await admin.locator("select[name=property_id]").selectOption({ label: home })
      await admin.locator("input[name=label]").first().fill(label)
      await admin.getByRole("button", { name: "Vincular", exact: true }).click()
      await card.waitFor()
    }

    for (const [i, { tv, guest }] of devices.entries()) {
      await tv.locator("h1 [data-private]").waitFor()
      assert.ok((await tv.locator("h1").innerText()).includes(guest))
      const href = await tv.locator(".scan").getAttribute("href")
      guides.add(href)
      const phone = await page(await browser.newContext({ baseURL, viewport: { width: 375, height: 812 } }))
      await phone.goto(href)
      assert.equal(await phone.locator("h1").textContent(), homes[i][0])
      assert.equal(await phone.locator("details").count(), 3)
      assert.ok(!(await phone.locator("body").innerText()).includes(guest))
      await phone.context().close()
    }
    assert.equal(guides.size, homes.length)
    console.log("Cinco pantallas con saludos y guías independientes.")

    const first = devices[0]
    await first.tv.waitForFunction(() => navigator.serviceWorker.controller)
    await first.tv.context().close()
    first.tv = await startTV(first.profile, true)
    await first.tv.goto("/tv")
    await first.tv.locator("[data-tv-retry]").waitFor()
    assert.ok(!(await first.tv.locator("body").innerText()).includes(first.guest))
    await first.tv.context().setOffline(false)
    await first.tv.locator("h1 [data-private]").waitFor()
    assert.ok((await first.tv.locator("h1").innerText()).includes(first.guest))
    console.log("Arranque sin conexión y recuperación sin volver a vincular.")

    for (const { tv, card } of devices) {
      admin.once("dialog", dialog => dialog.accept())
      await card.locator("summary").click()
      await card.getByRole("button", { name: "Desvincular" }).click()
      await card.waitFor({ state: "hidden" })
      await tv.reload()
      await tv.locator("[data-pairing-code]").waitFor()
    }
    console.log("Se revocaron las cinco pantallas de prueba.")
  } finally {
    await Promise.all(devices.map(device => device.tv.context().close()))
    await browser.close()
    fs.rmSync(session, { recursive: true, force: true })
  }
}

run().catch(error => {
  console.error(error)
  process.exitCode = 1
})
