import { Controller } from "@hotwired/stimulus"
import { uniqueId } from "shadcn/id"
import { FloatingLayer } from "shadcn/floating"

// `Assignee::Crew`: a row of faces that behaves the same wherever it is.
//
// The name. A face held under the mouse for `delay` ms grows to say the
// person's name: a copy of the face, over the row, in a layer of its own, so
// the row does not move. The name is the longest form that fits the window:
// "Francesca Rossi", "Francesca R.", "Francesca". It starts at the face's left
// edge while it fits in the face's box (`bounds`, a selector: a calendar's
// chip); else it ends at the box's right edge; else, wider than the box, it is
// centred on it, so what spills onto the boxes either side is as little as it
// can be. Only a mouse hovers: a touch or a pen leaves the faces as they are.
// The copy takes no pointer events, so a press goes to whatever is under it;
// it closes when the mouse leaves the face, on a press, and on a scroll. Once
// a face has opened, the next one along the row opens at once, as a group of
// Tooltips does: moving along the row is reading it.
//
// The split (`fit`). The server draws `cap` faces and "+n", which is what a
// page without this controller keeps. With `fit`, it measures the row's
// parent (a chip's foot) and moves the split whenever the parent changes
// width: a wide chip shows everyone, a compact one at 105px two and "+2". The
// "+n" Tooltip names the whole crew whatever the split, so only the count and
// its label move; it is on the "+n" alone, so hiding the "+n" puts it away.
//
// A clock in the parent sits in a room that hides it when it does not fit, so
// the room the faces may take is the parent less the other children, never
// less the clock.
//
// A month draws hundreds of crews, and the first version froze the page on
// one: each read the layout right after the one before had written it, so
// every crew forced a layout of the whole page, and it showed its hidden faces
// to measure them, which forced two more. Now every crew waiting for a fit is
// measured in one pass and written in a second, once per frame; a hidden face
// is taken to be as wide as it was last seen, or the widest shown one of its
// kind, with an icon or without; a crew whose width has not
// changed is not refitted, and one whose split has not changed is not
// written, so a fit cannot set off the observer that asked for it. For the
// same reason the window's scroll is listened to only while a name is open.
//
// The shared roll (`roll: :shared`). The "+n" has no Tooltip of its own: the
// host drew one `Assignee::Crew::Roll` for all its crews. Hovering a "+n"
// fills it from this crew's faces, pending first, and anchors it there; one
// layer at a time, moved from a "+n" to the next.

const observed = new WeakMap()
const pending = new Set()
let observer
let frame = null

function schedule(controller) {
  pending.add(controller)
  frame ??= requestAnimationFrame(flush)
}

function flush() {
  frame = null
  const jobs = [ ...pending ]
  pending.clear()
  const fits = jobs.map(job => job.measure())
  jobs.forEach((job, index) => job.apply(fits[index]))
}

function watch(foot, controller) {
  observer ||= new ResizeObserver(entries => {
    for (const entry of entries) {
      const controller = observed.get(entry.target)
      if (!controller) continue

      const width = entry.contentRect.width
      if (Math.abs(width - controller.width) < 1) continue
      controller.width = width
      schedule(controller)
    }
  })
  observed.set(foot, controller)
  observer.observe(foot)
}

function unwatch(foot) {
  observed.delete(foot)
  observer?.unobserve(foot)
}

// The "+n" changes in the text node it already has. `textContent =` swaps the
// node for a new one, and with any `:has(…) *` rule in the host's stylesheet
// — shadcn's own groups have a dozen — Chrome answers a swapped text node by
// restyling the whole document: 30ms a crew on a month of ten thousand
// elements, measured in a trace of Gestart's dashboard (2026-12-21).
function writeText(element, text) {
  const node = element.firstChild
  if (node?.nodeType === Node.TEXT_NODE && !node.nextSibling) node.data = text
  else element.textContent = text
}

// "+n" in the chip's 9px bold, when there is none drawn yet to measure.
const MORE_WIDTH = 14
const DURATION = 180
const EASING = "cubic-bezier(0.22, 1, 0.36, 1)"
const SKIP_DELAY = 300
const EDGE = 8
const FACE = "[data-reveal-name]"
// The layer lives in `body`, away from the row's own rules: the copy keeps
// the look the face was drawn with.
const DRAWN = [ "backgroundColor", "color", "fontFamily", "fontSize", "fontWeight", "letterSpacing", "lineHeight" ]
// Tailwind's `shadow-md`, written out: the layer is built here, where no
// class is scanned. It lifts the name off the row, so it does not read as one
// more face in it.
const SHADOW = "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)"
// The name is set 2px larger than the initials, in a layer 2px taller each
// side: at the face's own 10px it was too small to read at a glance.
const GROW = 2
const LIFT = 2


