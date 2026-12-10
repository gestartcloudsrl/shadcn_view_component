import { Controller } from "@hotwired/stimulus"
import { FloatingLayer } from "shadcn/floating"

export default class extends Controller {
  static targets = [ "card", "name", "phone", "jobs", "free", "person", "personLink", "jobLink", "jobText" ]
  static values = {
    side: { type: String, default: "right" },
    align: { type: String, default: "center" },
    sideOffset: { type: Number, default: 8 },
    openDelay: { type: Number, default: 200 },
    closeDelay: { type: Number, default: 200 }
  }

  connect() {
    this.root = this.element.closest("[data-slot=event-calendar]") || this.element.parentElement
    this.card = this.cardTarget
    this.card.hidden = true

    this.onOver = this.over.bind(this)
    this.onOut = this.out.bind(this)
    this.onFocusIn = this.focusIn.bind(this)
    this.onFocusOut = this.focusOut.bind(this)
    this.onHold = this.hold.bind(this)
    this.onRelease = this.release.bind(this)

    this.root.addEventListener("pointerover", this.onOver)
    this.root.addEventListener("pointerout", this.onOut)
    this.root.addEventListener("focusin", this.onFocusIn)
    this.root.addEventListener("focusout", this.onFocusOut)
    this.card.addEventListener("pointerenter", this.onHold)
    this.card.addEventListener("pointerleave", this.onRelease)
  }

  disconnect() {
    this.cancel()
    this.layer?.destroy()
    this.layer = null
    this.chip = null

    this.root.removeEventListener("pointerover", this.onOver)
    this.root.removeEventListener("pointerout", this.onOut)
    this.root.removeEventListener("focusin", this.onFocusIn)
    this.root.removeEventListener("focusout", this.onFocusOut)
    this.card.removeEventListener("pointerenter", this.onHold)
    this.card.removeEventListener("pointerleave", this.onRelease)
  }

  over(event) {
    if (this.isTouch(event)) return

    const chip = this.chipOf(event.target)
    if (!chip || chip.contains(event.relatedTarget)) return

    this.openOn(chip)
  }

  out(event) {
    if (this.isTouch(event)) return

    const chip = this.chipOf(event.target)
    if (!chip || chip.contains(event.relatedTarget)) return

    this.closeSoon()
  }

  focusIn(event) {
    const chip = this.chipOf(event.target)
    if (chip) this.openOn(chip)
  }

  focusOut(event) {
    if (this.chipOf(event.target)) this.closeSoon()
  }

  hold(event) {
    if (!this.isTouch(event)) this.cancel()
  }

  release(event) {
    if (!this.isTouch(event)) this.closeSoon()
  }

  openOn(chip) {
    this.cancel()
    if (this.layer?.open && this.chip === chip) return

    this.timer = setTimeout(() => this.show(chip), this.openDelayValue)
  }

  closeSoon() {
    this.cancel()
    this.timer = setTimeout(() => this.layer?.hide(), this.closeDelayValue)
  }

  cancel() {
    if (this.timer) clearTimeout(this.timer)
    this.timer = null
  }

  show(chip) {
    if (this.chip !== chip) {
      this.layer?.destroy()
      this.fill(JSON.parse(chip.dataset.eventCalendarPersonCard))
      this.chip = chip
      this.layer = new FloatingLayer({
        trigger: chip,
        content: this.card,
        prefix: "hover-card",
        side: this.sideValue,
        align: this.alignValue,
        sideOffset: this.sideOffsetValue
      })
    }

    this.layer.show()
  }

  fill(card) {
    this.nameTarget.textContent = card.name

    this.phoneTarget.hidden = !card.phone
    this.phoneTarget.textContent = card.phone || ""
    if (card.phone) this.phoneTarget.href = `tel:${card.phone.replace(/[^+0-9]/g, "")}`
    else this.phoneTarget.removeAttribute("href")

    const jobs = card.jobs || []
    this.jobsTarget.replaceChildren(...jobs.map((job) => this.jobRow(job)))
    this.jobsTarget.hidden = jobs.length === 0
    this.freeTarget.hidden = !card.free

    this.personTarget.hidden = !card.url
    if (card.url) this.personLinkTarget.href = card.url
    else this.personLinkTarget.removeAttribute("href")
  }

  jobRow([ time, label, href ]) {
    const template = href ? this.jobLinkTarget : this.jobTextTarget
    const row = template.content.firstElementChild.cloneNode(true)
    const timeElement = row.querySelector("[data-job=time]")

    if (time) timeElement.textContent = time
    else timeElement.remove()
    row.querySelector("[data-job=label]").textContent = label
    if (href) row.querySelector("a").href = href

    return row
  }

  chipOf(target) {
    return target?.closest?.("[data-event-calendar-person-card]")
  }

  isTouch(event) {
    return event?.pointerType === "touch"
  }
}
