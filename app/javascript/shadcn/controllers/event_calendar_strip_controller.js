import { Controller } from "@hotwired/stimulus"

// A face in a day's head, for who or what marks the day. On hover every
// face of the same event in the calendar lights up together (`data-lit`),
// and the CSS stretches each over its day's head in the event's colour: an
// absence of several days reads as one strip across the week. Each face
// keeps its initials where they sat: how far they were from the end of their
// head is read first, for every face, and handed to the CSS as `--strip-end`.
export default class extends Controller {
  light() {
    const faces = [ ...this.faces() ]
    const ends = faces.map(face => {
      const head = face.closest("[data-slot='event-calendar-day-head']")
      return head ? head.getBoundingClientRect().right - face.getBoundingClientRect().right : 0
    })
    faces.forEach((face, index) => {
      face.style.setProperty("--strip-end", `${ends[index]}px`)
      face.setAttribute("data-lit", "")
    })
  }

  dim() {
    this.faces().forEach(face => {
      face.removeAttribute("data-lit")
      face.style.removeProperty("--strip-end")
    })
  }

  disconnect() { this.dim() }

  faces() {
    const key = CSS.escape(this.element.dataset.strip || "")
    const root = this.element.closest("[data-controller~='shadcn--event-calendar']") || document
    return root.querySelectorAll(`[data-slot="event-calendar-day-face"][data-strip="${key}"]`)
  }
}
