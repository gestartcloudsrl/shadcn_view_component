import { Controller } from "@hotwired/stimulus"
import { uniqueId } from "shadcn/id"
import { FloatingLayer } from "shadcn/floating"

// A day's "+n" in the head of an `EventCalendar`, and the roll it opens: who
// marks the day, grouped by reason.
//
//   <span data-controller="shadcn--event-calendar-head-roll"
//         data-action="mouseenter->shadcn--event-calendar-head-roll#show
//                      mouseleave->shadcn--event-calendar-head-roll#hide">
//
// The count has no Tooltip of its own. The day draws its roll once, in a
// `<template>` beside its faces, for the normal count and the folded one; the
// calendar draws one Tooltip content for every day (`shared_head_roll`). On
// hover the trigger copies its day's template into that content, then shows
// it, so the content is filled before it is measured. One layer at a time: the
// next count destroys the previous layer at once, and the content is refilled
// only when it holds another day's roll or none (a Turbo morph replaces it
// with the server's empty one), so moving along a day's two counts writes
// nothing.
//
// The copy holds spans only: no id, controller, `data-slot`, `role` or
// `aria-expanded`, the attributes the host's `:has()` rules look for, so
// filling it never makes the page restyle itself.
//
// The host is looked up on every show and kept nowhere: a Turbo frame that
// redraws the calendar detaches the one this controller first saw.
const HOST = "[data-controller~='shadcn--event-calendar']"
const CONTENT = ":scope > [data-slot=event-calendar-day-faces-shared-roll] [data-slot=tooltip-content]"
const ROLL = "[data-slot=event-calendar-day-faces-roll]"
const FACES = "[data-slot=event-calendar-day-faces]"

// Which template filled a content: the content is the shared one, so this is
// what says whether it already holds the roll about to be shown. A morph
// replaces the content, so the entry goes with it and the refill follows.
const filled = new WeakMap()
let current = null

function release() {
  if (!current) return

  current.layer.destroy()
  current = null
}

function fill(content, template) {
  content.id ||= uniqueId("shadcn-tooltip")
  const roll = content.querySelector(ROLL)
  if (filled.get(content) === template && roll.firstElementChild) return

  roll.replaceChildren(template.content.cloneNode(true))
  filled.set(content, template)
}

function open(trigger) {
  const host = trigger.closest(HOST)
  const content = host?.querySelector(CONTENT)
  const template = trigger.closest(FACES)?.querySelector(":scope > template")

  if (current?.trigger === trigger && current.content === content && trigger.isConnected && template) {
    fill(content, template)
    return current.layer.show()
  }
  release()
  if (!content || !template) return

  fill(content, template)
  const layer = new FloatingLayer({
    trigger,
    content,
    prefix: "tooltip",
    side: "top",
    align: "center",
    onOpen: () => trigger.setAttribute("aria-describedby", content.id),
    onClose: () => trigger.removeAttribute("aria-describedby")
  })
  current = { trigger, content, layer }
  layer.show()
}

export default class extends Controller {
  show() {
    open(this.element)
  }

  hide() {
    if (current?.trigger === this.element) current.layer.hide()
  }

  disconnect() {
    if (current?.trigger === this.element) release()
  }
}