const SHARED_MORE = "[data-slot=assignee-crew-more-trigger]"
const ROLL_STATUSES = [ "pending", "done", "" ]
let roll = null

function openRoll(trigger, people) {
  const host = document.querySelector("[data-slot=assignee-crew-shared-roll]")
  const content = host?.querySelector("[data-slot=tooltip-content]")
  if (!content) return

  if (roll?.trigger === trigger) return roll.layer.show()
  closeRoll(null, { now: true })

  fillRoll(content, host.querySelector("template").content, people)
  content.id ||= uniqueId("shadcn-tooltip")
  const layer = new FloatingLayer({
    trigger,
    content,
    prefix: "tooltip",
    side: "top",
    align: "center",
    onOpen: () => trigger.setAttribute("aria-describedby", content.id),
    onClose: () => trigger.removeAttribute("aria-describedby")
  })
  roll = { trigger, layer }
  layer.show()
}

function closeRoll(trigger, { now = false } = {}) {
  if (!roll || (trigger && roll.trigger !== trigger)) return

  if (now) {
    roll.layer.destroy()
    roll = null
  } else {
    roll.layer.hide()
  }
}

function fillRoll(content, prototypes, people) {
  const groups = ROLL_STATUSES.flatMap(status => {
    const names = people.filter(person => person.status === status).map(person => person.name)
    const prototype = prototypes.querySelector(`[data-roll-status="${status}"]`)
    if (names.length === 0 || !prototype) return []

    const group = prototype.cloneNode(true)
    const row = group.querySelector("[data-roll-row]")
    row.remove()
    names.forEach(name => {
      const line = row.cloneNode(true)
      line.querySelector("[data-roll-name]").textContent = name
      group.append(line)
    })
    return [ group ]
  })
  content.querySelector("[data-slot=assignee-crew-roll]").replaceChildren(...groups)
}

export default class extends Controller {
  static targets = [ "face", "more", "count" ]
  static values = { fit: Boolean, delay: { type: Number, default: 350 }, bounds: String }

  connect() {
    this.reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.opened = null
    this.closedAt = 0
    this.enter = this.enter.bind(this)
    this.leave = this.leave.bind(this)
    this.close = this.close.bind(this)
    this.element.addEventListener("pointerover", this.enter)
    this.element.addEventListener("pointerout", this.leave)
    this.element.addEventListener("pointerdown", this.close)

    this.width = -1
    this.shown = this.faceTargets.filter(face => !face.hidden).length
    this.foot = this.element.parentElement
    if (!this.fitValue || !this.foot || this.faceTargets.length === 0) return

    watch(this.foot, this)
  }

  disconnect() {
    if (roll && this.element.contains(roll.trigger)) closeRoll(roll.trigger, { now: true })
    this.element.removeEventListener("pointerover", this.enter)
    this.element.removeEventListener("pointerout", this.leave)
    this.element.removeEventListener("pointerdown", this.close)
    clearTimeout(this.timer)
    this.drop()
    pending.delete(this)
    if (this.foot) unwatch(this.foot)
  }

  // ---- the split ----------------------------------------------------------

  // Reads only: no write may come between two chips' measures.
  measure() {
    const foot = this.foot
    if (!foot?.isConnected) return null

    const style = getComputedStyle(foot)
    // No box: the mini density dissolves the foot and hides the people.
    if (style.display === "contents" || foot.clientWidth === 0) return null

    const footGap = parseFloat(style.columnGap) || 0
    const inner = foot.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)
    const others = [ ...foot.children ].filter(child => child !== this.element)
    const taken = others
      .filter(child => child.dataset.slot !== "event-calendar-day-clock")
      .reduce((sum, child) => sum + child.getBoundingClientRect().width, 0)
    const room = inner - taken - footGap * others.length

