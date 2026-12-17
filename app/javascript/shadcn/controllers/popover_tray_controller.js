import { Controller } from "@hotwired/stimulus"
import { pushLayer, removeLayer } from "shadcn/dismiss"
import { focusFirst } from "shadcn/focus"

// A popover's drawer (`Shadcn::Popover::Tray`): the panel lives in a pocket
// under the popover and slides out from beneath its edge, on the side where
// the window has room.
//
// The panel is moved on connect to the end of the popover's content, out of
// any scroller in its body, and put back on disconnect: when the popover
// loads another event its frame is replaced and this controller with it, and
// the panel would otherwise stay behind in the content. Being outside the
// controller's element, its two closes are listened to here, not routed by
// `data-action`.
const GAP = 8

export default class extends Controller {
  static targets = [ "trigger", "panel" ]
  static values = { side: { type: String, default: "auto" } }

  connect() {
    this.trigger = this.triggerTarget
    this.panel = this.panelTarget
    this.host = this.element.closest("[data-slot=popover-content]")

    if (this.host) {
      this.host.append(this.panel)
      // Closing the popover puts the tray back: it opens closed next time.
      this.watch = new MutationObserver(() => {
        if (this.host.dataset.state !== "open") this.close({ restoreFocus: false })
      })
      this.watch.observe(this.host, { attributes: true, attributeFilter: [ "data-state" ] })
    }

    this.onPanelClick = (event) => {
      if (event.target.closest("[data-popover-tray-close]")) this.close()
    }
    this.panel.addEventListener("click", this.onPanelClick)
  }

  disconnect() {
    this.close({ restoreFocus: false })
    this.watch?.disconnect()
    this.panel.removeEventListener("click", this.onPanelClick)
    // Back into the controller's element: when the frame was replaced it
    // leaves with it; when the popover was only moved (its layer takes it on
    // every opening), the next `connect()` finds it there and pockets it again.
    this.element.append(this.panel)
  }

  toggle() {
    if (this.isOpen) this.close()
    else this.open()
  }

  open() {
    if (this.isOpen) return

    // A new side is taken without a transition: the closed position of one
    // side is far from the other's (left of the popover, still pushed as if
    // it were on the right), and animating between them flew the panel in
    // from the edge of the screen. It is laid out before the state changes,
    // so the slide starts from under the popover.
    const side = this.chooseSide()
    if (this.panel.dataset.side !== side) {
      this.panel.style.transition = "none"
      this.panel.dataset.side = side
      this.panel.getBoundingClientRect()
      this.panel.style.removeProperty("transition")
    }
    this.panel.getBoundingClientRect()

    this.isOpen = true
    this.panel.inert = false
    this.panel.dataset.state = "open"
    this.trigger.setAttribute("aria-expanded", "true")
    this.trigger.dataset.state = "open"

    this.layer = pushLayer({
      element: this.panel,
      anchors: [ this.trigger, this.host ].filter(Boolean),
      onDismiss: ({ reason }) => this.close({ restoreFocus: reason === "escape" })
    })
    focusFirst(this.panel)
  }

  close({ restoreFocus = true } = {}) {
    if (!this.isOpen) return

    const hadFocus = this.panel.contains(document.activeElement)
    this.isOpen = false
    this.panel.dataset.state = "closed"
    this.panel.inert = true
    this.trigger.setAttribute("aria-expanded", "false")
    this.trigger.dataset.state = "closed"
    if (this.layer) removeLayer(this.layer)
    this.layer = null
    if (restoreFocus && hadFocus) this.trigger.focus({ preventScroll: true })
  }

  chooseSide() {
    if (this.sideValue === "left" || this.sideValue === "right") return this.sideValue
    if (!this.host) return "right"

    const box = this.host.getBoundingClientRect()
    const need = this.panel.offsetWidth + GAP
    const right = window.innerWidth - box.right
    const left = box.left
    if (right >= need) return "right"
    if (left >= need) return "left"
    return right >= left ? "right" : "left"
  }
}
