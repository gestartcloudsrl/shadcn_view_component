import { Controller } from "@hotwired/stimulus"
import { uniqueId } from "shadcn/id"
import { FloatingLayer } from "shadcn/floating"
import { Typeahead } from "shadcn/typeahead"

// Radix's Select: a `role="combobox"` trigger driving a `role="listbox"` layer.
//
// The chosen item's label is copied into `[data-slot=select-value]` and the
// value is mirrored onto a hidden input so the control submits with the form,
// exactly like Radix's BubbleSelect.
export default class extends Controller {
  // `input` is the hidden field that submits with the form, which is why the
  // search box is `search`.
  static targets = [ "trigger", "content", "item", "value", "input", "search", "list", "empty",
                     "scrollUpButton", "scrollDownButton", "viewport" ]
  static values = {
    open: Boolean,
    value: String,
    placeholder: String,
    side: { type: String, default: "bottom" },
    align: { type: String, default: "center" },
    sideOffset: { type: Number, default: 4 },
    searchable: Boolean
  }

  connect() {
    if (!this.hasContentTarget || !this.hasTriggerTarget) return

    this.typeahead = new Typeahead()

    // The server already writes the content `hidden` and the trigger's
    // `data-state="closed"`; writing the same value again is still a mutation
    // for every observer and `:has()` rule on the page, so each is skipped
    // when the DOM already holds it.
    if (!this.contentTarget.hidden) this.contentTarget.hidden = true
    this.contentTarget.id ||= uniqueId("shadcn-select")

    // The id is generated here, so the server has nothing to point this at;
    // only a reconnect finds it already pointing there.
    this.setAttributeOnce(this.triggerTarget, "aria-controls", this.contentTarget.id)
    if (this.triggerTarget.dataset.state !== "closed") this.triggerTarget.dataset.state = "closed"

    if (this.searchableValue && this.hasSearchTarget && this.hasListTarget) {
      this.listTarget.id ||= uniqueId("shadcn-select-list")
      this.setAttributeOnce(this.searchTarget, "aria-controls", this.listTarget.id)
    }

    this.layer = new FloatingLayer({
      trigger: this.triggerTarget,
      content: this.contentTarget,
      prefix: "select",
      side: this.sideValue,
      align: this.alignValue,
      sideOffset: this.sideOffsetValue,
      matchAnchorWidth: true,
      onOpen: () => {
        this.triggerTarget.setAttribute("aria-expanded", "true")
        // Radix resets here rather than on close (vendor/radix/ui/select.tsx:331-336),
        // so characters typed before this panel was last dismissed cannot join
        // the next search.
        this.typeahead.reset()
        // Focus goes to the search field, not the popover: a searchable select
        // is typed into the moment it opens.
        if (this.searchableValue && this.hasSearchTarget) {
          this.searchTarget.focus({ preventScroll: true })
        } else {
          this.contentTarget.focus({ preventScroll: true })
        }
        this.highlight(this.selectedItem || this.enabledItems[0])
        this.syncScrollButtons()
      },
      onClose: () => {
        this.triggerTarget.setAttribute("aria-expanded", "false")
        this.clearHighlight()
        // Clearing through `search()` rather than by hand keeps one definition
        // of what the list looks like for a given query — the empty state and
        // the list's own `hidden` included.
        if (this.searchableValue && this.hasSearchTarget) {
          this.searchTarget.value = ""
          this.search()
        }
        this.triggerTarget.focus({ preventScroll: true })
      }
    })

    this.render()
    if (this.openValue) this.layer.show()
  }

  disconnect() {
    this.stopAutoScroll()
    if (this.layer) this.layer.destroy()
  }

  toggle() {
    this.layer.toggle()
  }

  triggerKeydown(event) {
    if (![ "ArrowDown", "ArrowUp", "Enter", " " ].includes(event.key)) return

    event.preventDefault()
    this.layer.show()
  }