    // Each shown face's own width, kept: a face with an icon is twice as
    // wide as one without, and taking every face to be the widest left a
    // compact chip with no face at all.
    this.widths ||= new WeakMap()
    for (const item of this.faceTargets) {
      if (!item.hidden) this.widths.set(item, item.getBoundingClientRect().width)
    }
    const visible = this.faceTargets.filter(item => !item.hidden)
    const widest = (items) => Math.max(0, ...items.map(item => this.widths.get(item)))
    const face = visible.length ? widest(visible) : this.faceWidth || 0
    // A face never seen is taken to be as wide as the widest seen of its own
    // kind, with an icon or without: one icon in the crew must not make every
    // hidden face as wide as itself. Whether a face has an icon reads off the
    // markup, which a hidden face has too.
    this.kinds = {
      icon: widest(visible.filter(item => this.iconed(item))) || face,
      plain: widest(visible.filter(item => !this.iconed(item))) || face
    }
    const more = this.hasMoreTarget && !this.moreTarget.hidden
      ? this.moreTarget.getBoundingClientRect().width
      : MORE_WIDTH
    const gap = parseFloat(getComputedStyle(this.element).columnGap) || 0

    return { room, face, more: Math.max(more, MORE_WIDTH), gap }
  }

  apply(fit) {
    if (!fit || fit.face === 0) return
    this.faceWidth = fit.face

    const total = this.faceTargets.length
    let shown = total
    while (shown > 0 && this.need(fit, shown, total) > fit.room) shown--
    if (shown !== this.shown) this.show(shown)
  }

  // What the first `shown` faces and the "+n" for the rest would take: each
  // face as wide as it was last seen, one never seen as wide as the widest.
  need({ face, more, gap }, shown, total) {
    const items = shown + (shown < total ? 1 : 0)
    const guess = (item) => this.kinds?.[this.iconed(item) ? "icon" : "plain"] || face
    const faces = this.faceTargets.slice(0, shown).reduce((sum, item) => sum + (this.widths.get(item) ?? guess(item)), 0)
    return faces + (shown < total ? more : 0) + gap * Math.max(items - 1, 0)
  }

  iconed(item) {
    return !!item.querySelector("[data-slot='avatar-fallback'] svg")
  }

  show(shown) {
    this.shown = shown
    const rest = this.faceTargets.length - shown
    this.faceTargets.forEach((face, index) => { face.hidden = index >= shown })
    if (!this.hasMoreTarget) return

    this.moreTarget.hidden = rest === 0
    if (rest === 0) closeRoll(this.moreTarget, { now: true })
    writeText(this.countTarget, `+${rest}`)
    this.countTarget.setAttribute("aria-label",
                                  this.faceTargets.slice(shown).map(face => face.dataset.label).join(", "))
  }

  // Who is on the crew, in the order the server drew them, hidden faces too.
  people() {
    return this.faceTargets.map(item => ({
      name: item.dataset.revealName,
      status: item.querySelector("[data-assignee]")?.dataset.status || ""
    }))
  }

  // ---- the name -----------------------------------------------------------

  enter(event) {
    const more = event.target.closest(SHARED_MORE)
    if (more) {
      if (!more.contains(event.relatedTarget)) openRoll(more, this.people())
      return
    }
    if (event.pointerType !== "mouse") return

    const item = event.target.closest(FACE)
    if (!item || item === this.opened || item.contains(event.relatedTarget)) return

    clearTimeout(this.timer)
    const now = this.opened || performance.now() - this.closedAt < SKIP_DELAY
    if (this.opened) this.close()
    if (now) this.open(item)
    else this.timer = setTimeout(() => this.open(item), this.delayValue)
  }

  leave(event) {
    const more = event.target.closest(SHARED_MORE)
    if (more) {
      if (!more.contains(event.relatedTarget)) closeRoll(more)
      return
    }
    const item = event.target.closest(FACE)
    if (!item || item.contains(event.relatedTarget)) return

    clearTimeout(this.timer)
    if (item === this.opened) this.close()
  }

  open(item) {
    const face = item.querySelector("[data-slot='avatar']")
    if (!face || !item.isConnected) return

    const rect = face.getBoundingClientRect()
    if (rect.width === 0) return

    this.opened = item
    const layer = document.createElement("div")
    layer.setAttribute("data-slot", "assignee-reveal-layer")
    layer.setAttribute("aria-hidden", "true")
    // A face's tint may be see-through: the layer under it is the page's
    // background, or the row would show through the name. It stands a little
    // taller than the face, centred on it, for the larger type.
    const radius = getComputedStyle(face).borderRadius
    const height = rect.height + 2 * LIFT
    layer.style.cssText = `position:fixed;z-index:50;top:${rect.top - LIFT}px;height:${height}px;display:flex;` +
      `pointer-events:none;background:var(--background);border-radius:${radius};box-shadow:${SHADOW}`

    const copy = face.cloneNode(true)
    copy.removeAttribute("aria-label")
    copy.style.setProperty("--assignee-justify", "flex-start")
    copy.style.height = `${height}px`
    const fallback = this.fallback(face)
    const drawn = getComputedStyle(fallback)
    Object.assign(this.fallback(copy).style,
                  Object.fromEntries(DRAWN.map(property => [ property, drawn[property] ])),
                  { whiteSpace: "nowrap", lineHeight: "1", fontSize: `${parseFloat(drawn.fontSize) + GROW}px`,
                    paddingInline: `${parseFloat(drawn.paddingLeft) + GROW}px` })
    layer.append(copy)
    document.body.append(layer)

    const room = window.innerWidth - 2 * EDGE
    const forms = this.forms(item.dataset.revealName)
    const form = forms.find(name => {
      this.label(copy, name)
      return copy.offsetWidth <= room
    }) || forms[forms.length - 1]
    this.label(copy, form)
    const to = copy.offsetWidth
    const left = this.place(item, rect, to)
    layer.style.left = `${left}px`

    this.layer = layer
    window.addEventListener("scroll", this.close, true)
    this.from = { left: rect.left, width: rect.width }
    this.animate(layer, copy, this.from, { left, width: to })
  }

  // Where the name starts. From the face's own left edge while it fits in
  // the face's box (`bounds`, a chip in a calendar); else ending at the
  // box's right edge; else, wider than the box, centred on it, so what spills
  // onto the boxes either side is as little as it can be. Never off the
  // window.
  place(item, rect, width) {
    const bounds = this.hasBoundsValue ? item.closest(this.boundsValue) : null
    const box = bounds?.getBoundingClientRect() ||
      { left: EDGE, right: window.innerWidth - EDGE, width: window.innerWidth - 2 * EDGE }
    let left = rect.left
    if (left + width > box.right) left = box.right - width
    if (left < box.left) left = box.left + (box.width - width) / 2
    return Math.min(Math.max(left, EDGE), window.innerWidth - EDGE - width)
  }

  close() {
    clearTimeout(this.timer)
    const item = this.opened
    if (!item) return

    this.opened = null
    this.closedAt = performance.now()
    window.removeEventListener("scroll", this.close, true)
    const layer = this.layer
    this.layer = null
    if (!layer) return

    const copy = layer.firstElementChild
    const open = { left: parseFloat(layer.style.left), width: copy.offsetWidth }
    this.animate(layer, copy, open, this.from, { duration: DURATION * 0.8, fill: "forwards" })
      .then(() => layer.remove())
  }

  // The copy's width and the layer's left move together, so the name grows
  // out of the face wherever it ends up.
  animate(layer, copy, from, to, options = {}) {
    if (this.reduced || (from.left === to.left && from.width === to.width)) return Promise.resolve()

    const timing = { duration: DURATION, easing: EASING, ...options }
    return Promise.all([
      layer.animate([ { left: `${from.left}px` }, { left: `${to.left}px` } ], timing).finished,
      copy.animate([ { width: `${from.width}px` }, { width: `${to.width}px` } ], timing).finished
    ]).catch(() => {})
  }

  // The full name, then the given name and the family name's initial, then
  // the given name alone.
  forms(name) {
    const full = (name || "").trim()
    const given = full.split(/\s+/)[0] || ""
    const family = full.slice(given.length).trim()
    return [ full, family ? `${given} ${family[0]}.` : null, given ]
      .filter((form, index, all) => form && all.indexOf(form) === index)
  }

  fallback(face) {
    return face.querySelector("[data-slot='avatar-fallback']") || face
  }

  // The fallback's last text node: an icon before the initials stays.
  label(face, text) {
    const fallback = this.fallback(face)
    const node = [ ...fallback.childNodes ].reverse().find(child => child.nodeType === Node.TEXT_NODE)
    if (node) node.textContent = text
    else fallback.append(text)
  }

  // At once, with no motion: the crew is leaving the page.
  drop() {
    window.removeEventListener("scroll", this.close, true)
    this.layer?.remove()
    this.layer = null
    this.opened = null
  }
}
