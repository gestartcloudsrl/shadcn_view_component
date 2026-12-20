import { Controller } from "@hotwired/stimulus"
import { uniqueId } from "shadcn/id"
import { FloatingLayer } from "shadcn/floating"
import { trapFocus, focusFirst } from "shadcn/focus"

export default class extends Controller {
  static targets = [ "content", "frame", "loading" ]
  static values = {
    side: { type: String, default: "right" },
    align: { type: String, default: "start" },
    sideOffset: { type: Number, default: 6 }
  }

  connect() {
    this.root = this.element.closest("[data-slot=event-calendar]") || this.element.parentElement
    this.content = this.contentTarget
    this.frame = this.frameTarget
    this.loading = this.loadingTarget.content

    this.content.hidden = true
    this.content.id ||= uniqueId("shadcn-popover")

    this.onClick = this.click.bind(this)
    this.root.addEventListener("click", this.onClick)
  }

  disconnect() {
    this.root.removeEventListener("click", this.onClick)
    this.layer?.destroy()
    this.layer = null
    this.chip = null
  }

  click(event) {
    const chip = this.chipOf(event.target)
    if (chip) this.toggle(chip)
  }

  toggle(chip) {
    if (this.layer?.open && this.chip === chip) this.layer.hide()
    else this.openOn(chip)
  }

  openOn(chip) {
    if (this.chip !== chip) {
      this.layer?.destroy()
      this.chip = chip
      chip.after(this.content)
      this.load(chip)
      this.layer = new FloatingLayer({
        trigger: chip,
        content: this.content,
        prefix: "popover",
        side: this.sideValue,
        align: this.alignValue,
        sideOffset: this.sideOffsetValue,
        onOpen: () => {
          chip.setAttribute("aria-controls", this.content.id)
          chip.setAttribute("aria-expanded", "true")
          this.releaseFocus = trapFocus(this.content, chip)
          focusFirst(this.content)
        },
        onClose: () => {
          chip.setAttribute("aria-expanded", "false")
          chip.removeAttribute("aria-controls")
          this.releaseFocus?.()
          this.releaseFocus = null
        }
      })
    }

    this.layer.show()
  }

  close() {
    this.layer?.hide()
  }

  load(chip) {
    const src = chip.dataset.eventCalendarPopoverSrc
    if (this.frame.getAttribute("src") === src) return

    this.frame.replaceChildren(this.loading.cloneNode(true))
    this.frame.id = chip.dataset.eventCalendarPopoverFrame
    this.frame.src = src
  }

  chipOf(target) {
    const chip = target?.closest?.("[data-event-calendar-popover-src]")
    return chip && this.root.contains(chip) ? chip : null
  }
}