  contentKeydown(event) {
    const items = this.enabledItems
    const current = items.indexOf(this.highlighted)

    switch (event.key) {
      // Clamp rather than wrap: Radix's own keydown handler slices the
      // candidate list from the current index and never wraps it back around
      // (vendor/radix/ui/select.tsx:904's
      // `candidateNodes = candidateNodes.slice(currentIndex + 1)`).
      case "ArrowDown":
        event.preventDefault()
        this.highlight(items[Math.min(current + 1, items.length - 1)])
        return
      // Radix reverses the candidates for ArrowUp before slicing
      // (vendor/radix/ui/select.tsx:898-904), so an index of -1 slices nothing
      // off the reversed list and focus enters at the end. `onOpen` always
      // highlights, which leaves one way to be here with items to move
      // through: a selected item that is *disabled*, which is what
      // `selectedItem` finds and what `enabledItems` leaves out.
      case "ArrowUp":
        event.preventDefault()
        this.highlight(current === -1 ? items[items.length - 1] : items[Math.max(current - 1, 0)])
        return
      // Home and End move the caret when a search field has focus. Jumping the
      // highlight instead would make the field uneditable at either end.
      case "Home":
        if (this.searchableValue) return
        event.preventDefault()
        this.highlight(items[0])
        return
      case "End":
        if (this.searchableValue) return
        event.preventDefault()
        this.highlight(items[items.length - 1])
        return
      case "Enter":
      case " ":
        // A space is a character while the search field has focus; Enter still
        // chooses. Without this, typing a space picks an option and closes.
        if (event.key === " " && this.searchableValue) return
        if (!this.highlighted) return
        event.preventDefault()
        this.highlighted.click()
        return
      case "Tab":
        event.preventDefault()
        return
    }

    // The search field owns the characters when there is one; running the
    // typeahead too would accumulate a second, invisible query alongside it.
    if (!this.searchableValue && event.key.length === 1 && !event.metaKey && !event.ctrlKey) {
      const match = this.typeahead.search(event.key, this.enabledItems, this.highlighted)
      if (match) this.highlight(match)
    }
  }

  // shadcn's aria variant filters on substring rather than prefix — "err"
  // reaches Blueberry — and drops non-matching options from the DOM. Here they
  // are hidden instead: the options are server-rendered ERB, and one removed
  // cannot be put back.
  search() {
    const query = this.searchTarget.value.trim().toLowerCase()

    this.itemTargets.forEach((item) => {
      item.hidden = query !== "" && !item.textContent.trim().toLowerCase().includes(query)
    })

    // A group goes with its last option, heading and all, and the rules
    // between groups only stand while nothing is typed: otherwise a search
    // leaves headings over nothing and rules stacked on one another.
    this.contentTarget.querySelectorAll("[data-slot='select-group']").forEach((group) => {
      group.hidden = query !== "" && !group.querySelector("[data-slot='select-item']:not([hidden])")
    })
    this.contentTarget.querySelectorAll("[data-slot='select-separator']").forEach((rule) => {
      rule.hidden = query !== ""
    })

    const matches = this.enabledItems
    if (this.hasListTarget) this.listTarget.hidden = matches.length === 0
    if (this.hasEmptyTarget) this.emptyTarget.hidden = matches.length > 0

    this.highlight(matches[0])
  }

  // Radix mounts each button only while the viewport can scroll that way and
  // recomputes on every scroll (vendor/radix/ui/select.tsx:1585, :1630-1634).
  // `Math.ceil` is theirs too: zoomed in, `scrollTop` is not always an integer.
  syncScrollButtons() {
    if (!this.hasScrollUpButtonTarget || !this.hasScrollDownButtonTarget) return

    const box = this.scrollContainer
    const maxScroll = box.scrollHeight - box.clientHeight

    this.scrollUpButtonTarget.hidden = box.scrollTop <= 0
    this.scrollDownButtonTarget.hidden = Math.ceil(box.scrollTop) >= maxScroll
  }

  // Pointer only. Radix starts the same 50ms interval on pointerdown and on
  // pointermove (vendor/radix/ui/select.tsx:1697-1706) — move as well as down,
  // so hovering scrolls without pressing.
  startAutoScroll(event) {
    if (this.autoScrollTimer) return

    const up = event.currentTarget === this.scrollUpButtonTarget
    this.autoScrollTimer = setInterval(() => this.autoScroll(up ? -1 : 1), 50)
  }

  stopAutoScroll() {
    clearInterval(this.autoScrollTimer)
    this.autoScrollTimer = null
  }

  autoScroll(direction) {
    // One item per tick, as Radix does: it steps by the selected item's
    // offsetHeight (vendor/radix/ui/select.tsx:1601, :1647). With nothing
    // selected there is still a list to measure.
    const step = (this.selectedItem || this.itemTargets[0])?.offsetHeight || 0

    this.scrollContainer.scrollTop += direction * step
    this.syncScrollButtons()
  }

  pointerenter(event) {
    this.highlight(event.currentTarget)
  }

  select(event) {
    const item = event.currentTarget
    if (item.dataset.disabled !== undefined) return

    this.valueValue = item.dataset.value || ""
    this.render()
    this.layer.hide()
    this.dispatch("change", { detail: { value: this.valueValue } })

    if (this.hasInputTarget) {
      this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
    }
  }

  // --- helpers -------------------------------------------------------------

