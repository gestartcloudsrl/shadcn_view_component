import { Controller } from "@hotwired/stimulus"

// Two pieces of behaviour in an otherwise markup-only family.
//
// Clicking an addon focuses the group's control, so the whole bordered box
// behaves like the input it wraps. A click that landed on a button is left
// alone — the button is what the user meant.
//
// And the group's focus ring: `data-control-focus-visible` is on the group
// while its control (`[data-slot=input-group-control]`) has a visible focus,
// which is what upstream asks with
// `has-[[data-slot=input-group-control]:focus-visible]`. Written here rather
// than asked of `:has()` because a state inside `:has()` restyles the host's
// whole page on every element that comes or goes
// (`Shadcn::InputGroup::Component`). An addon's button taking the focus leaves
// the ring off, as upstream's does.
//
// The controller sits on the group rather than on the addon, so `this.element`
// is the group and the lookup matches upstream's
// `currentTarget.parentElement.querySelector("input")`.
export default class extends Controller {
  connect() {
    this.track = () => this.markFocus()
    this.element.addEventListener("focusin", this.track)
    this.element.addEventListener("focusout", this.track)
    this.markFocus()
  }

  disconnect() {
    this.element.removeEventListener("focusin", this.track)
    this.element.removeEventListener("focusout", this.track)
    this.element.removeAttribute("data-control-focus-visible")
  }

  focusControl(event) {
    if (event.target.closest("button")) return

    this.element.querySelector("input")?.focus()
  }

  // On `focusout` the leaving element is no longer the active one, so the
  // same question answers both events.
  markFocus() {
    const control = this.element.querySelector("[data-slot=input-group-control]:focus-visible")
    this.element.toggleAttribute("data-control-focus-visible", control !== null)
  }
}
