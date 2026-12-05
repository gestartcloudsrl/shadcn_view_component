import { Controller } from "@hotwired/stimulus"

// The faces at the far end of an event chip's foot: as many as the foot has
// room for, then "+n" for the rest, with the whole crew in its Tooltip.
//
// The server draws three and "+n" (`CHIP_PEOPLE_CAP`), which is what a page
// without this controller keeps. Connected, it measures the foot and moves
// the split whenever the foot changes width: a wide extended chip shows
// everyone, a compact one at 105px two and "+2". The "+n" Tooltip names the
// whole crew whatever the split, so only the count and its label move.
//
// The people come before the clock: the clock sits in a room that hides it
// when it does not fit (`CLOCK_CLASS`), so the room the faces may take is the
// foot less the marks and the span, never less the clock.
//
// A month draws hundreds of chips, and the first version froze the page on
// one: each chip read the layout right after the one before had written it,
// so every chip forced a layout of the whole page, and it showed its hidden
// faces to measure them, which forced two more. Now every chip waiting for a
// fit is measured in one pass and written in a second, once per frame; a
// hidden face is taken to be as wide as the widest shown one; a chip whose
// width has not changed is not refitted, and one whose split has not changed
// is not written, so a fit cannot set off the observer that asked for it.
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

// "+n" in the chip's 9px bold, when there is none drawn yet to measure.
const MORE_WIDTH = 14

export default class extends Controller {
  static targets = [ "face", "more", "count", "trigger" ]

  connect() {
    this.width = -1
    this.shown = this.faceTargets.filter(face => !face.hidden).length
    this.foot = this.element.parentElement
    if (!this.foot || this.faceTargets.length === 0) return

    this.toggleTooltip(this.shown < this.faceTargets.length)
    watch(this.foot, this)
  }

  disconnect() {
    pending.delete(this)
    if (this.foot) unwatch(this.foot)
  }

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

    const visible = this.faceTargets.filter(face => !face.hidden).map(face => face.getBoundingClientRect().width)
    const face = visible.length ? Math.max(...visible) : this.faceWidth || 0
    const more = this.hasMoreTarget && !this.moreTarget.hidden
      ? this.moreTarget.getBoundingClientRect().width
      : MORE_WIDTH
    const row = this.hasTriggerTarget ? this.triggerTarget : this.element
    const gap = parseFloat(getComputedStyle(row).columnGap) || 0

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

  // What the first `shown` faces and the "+n" for the rest would take.
  need({ face, more, gap }, shown, total) {
    const items = shown + (shown < total ? 1 : 0)
    return face * shown + (shown < total ? more : 0) + gap * Math.max(items - 1, 0)
  }

  show(shown) {
    this.shown = shown
    const rest = this.faceTargets.length - shown
    this.faceTargets.forEach((face, index) => { face.hidden = index >= shown })
    if (!this.hasMoreTarget) return

    this.moreTarget.hidden = rest === 0
    this.toggleTooltip(rest > 0)
    this.countTarget.textContent = `+${rest}`
    this.countTarget.setAttribute("aria-label",
                                  this.faceTargets.slice(shown).map(face => face.dataset.label).join(", "))
  }

  // The row opens the Tooltip only while someone is left out of it. Its
  // actions are parked in `data-hover-action` while nobody is, and Stimulus
  // follows `data-action` as it changes.
  toggleTooltip(open) {
    if (!this.hasTriggerTarget) return

    const trigger = this.triggerTarget
    if (open && trigger.dataset.hoverAction) {
      trigger.dataset.action = trigger.dataset.hoverAction
      delete trigger.dataset.hoverAction
    } else if (!open && !trigger.dataset.hoverAction) {
      trigger.dataset.hoverAction = trigger.dataset.action
      trigger.dataset.action = ""
    }
  }
}