  // `!item.hidden` is what keeps the arrows, Home, End and `selectedItem` out
  // of rows the filter has taken away. Nothing hides items unless `searchable`,
  // so the plain select is unaffected.
  // The viewport scrolls, as Radix's does (vendor/radix/ui/select.tsx:1247) —
  // which is what keeps the scroll buttons pinned outside it. A searchable
  // panel moves the scrolling one level further in, onto the list, so the
  // search field stays put while the options move.
  get scrollContainer() {
    if (this.searchableValue && this.hasListTarget) return this.listTarget

    return this.hasViewportTarget ? this.viewportTarget : this.contentTarget
  }

  get enabledItems() {
    return this.itemTargets.filter((item) => item.dataset.disabled === undefined && !item.hidden)
  }

  get selectedItem() {
    return this.itemTargets.find((item) => (item.dataset.value || "") === this.valueValue) || null
  }

  get highlighted() {
    return this.itemTargets.find((item) => item.dataset.highlighted !== undefined) || null
  }

  highlight(item) {
    this.clearHighlight()
    if (!item) return

    item.dataset.highlighted = ""

    // Moving DOM focus would take it out of the search field and typing would
    // stop, so a searchable select points at the item instead of focusing it.
    if (this.searchableValue) {
      // Assigned here rather than in `connect`, which only ever saw the items
      // the server rendered. Anything added afterwards — a dependent select
      // refilling its options when another one changes — arrived without an id,
      // and `aria-activedescendant` then pointed at nothing: the highlight moved
      // on screen and a screen reader followed none of it. Silent, and invisible
      // to anyone not listening.
      //
      // `uniqueId` rather than `crypto.randomUUID()`, which is secure-context
      // only and `undefined` over plain HTTP.
      item.id ||= uniqueId("shadcn-select-item")
      this.searchTarget.setAttribute("aria-activedescendant", item.id)
    } else {
      item.focus({ preventScroll: true })
    }

    item.scrollIntoView({ block: "nearest" })
  }

  clearHighlight() {
    this.itemTargets.forEach((item) => delete item.dataset.highlighted)
    if (this.searchableValue && this.hasSearchTarget) {
      this.searchTarget.removeAttribute("aria-activedescendant")
    }
  }

  // Every write below is skipped when the DOM already holds its value, and the
  // comparison reads the live DOM rather than a remembered state: callers edit
  // the items and `valueValue` behind this controller (a cloned item, a toggle,
  // a morph) and then call `render()`, and a cache would skip exactly the
  // writes they ask for. The server writes the chosen state itself, so on
  // connect this usually changes nothing.
  render() {
    const selected = this.selectedItem

    this.itemTargets.forEach((item) => {
      const isSelected = item === selected
      this.setAttributeOnce(item, "aria-selected", String(isSelected))
      const state = isSelected ? "checked" : "unchecked"
      if (item.dataset.state !== state) item.dataset.state = state

      const indicator = item.querySelector("[data-slot='select-item-indicator'] > *")
      if (indicator && indicator.hidden === isSelected) indicator.hidden = !isSelected
    })

    // The chosen item's text is copied whole, icon included, as Radix's
    // SelectValue shows the ItemText's children: copying only its words left
    // an icon picker's trigger saying a name where the list showed a picture.
    // "Already right" is therefore judged on the whole copy, not on its words.
    if (this.hasValueTarget) {
      const text = selected?.querySelector("[data-slot='select-item-text']")
      if (text) {
        if (!this.sameChildren(this.valueTarget, text)) {
          this.valueTarget.replaceChildren(...text.cloneNode(true).childNodes)
        }
      } else {
        const words = selected ? selected.textContent.trim() : this.placeholderValue
        const nodes = this.valueTarget.childNodes
        const holdsWords = words === ""
          ? nodes.length === 0
          : nodes.length === 1 && nodes[0].nodeType === Node.TEXT_NODE && nodes[0].data === words
        if (!holdsWords) this.valueTarget.textContent = words
      }
    }

    // Presence is what the stylesheet reads: the server writes "true" and this
    // writes "", and both mean the same.
    if (selected) {
      if (this.triggerTarget.hasAttribute("data-placeholder")) delete this.triggerTarget.dataset.placeholder
    } else if (!this.triggerTarget.hasAttribute("data-placeholder")) {
      this.triggerTarget.dataset.placeholder = ""
    }

    if (this.hasInputTarget && this.inputTarget.value !== this.valueValue) {
      this.inputTarget.value = this.valueValue
    }
  }

  sameChildren(target, source) {
    if (target.childNodes.length !== source.childNodes.length) return false

    return [ ...source.childNodes ].every((node, index) => target.childNodes[index].isEqualNode(node))
  }

  setAttributeOnce(element, name, value) {
    if (element.getAttribute(name) !== value) element.setAttribute(name, value)
  }
}
