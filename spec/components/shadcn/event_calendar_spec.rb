# frozen_string_literal: true

require "spec_helper"

# What the rendered month says, as opposed to what it looks like — the looks are
# `snapshot_spec`'s and the behaviour is `spec/system/event_calendar_spec.rb`'s.
# These are the computed values in between: the accessible names, the counts,
# and the two contracts the controller depends on and nothing else would catch.
RSpec.describe Shadcn::EventCalendar::Component do
  subject(:calendar) { described_class.new(month: Date.new(2026, 8, 1), **options) }

  let(:options) { {} }
  # Everything except the `<template>` of prototypes. A browser treats a
  # template's contents as inert and out of the document; Nokogiri parses them
  # as ordinary children, so `slots("event-calendar-event")` would otherwise
  # count the shape the controller clones alongside the bars the month drew.
  let(:painted) do
    Nokogiri::HTML5.fragment(rendered_content.to_s).tap { |doc| doc.css("template").remove }
  end

  around { |example| travel_to(Date.new(2026, 8, 12)) { example.run } }


  def parts(name) = painted.css(%(*[data-slot="#{name}"]))

  # Enough on one day to put the calendar past `DENSE_ABOVE`. Inline rather than
  # a shared fixture: the gallery has no dense preview any more, and a generator
  # nothing renders is a generator nobody maintains.
  def forty_on_one_day
    Array.new(40) do |index|
      { title: "Booking #{index + 1}", starts_at: Time.zone.local(2026, 8, 20, 7 + (index % 12), index) }
    end
  end

  def day(date) = painted.at_css(%(*[data-day="#{date}"]))

  # The same calendar with some options changed, parsed: for an example that
  # compares the one under test with what it is without an option.
  def repainted(**changes)
    Nokogiri::HTML5.fragment(render_inline(described_class.new(**options, **changes)).to_html)
  end

  describe "the day buttons" do
    let(:options) do
      { events: [
        { title: "Standup", starts_at: Time.zone.local(2026, 8, 20, 9) },
        { title: "Lunch", starts_at: Time.zone.local(2026, 8, 20, 12) },
        { title: "Team Sync", starts_at: Time.zone.local(2026, 8, 12, 9) }
      ] }
    end

    before { render_inline(calendar) }

    it "names a day by its date alone when nothing is on it" do
      expect(day("2026-08-21")["aria-label"]).to eq("Friday, August 21, 2026")
    end

    # The name has to contain what the button shows, or a voice-control user
    # saying "click 3" has nothing to match: "August 03" does not contain the
    # "3" on the face. axe 4.14 checks it (`label-content-name-mismatch`).
    # Upstream's day picker says "August 3rd", which does.
    it "writes a single-digit day the way the button shows it" do
      expect(day("2026-08-03")["aria-label"]).to eq("Monday, August 3, 2026")
    end

    it "adds the count to the name when something is" do
      expect(day("2026-08-20")["aria-label"]).to eq("Thursday, August 20, 2026, 2 events")
    end

    # The controller has to pluralise a count the server never saw, so the forms
    # cross rather than the sentence — `Intl.PluralRules` picks on the far side.
    it "reads the singular for one" do
      expect(day("2026-08-12")["aria-label"]).to eq("Wednesday, August 12, 2026, 1 event")
    end

    it "marks today" do
      expect(day("2026-08-12")["aria-current"]).to eq("date")
    end

    it "marks the days that belong to a neighbouring month" do
      expect(day("2026-07-31")["data-outside"]).to eq("true")
    end
  end

  describe "the selected day" do
    it "is today when today is in the month" do
      render_inline(calendar)

      expect(day("2026-08-12")["aria-selected"]).to eq("true")
    end

    context "when the month is not the one today falls in" do
      subject(:calendar) { described_class.new(month: Date.new(2026, 11, 1)) }

      it "is the first of the month" do
        render_inline(calendar)

        expect(day("2026-11-01")["aria-selected"]).to eq("true")
      end
    end

    context "when the caller names one" do
      let(:options) { { selected: Date.new(2026, 8, 25) } }

      it "is the one the caller named" do
        render_inline(calendar)

        expect(day("2026-08-25")["aria-selected"]).to eq("true")
      end
    end
  end

  describe "the agenda" do
    let(:options) do
      { selected: Date.new(2026, 8, 20),
        events: [
          { title: "Conference", starts_at: Date.new(2026, 8, 19), ends_at: Date.new(2026, 8, 21) },
          { title: "Meeting", starts_at: Time.zone.local(2026, 8, 20, 10, 30),
            ends_at: Time.zone.local(2026, 8, 20, 11, 30) },
          { title: "Elsewhere", starts_at: Date.new(2026, 8, 25) }
        ] }
    end

    before { render_inline(calendar) }

    # The row is an `Item`: a content, a title and a description, which is the
    # shape it had already when it was written out by hand.
    it "describes a row with the Item family's own parts", :aggregate_failures do
      expect(parts("item-title").map(&:text)).to eq(%w[Conference Meeting])
      expect(parts("item-description").map(&:text).last).to eq("10:30 AM – 11:30 AM")
      # The colour is still a slot of the calendar's own — a bar now rather than
      # a dot, because a row is two lines and a dot marks one.
      expect(parts("event-calendar-agenda-mark").map { |mark| mark["class"] })
        .to all(include("self-stretch"))
    end

    it "lists the selected day's events and nothing else" do
      expect(parts("item-title").map(&:text)).to eq(%w[Conference Meeting])
    end

    it "reads a timed event as a span of the clock" do
      expect(parts("item-description").map(&:text).last).to eq("10:30 AM – 11:30 AM")
    end

    it "reads a multi-day event as a span of days" do
      expect(parts("item-description").map(&:text).first).to eq("Aug 19 – Aug 21")
    end

    it "hides the empty line" do
      expect(painted.at_css(%(*[data-slot="event-calendar-agenda-empty"]))["hidden"]).to be_present
    end

    context "when nothing is on the selected day" do
      let(:options) { { selected: Date.new(2026, 8, 20) } }

      it "shows the empty line" do
        expect(painted.at_css(%(*[data-slot="event-calendar-agenda-empty"]))["hidden"]).to be_nil
      end
    end
  end

  describe "overflow" do
    let(:options) do
      { max_events: 2,
        events: 4.times.map { |slot| { title: "Slot #{slot}", starts_at: Time.zone.local(2026, 8, 20, 9 + slot) } } }
    end

    before { render_inline(calendar) }

    it "draws only the bars the cell has room for" do
      expect(parts("event-calendar-event").size).to eq(2)
    end

    it "counts the rest on the day they fell off" do
      expect(day("2026-08-20").at_css(%(*[data-slot="event-calendar-day-more"])).text).to eq("+2")
    end

    # The cells grow by a row when a month needs the line, and only then; the
    # controller sets the same attribute when it draws a month of its own.
    it "asks the cells for the extra row" do
      expect(root["data-overflow"]).to eq("true")
    end
  end

  # The second reading, and the one a phone gets at any density: one mark per
  # event rather than a sample and a count.
  describe "the marks" do
    let(:options) do
      { events: [
        { title: "A", starts_at: Time.zone.local(2026, 8, 20, 9), color: :blue },
        { title: "B", starts_at: Time.zone.local(2026, 8, 20, 10), color: :rose },
        { title: "C", starts_at: Time.zone.local(2026, 8, 20, 11), color: :blue }
      ] }
    end

    before { render_inline(calendar) }

    it "draws one per event, not one per lane" do
      expect(day("2026-08-20").css(%(*[data-slot="event-calendar-day-tick"])).size).to eq(3)
    end

    # Grouped by colour rather than by the clock, in the palette's own order, so
    # a cell reads as bands and two cells can be compared. `Component#in_bands`
    # says why the agenda disagrees.
    it "bands them by colour, in the palette's order" do
      colors = day("2026-08-20").css(%(*[data-slot="event-calendar-day-tick"])).map { |tick| tick["data-color"] }

      expect(colors).to eq(%w[blue blue rose])
    end

    it "closes the gap inside a band and not across one", :aggregate_failures do
      ticks = day("2026-08-20").css(%(*[data-slot="event-calendar-day-tick"]))

      expect(ticks.map { |tick| tick["data-run-after"] }).to eq([ "true", nil, nil ])
      expect(ticks.map { |tick| tick["data-run-before"] }).to eq([ nil, "true", nil ])
    end

    it "sizes them against the busiest day in the month" do
      expect(root["style"]).to include("--event-calendar-tick:0.4375rem")
    end

    context "when a day holds more than a cell can name" do
      let(:options) { { events: forty_on_one_day } }

      it "shrinks the marks to what a hundred of them cost" do
        expect(root["style"]).to include("--event-calendar-tick:0.3125rem")
      end

      # A cell either names its events or shows their shape, never half of
      # each — so past `DENSE_ABOVE` the bars and the "+2" go away at every
      # width and the marks are the only reading.
      it "stops naming them at any width", :aggregate_failures do
        expect(root["data-labelled"]).to be_nil
        expect(root["data-overflow"]).to be_nil
      end

      it "still draws every one of them" do
        expect(day("2026-08-20").css(%(*[data-slot="event-calendar-day-tick"])).size).to eq(40)
      end
    end

    # Every host colour is `data-color="host"`, so the colour alone cannot tell
    # two of them apart: the property is half of what a band is.
    context "with two host colours on one day" do
      let(:options) do
        { events: [
          { title: "A", starts_at: Time.zone.local(2026, 8, 20, 9), color: "--chart-4" },
          { title: "B", starts_at: Time.zone.local(2026, 8, 20, 10), color: "--chart-2" },
          { title: "C", starts_at: Time.zone.local(2026, 8, 20, 11), color: "--chart-4" }
        ] }
      end

      it "bands them apart and closes the gap only inside each", :aggregate_failures do
        ticks = day("2026-08-20").css(%(*[data-slot="event-calendar-day-tick"]))

        expect(ticks.map { |tick| tick["style"][/var\((--[^)]+)\)/, 1] }).to eq(%w[--chart-2 --chart-4 --chart-4])
        expect(ticks.map { |tick| tick["data-run-after"] }).to eq([ nil, "true", nil ])
        expect(ticks.map { |tick| tick["data-run-before"] }).to eq([ nil, nil, "true" ])
      end
    end

    context "when every day fits in its lanes" do
      it "keeps naming them from sm up" do
        expect(root["data-labelled"]).to eq("true")
      end
    end
  end

  # `Array(events)` splats a single Hash into its key/value pairs — the trap
  # `Event#wrap_assignees` carries a comment about, in the same family.
  describe "a single event" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1),
                          events: { title: "Solo", starts_at: Date.new(2026, 8, 5) })
    end

    it "is a calendar with one event on it, not a TypeError" do
      render_inline(calendar)

      expect(day("2026-08-05")["aria-label"]).to end_with("1 event")
    end
  end

  # Five defects a review found, each of which renders a plausible page or a
  # 500 rather than anything a golden could catch.
  describe "inputs a host can plausibly hand it" do
    it "falls back to :auto for a reading it does not know", :aggregate_failures do
      expect(described_class.new(reading: :workLoad).reading).to eq(:auto)
      expect(described_class.new(reading: "workload").reading).to eq(:workload)
    end

    # `I18n.l`'s `%p` branch is guarded by `respond_to?(:hour)` and expands to
    # nothing, while `Date#strftime` fills `%-l:%M` from hour zero — so a Date
    # used to format as a confident midnight.
    context "when a time column is really a date column" do
      let(:options) do
        { selected: Date.new(2026, 8, 20),
          events: [ { title: "Task", starts_at: Time.zone.local(2026, 8, 20, 9, 30),
                      ends_at: Date.new(2026, 8, 20) } ] }
      end

      it "says nothing rather than midnight" do
        render_inline(calendar)

        expect(parts("item-description").map(&:text)).to eq([ "9:30 AM" ])
      end
    end

    # `Event.wrap` passes an already-built Event through, so a subclass can
    # carry a colour `COLORS.index` returns nil for.
    it "sorts an unknown colour last instead of raising" do
      exotic = Class.new(Shadcn::EventCalendar::Event) { def color = :teal }

      expect do
        render_inline(described_class.new(month: Date.new(2026, 8, 1), events: [
          exotic.new(title: "a", starts_at: Time.zone.local(2026, 8, 20, 9)),
          Shadcn::EventCalendar::Event.new(title: "b", starts_at: Time.zone.local(2026, 8, 20, 10), color: :blue)
        ]))
      end.not_to raise_error
    end

    # A `<button>` may not contain flow content, and the avatar group used to
    # be a `<div>`.
    it "keeps the workload day cell free of flow content" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload, events: [
        { title: "Job", starts_at: Time.zone.local(2026, 8, 3, 9),
          assignees: [ "Ada Lovelace", "Grace Hopper", "Alan Turing", "Marie Curie" ] }
      ]))

      expect(painted.at_css(%(*[data-day="2026-08-03"])).css("div")).to be_empty
    end
  end

  # The workload reading holds crews and titles the payload does not ship, so
  # the controller cannot redraw it and deliberately does not try. A URL is what
  # makes it navigable — and it serves the other readings too.
  describe "#month_url" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1),
                          month_url: ->(date) { "/calendar/#{date.strftime('%Y-%m')}" })
    end

    before { render_inline(calendar) }

    def nav = painted.css(%(*[data-slot="event-calendar-nav"] a))

    it "makes the nav links to the months either side", :aggregate_failures do
      expect(nav.map { |link| link["href"] })
        .to eq([ "/calendar/2026-07", "/calendar/2026-08", "/calendar/2026-09" ])
    end

    # A link that also preventDefaults is a link that goes nowhere.
    it "leaves the controller's action off them" do
      expect(nav.map { |link| link["data-action"] }.compact).to be_empty
    end

    context "without one" do
      subject(:calendar) { described_class.new(month: Date.new(2026, 8, 1)) }

      it "keeps the nav as buttons the controller drives", :aggregate_failures do
        expect(nav).to be_empty
        expect(painted.css(%(*[data-slot="event-calendar-nav"] button[data-action])).size).to eq(3)
      end
    end
  end

  # The day view, when the server owns it. A link is the whole of what a host
  # needs to open a drawer or swap a frame — no listener, no URL built by hand,
  # and it works before the JavaScript has loaded.
  describe "#day_url with the agenda as a drawer" do
    def links(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20),
                                        day_url: ->(date) { "/day/#{date.iso8601}" },
                                        day_attributes: { data: { action: "mine#go" } }, **options))
      page.all("a[data-slot=event-calendar-day]")
    end

    it "wires link cells to openDay", :aggregate_failures do
      cells = links(agenda: :drawer)

      expect(cells).not_to be_empty
      expect(cells.map { |cell| cell["data-action"] })
        .to all(eq("click->shadcn--event-calendar#openDay mine#go"))
    end

    it "wires none without the drawer" do
      expect(links.map { |cell| cell["data-action"] }).to all(eq("mine#go"))
    end
  end

  describe "title_class:" do
    let(:options) { { title_class: "text-2xl font-black" } }

    before { render_inline(calendar) }

    it "replaces the title's size and weight with the host's", :aggregate_failures do
      classes = parts("event-calendar-title").first["class"].split

      expect(classes).to include("text-2xl", "font-black", "min-w-0")
      expect(classes).not_to include("text-base", "sm:text-lg", "font-semibold")
    end

    # The week and the day wrote their own title, a date range or a date in
    # place of the month, and with it the gem's type: the host's lasted only
    # as far as the month.
    [ { reading: :weekly }, { reading: :weekly, arrangement: :rows },
      { reading: :daily }, { reading: :daily, showing: :rows } ].each do |reading|
      context "with #{reading.values.join(' ')}" do
        let(:options) { { title_class: "text-2xl font-black", selected: Date.new(2026, 8, 5), **reading } }

        it "keeps the host's type", :aggregate_failures do
          classes = parts("event-calendar-title").first["class"].split

          expect(classes).to include("text-2xl", "font-black", "min-w-0")
          expect(classes).not_to include("text-base", "sm:text-lg", "font-semibold")
        end
      end
    end
  end

  describe "density:" do
    let(:options) { { reading: :workload, density: :compact, events: [ { title: "Job", starts_at: Time.zone.local(2026, 8, 20, 9) } ] } }

    before { render_inline(calendar) }

    it "puts the density on the calendar and a three-way switch in the toolbar", :aggregate_failures do
      root = painted.at_css("[data-slot=event-calendar]")
      switch = painted.at_css("[data-slot=event-calendar-nav] [data-slot=event-calendar-density]")
      items = switch.css("[data-slot=toggle-group-item]")

      expect(root["data-density"]).to eq("compact")
      expect(items.map { |item| item["data-value"] }).to eq(%w[mini compact extended])
      expect(items.map { |item| item["aria-checked"] }).to eq(%w[false true false])
      expect(switch.at_css("[data-slot=toggle-group]")["data-action"])
        .to include("shadcn--toggle-group:change->shadcn--event-calendar#density")
    end

    it "draws no switch without it, in rows, nor in a reading whose days do not stack chips", :aggregate_failures do
      plain = repainted(density: nil)
      hours = repainted(reading: :hours)
      rows = repainted(arrangement: :rows)

      expect(plain.at_css("[data-slot=event-calendar-density]")).to be_nil
      expect(plain.at_css("[data-slot=event-calendar]")["data-density"]).to be_nil
      expect(hours.at_css("[data-slot=event-calendar-density]")).to be_nil
      expect(rows.at_css("[data-slot=event-calendar-density]")).to be_nil
      expect(rows.at_css("[data-slot=event-calendar]")["data-density"]).to be_nil
    end
  end

  describe "placement: :head" do
    let(:options) do
      { reading: :workload, counts: true,
        events: [ { title: "Ferie - Carla Bianchi", assignees: [ "Carla Bianchi" ], placement: :head,
                    color: "violet", starts_at: Date.new(2026, 8, 20), ends_at: Date.new(2026, 8, 21) },
                  { title: "Job", starts_at: Time.zone.local(2026, 8, 20, 9) } ] }
    end

    before { render_inline(calendar) }

    it "draws a face in the head of every day it covers, named by its title", :aggregate_failures do
      %w[2026-08-20 2026-08-21].each do |date|
        face = day(date).at_css("[data-slot=event-calendar-day-head] [data-slot=event-calendar-day-face]")

        expect(face.text).to include("CB")
        expect(face["data-color"]).to eq("violet")
        expect(face.to_html).to include("Ferie - Carla Bianchi")
      end
      expect(day("2026-08-22").at_css("[data-slot=event-calendar-day-face]")).to be_nil
    end

    it "draws no chip for it and leaves it out of the day's count", :aggregate_failures do
      chips = day("2026-08-20").css("[data-slot=event-calendar-day-item]")

      expect(chips.map(&:text).join).not_to include("Ferie")
      expect(day("2026-08-20").at_css("[data-slot=event-calendar-day-count]").text).to eq("1")
      expect(day("2026-08-21").at_css("[data-slot=event-calendar-day-count]")).to be_nil
    end

    it "joins the faces of an event of several days into one band, and says its period", :aggregate_failures do
      faces = %w[2026-08-20 2026-08-21].map { |date| day(date).at_css("[data-slot=event-calendar-day-face]") }

      expect(faces.map { |face| face["data-strip"] }.uniq.size).to eq(1)
      expect(faces.first["data-controller"]).to eq("shadcn--event-calendar-strip")
      expect(faces.first.at_css("[data-slot=tooltip-content]").text).to include("Ferie - Carla Bianchi · ")
    end

    context "with an event of one day" do
      let(:options) do
        { reading: :workload,
          events: [ { title: "Ferie - Carla Bianchi", assignees: [ "Carla Bianchi" ], placement: :head,
                      starts_at: Date.new(2026, 8, 20), ends_at: Date.new(2026, 8, 20) } ] }
      end

      it "draws a plain face: no band, no period", :aggregate_failures do
        face = day("2026-08-20").at_css("[data-slot=event-calendar-day-face]")

        expect(face["data-strip"]).to be_nil
        expect(face["data-controller"]).to be_nil
        expect(face.at_css("[data-slot=tooltip-content]").text.strip).to eq("Ferie - Carla Bianchi")
      end
    end
  end

  describe "placement: :head, past three" do
    let(:people) { [ "Anna Rossi", "Bruno Verdi", "Carla Bianchi", "Dario Neri", "Elio Gialli" ] }
    let(:reasons) { [ "Ferie", "Malattia", "Ferie", nil, "Malattia" ] }
    let(:options) do
      { reading: :workload,
        events: people.each_with_index.map do |name, i|
          { title: "Ferie - #{name}", assignees: [ name ], subtitle: reasons[i], placement: :head,
            starts_at: Date.new(2026, 8, 20), ends_at: Date.new(2026, 8, 20) }
        end }
    end

    before { render_inline(calendar) }

    def faces = day("2026-08-20").at_css("[data-slot=event-calendar-day-faces]")

    # `painted` drops templates; the roll lives in one.
    def faces_with_template
      Nokogiri::HTML5.fragment(rendered_content.to_s).at_css("[data-day='2026-08-20'] [data-slot=event-calendar-day-faces]")
    end

    it "draws three faces and a count of the rest in the fourth slot", :aggregate_failures do
      more = faces.at_css("[data-slot=event-calendar-day-faces-more]")

      expect(faces.css("[data-slot=event-calendar-day-face]").size).to eq(3)
      expect(more.text).to eq("+2")
      expect(more["aria-label"]).to eq("Dario Neri, Elio Gialli")
    end

    it "names everyone in the day's one roll template, grouped under each reason", :aggregate_failures do
      whole = faces_with_template
      templates = whole.css("> template")
      groups = templates.first.children.select(&:element?).map { |group| group.element_children.map(&:text) }

      expect(templates.size).to eq(1)
      expect(groups).to eq([ [ "Ferie", "Anna Rossi", "Carla Bianchi" ],
                             [ "Malattia", "Bruno Verdi", "Elio Gialli" ],
                             [ "Dario Neri" ] ])
      expect(whole.css("[data-slot=tooltip-content]").size).to eq(whole.css("[data-slot=tooltip]").size)
      expect(faces.css("[data-slot=event-calendar-day-faces-roll]")).to be_empty
    end

    it "draws the one shared roll, empty and hidden from a reader, after the grid", :aggregate_failures do
      shared = painted.css("[data-slot=event-calendar-day-faces-shared-roll]")
      expect(painted.at_css("[data-slot=event-calendar]").element_children.last).to eq(shared.first)
      roll = shared.first.at_css("[data-slot=tooltip-content] [data-slot=event-calendar-day-faces-roll]")

      expect(shared.size).to eq(1)
      expect(shared.first["style"]).to eq("display:contents")
      expect(roll["aria-hidden"]).to eq("true")
      expect(roll.children).to be_empty
    end

    # The readings a host draws a "+n" in. Whichever draws faces gets one
    # roll, shared by its calendar, and the page is no heavier for a day.
    it "draws one shared roll in each reading that draws faces, and none without a count", :aggregate_failures do
      { auto: {}, workload: {}, weekly: { arrangement: :rows }, hours: {}, daily: { showing: :rows } }.each do |reading, extra|
        doc = repainted(reading:, selected: Date.new(2026, 8, 20), **extra)
        label = "#{reading} #{extra}"

        expect(doc.css("[data-slot=event-calendar-day-faces-shared-roll]").size).to eq(1), label
        expect(doc.css("[data-slot=event-calendar-day-faces-more]").size).to be >= 1, label
        expect(doc.css("[data-slot=event-calendar-day-faces-roll]").size).to eq(1), label
      end

      three = repainted(events: options[:events].first(3))
      expect(three.css("[data-slot=event-calendar-day-faces-shared-roll], [data-slot=event-calendar-day-faces-roll]"))
        .to be_empty
    end

    it "draws no count with three or fewer" do
      three = repainted(events: options[:events].first(3))

      expect(three.at_css("[data-slot=event-calendar-day-faces-more]")).to be_nil
    end
  end

  describe "event_popover:" do
    let(:frame) { { data: { turbo_frame: "dialog-body" } } }
    let(:options) do
      { reading: :workload, selectable: false, event_popover: true,
        events: [ { id: 7, title: "Framed", url: "/jobs/7/preview", attributes: frame,
                    starts_at: Time.zone.local(2026, 8, 20, 9) },
                  { id: 8, title: "Linked", url: "/notes/8", starts_at: Time.zone.local(2026, 8, 21, 9) },
                  { id: 9, title: "Bare", starts_at: Time.zone.local(2026, 8, 22, 9) } ] }
    end

    before { render_inline(calendar) }

    def chip_on(date) = painted.at_css(%([data-day="#{date}"] [data-slot=event-calendar-day-item]))

    it "makes a framed event's chip a button that carries its url and frame", :aggregate_failures do
      chip = chip_on("2026-08-20")

      expect(chip.name).to eq("button")
      expect(chip.text).to include("Framed")
      expect(chip["aria-haspopup"]).to eq("dialog")
      expect(chip["data-event-calendar-popover-src"]).to eq("/jobs/7/preview")
      expect(chip["data-event-calendar-popover-frame"]).to eq("event-calendar-popover-7-2026-08-20")
    end

    it "draws one popover for the calendar, with an empty frame", :aggregate_failures do
      frames = painted.css("turbo-frame[data-slot=event-calendar-popover-frame]")

      expect(frames.size).to eq(1)
      expect(frames.first["src"]).to be_nil
      expect(frames.first.parent["role"]).to eq("dialog")
      expect(frames.first.parent.parent["data-controller"]).to eq("shadcn--event-calendar-popover")
    end

    it "links an event with a url and no frame, and leaves the rest a span", :aggregate_failures do
      expect(chip_on("2026-08-21").name).to eq("a")
      expect(chip_on("2026-08-21")["href"]).to eq("/notes/8")
      expect(chip_on("2026-08-22").name).to eq("span")
    end

    it "draws every chip a span without it, and no popover", :aggregate_failures do
      page = repainted(event_popover: false)

      expect(page.css("[data-slot=event-calendar-day-item]").map(&:name).uniq).to eq([ "span" ])
      expect(page.at_css("[data-controller='shadcn--event-calendar-popover']")).to be_nil
    end
  end

  describe "default_icon:" do
    let(:options) do
      { reading: :workload, default_icon: "check",
        events: [ { title: "Plain", starts_at: Time.zone.local(2026, 8, 20, 9) },
                  { title: "Typed", icon: "paperclip", starts_at: Time.zone.local(2026, 8, 21, 9) } ] }
    end

    before { render_inline(calendar) }

    def kind_on(date)
      item = painted.at_css(%([data-day="#{date}"] [data-slot=event-calendar-day-item]))
      item.element_children.first.element_children.first
    end

    def drawing(name) = Nokogiri::HTML5.fragment(render_inline(Shadcn::Icon::Component.new(name)).to_html).at_css("svg").inner_html

    it "puts the host's icon first on a chip whose event has none", :aggregate_failures do
      kind = kind_on("2026-08-20")

      expect(kind["data-slot"]).to eq("event-calendar-day-kind")
      expect(kind.inner_html).to eq(drawing("check"))
    end

    it "keeps the event's own icon where it has one" do
      expect(kind_on("2026-08-21").inner_html).to eq(drawing("paperclip"))
    end
  end

  describe "weekend:" do
    let(:options) do
      { weekend: :closed, events: [ { title: "Saturday job", starts_at: Time.zone.local(2026, 8, 15, 9) } ] }
    end

    before { render_inline(calendar) }

    it "reads every grid's columns from one property, the weekend's two from its own", :aggregate_failures do
      root = painted.at_css("[data-slot=event-calendar]")

      expect(root["data-weekend"]).to eq("closed")
      expect(root["style"]).to include(
        "--event-calendar-columns:#{([ 'minmax(0,1fr)' ] * 5 + [ 'var(--event-calendar-weekend,minmax(0,1fr))' ] * 2).join(' ')}"
      )
      expect(parts("event-calendar-days").first["class"]).to include("grid-cols-[var(--event-calendar-columns")
    end

    it "marks Saturday and Sunday, in the header and in the month", :aggregate_failures do
      expect(parts("event-calendar-weekday").map { |cell| cell["data-weekend"] }).to eq([ nil ] * 5 + [ "true" ] * 2)
      expect(day("2026-08-15")["data-weekend"]).to eq("true")
      expect(day("2026-08-14")["data-weekend"]).to be_nil
    end

    it "puts a dot on a weekend day with events, and on no other" do
      expect(painted.css("[data-slot=event-calendar-day-dot]").map { |dot| dot.parent["data-day"] }).to eq([ "2026-08-15" ])
    end

    it "offers one button that opens them, named for a screen reader", :aggregate_failures do
      toggle = parts("event-calendar-weekend-toggle")

      expect(toggle.size).to eq(1)
      expect(toggle.first["aria-expanded"]).to eq("false")
      expect(toggle.first["data-action"]).to eq("click->shadcn--event-calendar#toggleWeekend")
      expect(toggle.first.text).to include("Show Saturday and Sunday", "Hide Saturday and Sunday")
      expect(toggle.first.ancestors("[aria-hidden]")).to be_empty
    end

    context "when it is not asked for" do
      let(:options) { {} }

      it "draws the week as it was, with no button" do
        expect(painted.css("[data-weekend], [data-slot=event-calendar-weekend-toggle]")).to be_empty
      end
    end
  end

  describe "selectable: false" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), selectable: false,
                          agenda: false, day_url: ->(date) { "/day/#{date.iso8601}" },
                          events: [ { title: "Boiler", starts_at: Time.zone.local(2026, 8, 20, 9) } ])
    end

    before { render_inline(calendar) }

    it "draws every day as a plain cell, with nothing a press would set off", :aggregate_failures do
      cells = parts("event-calendar-day")

      expect(cells.map(&:name).uniq).to eq([ "div" ])
      expect(cells.filter_map { |cell| cell["href"] || cell["data-action"] || cell["tabindex"] }).to be_empty
    end

    it "marks no day selected, not even the one it was given", :aggregate_failures do
      expect(painted.css("[data-selected], [aria-selected]")).to be_empty
      expect(day("2026-08-20")["class"]).not_to include("hover:bg-accent/50")
    end

    it "still names each day, says which is today, and draws its events", :aggregate_failures do
      expect(day("2026-08-12")["aria-current"]).to eq("date")
      expect(day("2026-08-20")["aria-label"]).to be_present
      expect(day("2026-08-20")["role"]).to eq("gridcell")
      expect(painted.text).to include("Boiler")
    end
  end

  describe "#day_url" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1),
                          day_url: ->(date) { "/day/#{date.iso8601}" },
                          day_attributes: { data: { turbo_frame: "day" } },
                          agenda_as: :"turbo-frame", agenda_attributes: { id: "day" })
    end

    before { render_inline(calendar) }

    it "makes every cell a link to its own day", :aggregate_failures do
      cell = day("2026-08-20")

      expect(cell.name).to eq("a")
      expect(cell["href"]).to eq("/day/2026-08-20")
      expect(cell["data-turbo-frame"]).to eq("day")
    end

    # A link that also selects in place would race its own navigation.
    it "leaves the controller's action off the cells" do
      expect(painted.css(%(*[data-slot="event-calendar-day"][data-action]))).to be_empty
    end

    it "keeps the grid semantics a button had", :aggregate_failures do
      cell = day("2026-08-20")

      expect(cell["role"]).to eq("gridcell")
      expect(cell["tabindex"]).to eq("-1")
      expect(day("2026-08-12")["aria-selected"]).to eq("true")
    end

    # `agenda_as:` is how the agenda becomes the thing a day link swaps without
    # this gem naming Turbo anywhere.
    it "lets the agenda be the frame", :aggregate_failures do
      agenda = painted.at_css(%(*[data-slot="event-calendar-agenda"]))

      expect(agenda.name).to eq("turbo-frame")
      expect(agenda["id"]).to eq("day")
    end

    # The live region exists because the agenda changes under a pointer that
    # never left the grid; a frame swap is a navigation and Turbo announces it.
    it "hands the agenda over to the server", :aggregate_failures do
      agenda = painted.at_css(%(*[data-slot="event-calendar-agenda"]))

      expect(agenda["aria-live"]).to be_nil
      expect(painted.css(%([data-shadcn--event-calendar-target*="agenda"]))).to be_empty
    end

    # Off when the host has somewhere better for the day — and it is what the
    # Day tab will be made of, so it is turned off rather than deleted.
    context "with the agenda turned off" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), agenda: false,
                            day_url: ->(date) { "/day/#{date.iso8601}" })
      end

      it "renders no day view of its own", :aggregate_failures do
        expect(painted.at_css(%(*[data-slot="event-calendar-agenda"]))).to be_nil
        expect(painted.at_css(%(*[data-slot="event-calendar-grid"]))).not_to be_nil
      end
    end

    context "without one" do
      subject(:calendar) { described_class.new(month: Date.new(2026, 8, 1)) }

      it "keeps the cells buttons the controller drives", :aggregate_failures do
        expect(day("2026-08-20").name).to eq("button")
        expect(day("2026-08-20")["data-action"]).to eq("click->shadcn--event-calendar#select")
        expect(painted.at_css(%(*[data-slot="event-calendar-agenda"]))["aria-live"]).to eq("polite")
      end
    end
  end

  describe "#agenda_attributes" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1),
                          agenda_attributes: { class: "mt-6 max-w-lg", "aria-label": "Today's jobs", id: "day" })
    end

    before { render_inline(calendar) }

    let(:agenda) { painted.at_css("[data-slot=event-calendar-agenda]") }

    it "joins the host's class to the agenda's, the host winning a conflict" do
      expect(agenda["class"].split).to contain_exactly("mt-6", "max-w-lg")
    end

    it "lets the host's other attributes win", :aggregate_failures do
      expect(agenda["aria-label"]).to eq("Today's jobs")
      expect(agenda["id"]).to eq("day")
      expect(agenda["role"]).to eq("region")
    end

    context "when the host passes a data-slot" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), agenda_attributes: { "data-slot": "mine" })
      end

      it "keeps the gem's" do
        expect(painted).to have_css("[data-slot=event-calendar-agenda]")
      end
    end
  end

  describe "the agenda as a drawer" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), agenda: :drawer,
                          events: [ { title: "Standup", starts_at: Time.zone.local(2026, 8, 20, 9) } ])
    end

    before { render_inline(calendar) }

    it "draws the agenda inside a drawer" do
      expect(painted).to have_css("[data-slot=drawer-content] [data-slot=event-calendar-agenda]", visible: :all)
    end

    it "draws nothing between the grid and the drawer" do
      expect(painted).to have_no_css("[data-slot=event-calendar] > [data-slot=event-calendar-agenda]")
    end

    it "targets the drawer root for the controller" do
      expect(painted).to have_css("[data-slot=drawer][data-shadcn--event-calendar-target=agendaDrawer]")
    end

    it "names the drawer by the agenda's title" do
      title = painted.at_css("[data-slot=event-calendar-agenda-title]")

      expect(title["id"]).to match(/\Ashadcn-event-calendar-\h{8}-agenda-title\z/)
      expect(painted.at_css("[data-slot=drawer-content]")["aria-labelledby"]).to eq(title["id"])
    end

    describe "the close button" do
      let(:agenda) { painted.at_css("[data-slot=drawer-content] [data-slot=event-calendar-agenda]") }
      let(:close) { agenda.at_css("[data-slot=event-calendar-agenda-close]") }

      it "closes the drawer, named for a screen reader", :aggregate_failures do
        expect(close.name).to eq("button")
        expect(close["type"]).to eq("button")
        expect(close["data-action"]).to eq("shadcn--dialog#close")
        expect(close.at_css("svg")).to be_present
        expect(close.at_css(".sr-only").text).to eq("Close")
      end

      it "comes last in the agenda, so the focus opens on the day" do
        expect(agenda.element_children.last).to eq(close)
      end

      it "sits over the title's line and stays out of the drawer's name", :aggregate_failures do
        title = agenda.at_css("[data-slot=event-calendar-agenda-title]")

        expect(agenda["class"].split).to include("relative")
        expect(close["class"].split).to include("absolute", "top-0", "right-0", "size-8")
        expect(title["class"].split).to include("min-h-8", "pr-10")
        expect(title.at_css("[data-slot=event-calendar-agenda-close]")).to be_nil
      end

      it "is the drawer's alone: the agenda under the grid has none", :aggregate_failures do
        render_inline(described_class.new(month: Date.new(2026, 8, 1)))

        expect(painted).to have_css("[data-slot=event-calendar-agenda]")
        expect(painted).to have_no_css("[data-slot=event-calendar-agenda-close]")
      end
    end

    it "centres the agenda in a column inside the full-width panel" do
      expect(painted.at_css("[data-slot=event-calendar-agenda]")["class"].split)
        .to include("mx-auto", "w-full", "max-w-md")
    end

    context "with a host width on the agenda" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), agenda: :drawer, agenda_attributes: { class: "max-w-xl" })
      end

      it "takes the host's", :aggregate_failures do
        classes = painted.at_css("[data-slot=event-calendar-agenda]")["class"].split

        expect(classes).to include("max-w-xl")
        expect(classes).not_to include("max-w-md")
      end
    end

    context "with drawer_attributes" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), agenda: :drawer,
                            drawer_attributes: { class: "data-[vaul-drawer-direction=bottom]:max-h-[50vh]",
                                                 "aria-labelledby": "mine" })
      end

      let(:content) { painted.at_css("[data-slot=drawer-content]") }

      it "puts the host's class on the panel in place of the Drawer's cap", :aggregate_failures do
        expect(content["class"]).to include("data-[vaul-drawer-direction=bottom]:max-h-[50vh]")
        expect(content["class"]).not_to include("data-[vaul-drawer-direction=bottom]:max-h-[80vh]")
      end

      it "keeps the panel named by the agenda's title" do
        expect(content["aria-labelledby"]).to match(/-agenda-title\z/)
      end
    end

    it "comes from the bottom by default" do
      expect(painted.at_css("[data-slot=drawer-content]")["data-vaul-drawer-direction"]).to eq("bottom")
    end

    context "with drawer_direction" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), agenda: :drawer, drawer_direction: :right)
      end

      it "comes from that side" do
        expect(painted.at_css("[data-slot=drawer-content]")["data-vaul-drawer-direction"]).to eq("right")
      end
    end

    context "with a drawer_direction the Drawer does not have" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), agenda: :drawer, drawer_direction: "sideways")
      end

      it "falls back to the bottom" do
        expect(painted.at_css("[data-slot=drawer-content]")["data-vaul-drawer-direction"]).to eq("bottom")
      end
    end

    it "leaves the live announcing to the selection region" do
      expect(painted.at_css("[data-slot=event-calendar-agenda]")["aria-live"]).to be_nil
    end

    it "marks only the selected cell as opening a dialog", :aggregate_failures do
      expect(painted).to have_css("[data-day='2026-08-20'][aria-haspopup=dialog][aria-expanded=false]")
      expect(painted.css("[aria-haspopup=dialog][data-slot=event-calendar-day]").size).to eq(1)
    end

    it "describes the selected cell with the hint", :aggregate_failures do
      hint = painted.at_css("[data-slot=event-calendar-drawer-hint]")

      expect(hint.text).to eq("Press again to see the events.")
      expect(hint["class"]).to include("sr-only")
      expect(day("2026-08-20")["aria-describedby"]).to eq(hint["id"])
    end

    it "carries a polite live region for the selection" do
      expect(painted).to have_css(
        "[data-slot=event-calendar-selection][role=status][aria-live=polite]" \
        "[data-shadcn--event-calendar-target=selectionAnnouncer]", text: ""
      )
    end

    it "tells the controller the drawer is on" do
      expect(painted.at_css("[data-slot=event-calendar]")["data-shadcn--event-calendar-drawer-value"]).to eq("true")
    end

    it "gives two calendars distinct ids" do
      ids = Array.new(2) do
        render_inline(described_class.new(month: Date.new(2026, 8, 1), agenda: :drawer))
          .at_css("[data-slot=event-calendar-drawer-hint]")["id"]
      end

      expect(ids.uniq.size).to eq(2)
    end

    context "when the value comes from params" do
      subject(:calendar) { described_class.new(month: Date.new(2026, 8, 1), agenda: "drawer") }

      it "still draws the drawer" do
        expect(painted).to have_css("[data-slot=drawer-content] [data-slot=event-calendar-agenda]", visible: :all)
      end
    end

    context "with the day reading" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), reading: :daily, showing: :both, agenda: :drawer)
      end

      it "ignores :drawer" do
        expect(painted).to have_no_css("[data-slot=drawer-content]", visible: :all)
      end
    end

    context "without it" do
      subject(:calendar) { described_class.new(month: Date.new(2026, 8, 1)) }

      it "renders no drawer, hint or popup marker", :aggregate_failures do
        expect(painted).to have_no_css("[data-slot=drawer], [data-slot=event-calendar-drawer-hint]", visible: :all)
        expect(painted).to have_no_css("[aria-haspopup], [data-slot=event-calendar-selection]")
        expect(painted.at_css("[data-slot=event-calendar]")["data-shadcn--event-calendar-drawer-value"]).to be_nil
      end
    end
  end

  describe "agenda_detail:" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), agenda:, agenda_detail:,
                          events:)
    end

    let(:agenda) { :drawer }
    let(:agenda_detail) { { frame: "agenda-detail", attributes: { target: "_top", id: "hijacked" } } }

    def events
      [ { title: "Standup", starts_at: Time.zone.local(2026, 8, 20, 9), url: "/calendar/events/1" },
        { title: "Elsewhere", starts_at: Time.zone.local(2026, 8, 20, 10), url: "/calendar/events/2",
          attributes: { data: { turbo_frame: "other", action: "click->host#track" } } },
        { title: "Note", starts_at: Time.zone.local(2026, 8, 20, 11) } ]
    end
    def pane = painted.at_css("[data-slot=event-calendar-agenda-detail]")
    def template = Nokogiri::HTML5.fragment(rendered_content.to_s).at_css("template")

    def row(title) = painted.css("a[data-slot=event-calendar-agenda-row]").find { |link| link.text.include?(title) }

    before { render_inline(calendar) }

    it "draws a hidden pane after the agenda inside the drawer's content", :aggregate_failures do
      content = painted.at_css("[data-slot=drawer-content]")

      expect(pane["hidden"]).not_to be_nil
      expect(pane["data-shadcn--event-calendar-target"]).to eq("agendaDetail")
      expect(pane.parent).to eq(content)
      expect(pane.previous_element["data-slot"]).to eq("event-calendar-agenda")
    end

    it "gives the pane the agenda's column and scroll" do
      expect(pane["class"].split).to include("mx-auto", "w-full", "max-w-md", "min-h-0", "overflow-y-auto")
    end

    it "draws the frame with the configured id and the host's attributes", :aggregate_failures do
      frame = pane.at_css("turbo-frame")

      expect(frame["id"]).to eq("agenda-detail")
      expect(frame["target"]).to eq("_top")
      expect(frame["data-shadcn--event-calendar-target"]).to eq("agendaFrame")
    end

    it "draws the back button before the frame", :aggregate_failures do
      back = pane.at_css("[data-slot=event-calendar-agenda-back]")

      expect(back.name).to eq("button")
      expect(back.text.strip).to eq("Back to the day")
      expect(back["data-shadcn--event-calendar-target"]).to eq("agendaBack")
      expect(back["data-action"]).to eq("click->shadcn--event-calendar#showList")
      expect(back).to have_css("svg")
      expect(back.next_element.name).to eq("turbo-frame")
    end

    it "points a link row at the frame", :aggregate_failures do
      expect(row("Standup")["data-turbo-frame"]).to eq("agenda-detail")
      expect(row("Standup")["data-action"]).to eq("click->shadcn--event-calendar#openDetail")
    end

    it "lets a row's own frame win and joins its action", :aggregate_failures do
      expect(row("Elsewhere")["data-turbo-frame"]).to eq("other")
      expect(row("Elsewhere")["data-action"].split)
        .to contain_exactly("click->shadcn--event-calendar#openDetail", "click->host#track")
    end

    it "gives the link prototype the browser clones the same defaults", :aggregate_failures do
      link = Nokogiri::HTML5.fragment(template.inner_html).at_css("a[data-slot=event-calendar-agenda-row]")

      expect(link["data-turbo-frame"]).to eq("agenda-detail")
      expect(link["data-action"]).to eq("click->shadcn--event-calendar#openDetail")
    end

    it "tells the controller the frame" do
      expect(painted.at_css("[data-slot=event-calendar]")["data-shadcn--event-calendar-detail-frame-value"])
        .to eq("agenda-detail")
    end

    it "listens for the drawer's Escape" do
      expect(painted.at_css("[data-slot=drawer]")["data-action"])
        .to eq("shadcn--dialog:escape-key-down->shadcn--event-calendar#detailEscape")
    end

    context "with a row naming its frame in the flat spelling" do
      def events
        [ { title: "Flat", starts_at: Time.zone.local(2026, 8, 20, 9), url: "/calendar/events/3",
            attributes: { "data-turbo-frame" => "other" } } ]
      end

      it "keeps the row's frame, once", :aggregate_failures do
        expect(row("Flat")["data-turbo-frame"]).to eq("other")
        expect(rendered_content.to_s.scan(/<a[^>]*href="\/calendar\/events\/3"[^>]*>/).first.scan("data-turbo-frame").size)
          .to eq(1)
      end
    end

    # A `nil` or blank frame names none, so the gem's default applies — on the
    # server's row and in the payload the browser's clone is drawn from, which
    # drops the value and keeps the prototype's. `"_top"` is the opt-out.
    context "with a row whose frame is nil or blank" do
      def events
        [ { title: "Flat nil", starts_at: Time.zone.local(2026, 8, 20, 9), url: "/calendar/events/4",
            attributes: { "data-turbo-frame" => nil } },
          { title: "Nested nil", starts_at: Time.zone.local(2026, 8, 20, 10), url: "/calendar/events/5",
            attributes: { data: { turbo_frame: nil } } },
          { title: "Blank", starts_at: Time.zone.local(2026, 8, 20, 11), url: "/calendar/events/6",
            attributes: { "data-turbo-frame" => "" } } ]
      end

      def payload
        JSON.parse(painted.at_css("[data-slot=event-calendar]")["data-shadcn--event-calendar-events-value"])
      end

      it "points the server's rows at the detail frame" do
        expect([ "Flat nil", "Nested nil", "Blank" ].map { |title| row(title)["data-turbo-frame"] })
          .to all(eq("agenda-detail"))
      end

      it "sends the browser no frame of its own, so the clone keeps the default" do
        expect(payload.map { |event| event["attributes"].to_h.key?("data-turbo-frame") }).to all(be(false))
      end
    end

    context "with string keys" do
      let(:agenda_detail) { { "frame" => "agenda-detail" } }

      it "still draws the frame" do
        expect(pane.at_css("turbo-frame")["id"]).to eq("agenda-detail")
      end
    end

    shared_examples "no detail" do
      it "draws and wires none of it", :aggregate_failures do
        expect(painted).to have_no_css("[data-slot=event-calendar-agenda-detail], turbo-frame", visible: :all)
        expect(row("Standup")["data-turbo-frame"]).to be_nil
        expect(painted.to_html).not_to include("openDetail", "detailEscape")
        expect(painted.at_css("[data-slot=event-calendar]")["data-shadcn--event-calendar-detail-frame-value"])
          .to be_nil
        expect(template.inner_html).not_to include("data-turbo-frame", "openDetail")
      end
    end

    context "without the option" do
      let(:agenda_detail) { nil }

      it_behaves_like "no detail"
    end

    context "with something that is not a Hash" do
      let(:agenda_detail) { "agenda-detail" }

      it_behaves_like "no detail"
    end

    context "without frame:" do
      let(:agenda_detail) { { attributes: { target: "_top" } } }

      it_behaves_like "no detail"
    end

    context "with the agenda under the grid" do
      let(:agenda) { true }

      it_behaves_like "no detail"
    end
  end

  describe "agenda_footer:" do
    subject(:calendar) do
      described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), agenda:,
                          agenda_detail: { frame: "agenda-detail" }, agenda_footer:, events: [])
    end

    let(:agenda) { :drawer }
    let(:agenda_footer) do
      lambda do |day|
        next if day == Date.new(2026, 8, 21)

        Shadcn::Button::Component.new(as: :a, href: "/jobs/new?date=#{day.iso8601}",
                                      data: { turbo_frame: "agenda-detail" }).with_content("Add job")
      end
    end

    def doc = Nokogiri::HTML5.fragment(rendered_content.to_s)

    def footer = doc.at_css("[data-shadcn--event-calendar-target=agendaFooter]")

    def templates = footer.css("template")

    before { render_inline(calendar) }

    it "draws the drawer's footer last in its content, around the selected day's", :aggregate_failures do
      expect(footer["data-slot"]).to eq("drawer-footer")
      expect(footer.parent["data-slot"]).to eq("drawer-content")
      expect(footer.parent.element_children.last["data-shadcn--event-calendar-target"]).to eq("agendaFooter")
      expect(footer["hidden"]).to be_nil
      expect(footer["data-footer-day"]).to eq("2026-08-20")
      expect(footer.css("> a").map { |link| link["href"] }).to eq([ "/jobs/new?date=2026-08-20" ])
      expect(footer["data-action"]).to eq("click->shadcn--event-calendar#openDetail")
    end

    it "keeps one template a day the grid shows, none for a day the lambda answers nil", :aggregate_failures do
      days = painted.css("[data-slot=event-calendar-day]").map { |cell| cell["data-day"] } - [ "2026-08-21" ]

      expect(templates.map { |template| template["data-footer-day"] }).to eq(days)
      expect(doc.css("[data-day]").map { |node| node["data-slot"] }.uniq).to eq([ "event-calendar-day" ])
      expect(templates.find { |template| template["data-footer-day"] == "2026-08-05" }.inner_html)
        .to include("/jobs/new?date=2026-08-05")
    end

    # With `day_url:` the server draws the agenda, and a new day is a request
    # that draws the calendar again, footer and all: one call is enough. Not
    # when the agenda is another element, which a day link may swap alone.
    def calls_with_day_url(agenda_as)
      calls = []
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), agenda:,
                                        agenda_as:, day_url: ->(day) { "/days/#{day.iso8601}" }, events: [],
                                        agenda_footer: ->(day) { calls << day && agenda_footer.call(day) }))
      calls
    end

    it "calls the lambda for the selected day only under day_url:", :aggregate_failures do
      expect(calls_with_day_url(:div)).to eq([ Date.new(2026, 8, 20) ])
      expect(footer.css("> a").map { |link| link["href"] }).to eq([ "/jobs/new?date=2026-08-20" ])
      expect(templates.map { |template| template["data-footer-day"] }).to eq([ "2026-08-20" ])
    end

    it "calls it for every day the grid holds when the agenda is a turbo-frame" do
      expect(calls_with_day_url(:"turbo-frame").size).to eq(painted.css("[data-slot=event-calendar-day]").size)
    end

    context "when the selected day has no footer" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 21), agenda:, agenda_footer:,
                            events: [])
      end

      it "is drawn hidden and empty" do
        expect([ footer["hidden"].nil?, footer.css("> a").size ]).to eq([ false, 0 ])
      end
    end

    it "takes a string the lambda returns, escaping it unless it is safe", :aggregate_failures do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), agenda:,
                                        agenda_footer: ->(day) { "<b>#{day.day}</b>" }, events: []))
      expect(footer.at_css("b")).to be_nil
      expect(footer.text).to include("<b>20</b>")

      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), agenda:,
                                        agenda_footer: ->(day) { "<b>#{day.day}</b>".html_safe }, events: []))
      expect(footer.at_css("> b").text).to eq("20")
    end

    shared_examples "no footer" do
      it "draws nothing" do
        expect(doc.at_css("[data-shadcn--event-calendar-target=agendaFooter]")).to be_nil
      end
    end

    context "when it is nil" do
      let(:agenda_footer) { nil }

      it_behaves_like "no footer"
    end

    context "when it is not callable" do
      let(:agenda_footer) { "Add job" }

      it_behaves_like "no footer"
    end

    context "with the agenda under the grid" do
      let(:agenda) { true }

      it_behaves_like "no footer"
    end
  end

  describe "toolbar_content" do
    it "draws the host's controls first among the nav's actions" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), events: [], agenda: false)) do |calendar|
        calendar.with_toolbar_content { "<input type=\"search\" name=\"q\">".html_safe }
      end
      nav = page.find("[data-slot=event-calendar-nav]")

      expect(nav.first("*")[:name]).to eq("q")
    end

    it "draws nothing in their place without them" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), events: [], agenda: false))

      expect(page).to have_no_css("[data-slot=event-calendar-nav] input[name=q]")
    end
  end

  describe "day_action:" do
    let(:link) { ->(day) { tag_for(day) } }
    let(:tokens) { described_class::DAY_ACTION_TOKENS.split }

    def tag_for(day) = "<a href=\"/jobs/new?date=#{day.iso8601}\">+</a>".html_safe

    def draw(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), agenda: false,
                                        events: [], **options))
      Nokogiri::HTML5.fragment(rendered_content.to_s)
    end

    def actions(doc) = doc.css("[data-slot=event-calendar-day-action]")

    # Beside the number, the "+" needs room a narrow head of three faces does
    # not leave: the cell measures itself and the head carries a folded "+n"
    # (one face and a count for the rest), hidden until the cell is narrow and
    # hovered; narrower still, the faces step aside on hover. Only where there
    # is a "+", and the fold only with more than one face.
    it "lets a head of several faces fold to one and a count where the day has a +", :aggregate_failures do
      away = ->(name) { { title: "Ferie - #{name}", assignees: [ name ], placement: :head, color: "violet",
                          starts_at: Date.new(2026, 8, 20), ends_at: Date.new(2026, 8, 20) } }
      events = [ "Carla Bianchi", "Marco Neri", "Luca Verdi", "Elena Gallo" ].map { |name| away.call(name) }
      cell = ->(doc, date) { doc.at_css("[data-slot=event-calendar-day][data-day='#{date}']") }

      doc = draw(reading: :workload, selectable: false, day_action: link, events: events)
      faces = cell.call(doc, "2026-08-20").at_css("[data-slot=event-calendar-day-faces]")
      fold = faces.at_css("> [data-slot=event-calendar-day-faces-fold]")
      triggers = faces.css("[data-slot=event-calendar-day-faces-more-trigger]")

      expect(cell.call(doc, "2026-08-20")["class"].split).to include("@container/day")
      expect([ fold["class"], fold["aria-hidden"] ]).to eq(%w[hidden true])
      expect(fold.at_css("[data-slot=event-calendar-day-faces-fold-more]").text.strip).to eq("+3")
      expect(faces.at_css("> [data-slot=event-calendar-day-faces-more-trigger] [data-slot=event-calendar-day-faces-more]").text.strip)
        .to eq("+1")
      expect(faces.css("> template").size).to eq(1)
      expect(triggers.size).to eq(2)
      expect(triggers.map { |trigger| trigger["data-controller"] }.uniq).to eq([ "shadcn--event-calendar-head-roll" ])
      expect(triggers.map { |trigger| trigger["style"] }).to eq([ nil, nil ])
      expect(faces.css("[data-slot=tooltip-content]").size).to eq(faces.css("[data-slot=tooltip]").size)
      expect(faces.at_css("> template").children.css("[data-slot], [role], [data-role], [aria-expanded]")).to be_empty
      expect(faces["class"].split).to include(*described_class::HEAD_FOLD_CLASS.split)
      expect(described_class::HEAD_FOLD_CLASS).not_to include(":has(")

      plain = draw(reading: :workload, selectable: false, events: events)
      expect(plain.at_css("[data-slot=event-calendar-day-faces-fold]")).to be_nil
      expect(cell.call(plain, "2026-08-20")["class"].split).not_to include("@container/day")
      one = draw(reading: :workload, selectable: false, day_action: link, events: events.first(1))
      expect(one.at_css("[data-slot=event-calendar-day-faces-fold]")).to be_nil
      expect(one.at_css("[data-slot=event-calendar-day-faces]")["class"].split)
        .to include(described_class::HEAD_STEP_ASIDE_CLASS)
    end

    it "draws one as the last child of every day's cell, but a day the lambda answers nil", :aggregate_failures do
      doc = draw(reading: :workload, selectable: false,
                 day_action: ->(day) { link.call(day) unless day == Date.new(2026, 8, 21) })
      cells = doc.css("[data-slot=event-calendar-day]")
      with = cells.reject { |cell| cell["data-day"] == "2026-08-21" }

      expect(actions(doc).size).to eq(with.size)
      expect(with.map { |cell| cell.element_children.last["data-slot"] }.uniq).to eq([ "event-calendar-day-action" ])
      expect(with.map { |cell| cell.css("> [data-slot=event-calendar-day-action] > a").map { |a| a["href"] } })
        .to eq(with.map { |cell| [ "/jobs/new?date=#{cell['data-day']}" ] })
      expect(cells.find { |cell| cell["data-day"] == "2026-08-21" }.css("[data-slot=event-calendar-day-action]")).to be_empty
      expect(doc.at_css("[data-slot=event-calendar]")["class"].split).to include(*tokens)
    end

    it "draws nothing while a press selects the day" do
      expect(actions(draw(reading: :workload, day_action: link))).to be_empty
    end

    it "draws nothing where the browser draws the days, nor in the template, nor calls the lambda", :aggregate_failures do
      calls = []
      doc = draw(selectable: false, day_action: ->(day) { (calls << day) && link.call(day) })

      expect(actions(doc)).to be_empty
      expect(doc.css("template").map(&:inner_html).join).not_to include("event-calendar-day-action")
      expect(calls).to be_empty
      expect(doc.at_css("[data-slot=event-calendar]")["class"].split).not_to include(*tokens)
    end

    # The reading's own answer already keeps it off a reading the browser
    # draws, so this one forces that answer to "yes": what is left to stop it is
    # `client_drawn?`, and without this example nothing would notice it gone.
    it "draws nothing where the browser draws the days, even in a reading that would take it", :aggregate_failures do
      calls = []
      calendar = described_class.new(month: Date.new(2026, 8, 1), selectable: false, events: [],
                                     day_action: ->(day) { (calls << day) && link.call(day) })
      calendar.define_singleton_method(:day_action_reading?) { true }
      render_inline(calendar)

      expect(Nokogiri::HTML5.fragment(rendered_content.to_s).css("[data-slot=event-calendar-day-action]")).to be_empty
      expect(rendered_content.to_s).not_to include("event-calendar-day-action")
      expect(calls).to be_empty
    end

    it "escapes a string unless it is html_safe", :aggregate_failures do
      escaped = draw(reading: :workload, selectable: false, day_action: ->(day) { "<b>#{day.day}</b>" })
      safe = draw(reading: :workload, selectable: false, day_action: ->(day) { "<b>#{day.day}</b>".html_safe })

      expect(escaped.at_css("[data-slot=event-calendar-day-action] b")).to be_nil
      expect(actions(escaped).first.text).to eq("<b>27</b>")
      expect(safe.at_css("[data-slot=event-calendar-day-action] > b").text).to eq("27")
    end

    it "is off when it does not respond to call", :aggregate_failures do
      doc = draw(reading: :workload, selectable: false, day_action: "Add job")

      expect(actions(doc)).to be_empty
      expect(doc.at_css("[data-slot=event-calendar]")["class"].to_s.split).not_to include(*tokens)
    end

    it "draws one in each of the week's seven rows" do
      doc = draw(reading: :weekly, arrangement: :rows, selectable: false, day_action: link)

      expect(actions(doc).size).to eq(7)
    end

    it "is not drawn on a timeline of hours, nor on the day's row", :aggregate_failures do
      [ { reading: :hours }, { reading: :daily }, { reading: :weekly }, { reading: :daily, showing: :rows } ].each do |options|
        doc = draw(**options, selectable: false, day_action: link)

        expect(actions(doc)).to be_empty
        expect(doc.at_css("[data-slot=event-calendar]")["class"].to_s.split).not_to include(*tokens)
      end
    end
  end

  describe "legend:" do
    def calendar_with(legend, **options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), legend:, **options))
      Nokogiri::HTML5.fragment(rendered_content.to_s)
    end

    def items(doc) = doc.css("[data-slot=event-calendar-legend-item]")

    let(:legend) do
      [ { color: "--calendar-programmed", label: "Assigned and scheduled" },
        { color: :blue, label: "Waiting" },
        { "color" => "amber", "label" => "From a YAML file" } ]
    end

    it "puts an info button labelled Legend in the nav that opens a dialog titled Legend", :aggregate_failures do
      doc = calendar_with(legend)
      nav = doc.at_css("[data-slot=event-calendar-nav]")
      trigger = nav.at_css("[data-slot=dialog-trigger]")

      expect(trigger.at_css("svg.lucide-info")).not_to be_nil
      expect(trigger.at_css("span.sr-only").text).to eq("Legend")
      expect(trigger.parent["data-slot"]).to eq("dialog")
      expect(trigger.parent.parent).to eq(nav)
      expect(doc.at_css("[data-slot=dialog-title]").text).to eq("Legend")
    end

    # A host whose legend says more than a list of colours makes the dialog
    # wider, and lets it scroll before it outgrows the screen.
    it "merges legend_attributes onto the dialog, its class winning a conflict", :aggregate_failures do
      content = calendar_with(legend, legend_attributes: { class: "sm:max-w-md overflow-y-auto", "data-host": "yes" })
                .at_css("[data-slot=event-calendar-nav] [data-slot=dialog-content]")

      expect(content["class"].split).to include("sm:max-w-md", "overflow-y-auto")
      expect(content["class"].split).not_to include("sm:max-w-sm")
      expect(content["data-host"]).to eq("yes")
    end

    # An icon beside the gear, its word read out and shown by a tooltip.
    it "is an icon named by its tooltip", :aggregate_failures do
      trigger = calendar_with(legend).at_css("[data-slot=event-calendar-nav] [data-slot=dialog-trigger]")

      expect(trigger.at_css("svg.lucide-info")).to be_present
      expect(trigger.at_css("span.sr-only").text).to eq("Legend")
      expect(trigger.at_css("[data-slot=tooltip-trigger]")).to be_present
      expect(trigger["aria-label"]).to eq("Legend")
      expect(trigger.at_css("[data-slot=tooltip-content]").text.squish).to eq("Legend")
      expect(trigger["class"].split).to include("size-8")
    end

    it "lists each entry with its colour, the swatch hidden from assistive technology", :aggregate_failures do
      rows = items(calendar_with(legend))

      expect(rows.map(&:text).map(&:strip)).to eq([ "Assigned and scheduled", "Waiting", "From a YAML file" ])
      swatches = rows.map { |row| row.at_css("[data-slot=event-calendar-legend-swatch]") }
      expect(swatches.map { |swatch| swatch["aria-hidden"] }.uniq).to eq([ "true" ])
      expect(swatches.map { |swatch| swatch["data-color"] }).to eq(%w[host blue amber])
      expect(swatches.first["style"]).to eq("--event-color:var(--calendar-programmed);")
      expect(swatches.drop(1).map { |swatch| swatch["style"] }).to eq([ nil, nil ])
    end

    it "takes an unknown colour as the calendar's default, as an event does" do
      swatch = calendar_with([ { color: :teal, label: "Odd" } ], default_color: :rose)
               .at_css("[data-slot=event-calendar-legend-swatch]")

      expect(swatch["data-color"]).to eq("rose")
    end

    it "leaves out an entry with no label" do
      expect(items(calendar_with(legend + [ { color: :blue, label: " " }, { color: :blue } ])).size).to eq(3)
    end

    it "is in every reading's nav", :aggregate_failures do
      { auto: {}, workload: {}, hours: {}, weekly: { arrangement: :rows }, daily: {} }.each do |reading, extra|
        doc = calendar_with(legend, reading:, **extra)
        expect(doc.css("[data-slot=event-calendar-nav] [data-slot=event-calendar-legend-list]").size).to eq(1), reading.to_s
      end
    end

    # The host's own content, in the same dialog behind the same button: in
    # place of the list when there is no `legend:`, under it when there is.
    def calendar_with_content(legend)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), legend:)) do |calendar|
        calendar.with_legend_content { "<p class='host-note'>Ask the office.</p>".html_safe }
      end
      Nokogiri::HTML5.fragment(rendered_content.to_s)
    end

    it "takes the host's content alone, with the button and the title", :aggregate_failures do
      doc = calendar_with_content(nil)
      body = doc.at_css("[data-slot=event-calendar-legend-content]")

      expect(doc.at_css("[data-slot=event-calendar-nav] [data-slot=dialog-trigger] span.sr-only").text).to eq("Legend")
      expect(doc.at_css("[data-slot=dialog-title]").text).to eq("Legend")
      expect(body.at_css("p.host-note").text).to eq("Ask the office.")
      expect(doc.at_css("[data-slot=event-calendar-legend-list]")).to be_nil
    end

    it "puts the host's content under the list when both are given" do
      slots = calendar_with_content(legend).at_css("[data-slot=dialog-content]").element_children
                                           .map { |child| child["data-slot"] }

      expect(slots).to include("event-calendar-legend-list", "event-calendar-legend-content")
      expect(slots.index("event-calendar-legend-list")).to be < slots.index("event-calendar-legend-content")
    end

    [ nil, [], [ { color: :blue, label: "" } ] ].each do |empty|
      it "draws nothing for #{empty.inspect}" do
        doc = calendar_with(empty)

        expect([ doc.at_css("[data-slot=event-calendar-legend-list]"), doc.at_css("[data-slot=dialog]") ]).to eq([ nil, nil ])
      end
    end
  end

  describe "#max_events" do
    it "clamps to what the lanes and the cell height can express", :aggregate_failures do
      expect(described_class.new(max_events: 99).max_events).to eq(6)
      expect(described_class.new(max_events: 0).max_events).to eq(1)
    end
  end

  # Two contracts the controller reads at `connect()`. Nothing else in the suite
  # sees them: rename a slot and the server still renders a correct month, the
  # snapshot still matches the code that produced it, and only pressing › finds
  # out. `stimulus_contract_spec` checks actions, targets and values — not what
  # a target's contents have to contain.
  describe "the prototypes the controller clones" do
    before { render_inline(described_class.new(month: Date.new(2026, 8, 1))) }

    let(:template) { Nokogiri::HTML5.fragment(fragment.at_css("template").inner_html) }

    it "holds every shape a re-render needs", :aggregate_failures do
      %w[event-calendar-week event-calendar-event event-calendar-day-ticks
         event-calendar-day-tick event-calendar-day-more].each do |name|
        expect(template.at_css(%(*[data-slot="#{name}"]))).not_to be_nil, "no #{name} in the template"
      end
    end

    # The chip is cloned and then stripped down, never built up, so the shape
    # in the template has to be the timed one — an all-day chip renders neither
    # a dot nor a time, and a child that was never there cannot be cloned.
    it "holds a timed chip, which is the one with every child", :aggregate_failures do
      chip = template.at_css(%(*[data-slot="event-calendar-event"]))

      expect(chip.at_css(%(*[data-slot="event-calendar-event-dot"]))).not_to be_nil
      expect(chip.at_css(%(*[data-slot="event-calendar-event-time"]))).not_to be_nil
    end

    it "holds an agenda row of each kind, because a clone cannot change its tag" do
      rows = template.css(%(*[data-slot="event-calendar-agenda-row"]))

      expect(rows.map(&:name)).to eq(%w[div a])
    end

    it "holds a week with no events in it" do
      week = template.at_css(%(*[data-slot="event-calendar-week"]))

      expect(week.css(%(*[data-slot="event-calendar-event"]))).to be_empty
    end

    # The row is cloned and stripped, like the chip, so every part the server
    # row can have is in both prototypes — empty, for the clone to fill.
    it "holds every part a row can say, in both kinds of row", :aggregate_failures do
      template.css(%(*[data-slot="event-calendar-agenda-row"])).each do |row|
        %w[event-calendar-agenda-subtitle event-calendar-agenda-done event-calendar-agenda-attachment
           event-calendar-agenda-description event-calendar-agenda-avatars avatar-image avatar-group-count].each do |name|
          expect(row.at_css(%(*[data-slot="#{name}"]))).not_to be_nil, "no #{name} in the #{row.name} row"
        end
        expect(row.css("[data-slot=avatar-badge]").map { |badge| badge["data-status"] }).to eq(%w[done pending])
        expect(row.at_css("[data-slot=event-calendar-agenda-subtitle]").text).to eq("")
      end
    end
  end

  # Four bugs a review found, all of the same shape: the server renders a
  # month correctly and the *prototype* it hands the controller is wrong, so
  # nothing is visible until somebody presses a button. None of them could fail
  # a golden, because a golden is the HTML the code produces.
  # The hours reading places a job by its clock, and an all-day one has no
  # clock to be placed by — so it is the whole day, on top. Both halves are
  # asserted because both are the feature: `--for` is the width, `--lane` is
  # the position, and a bar that spans the day but sits at the bottom would
  # pass an assertion about either one alone.
  describe "a host colour" do
    let(:events) do
      [ { title: "Service", starts_at: Time.zone.local(2026, 8, 5, 9), color: "--chart-2", url: "/e/1" },
        { title: "Survey", starts_at: Time.zone.local(2026, 8, 5, 11), color: :blue, url: "/e/2" } ]
    end
    let(:set) { "--event-color:var(--chart-2);--event-ink:var(--foreground);" }

    def calendar_for(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 5),
                                        day_url: ->(day) { "/d/#{day}" }, events:, **options))
    end

    it "sets the mark and leaves the ink neutral, on the chip and the row", :aggregate_failures do
      calendar_for(reading: :weekly, window: (7..19))

      host = [ parts("event-calendar-day-item").first, parts("event-calendar-agenda-item").first ]
      expect(host.map { |node| node["data-color"] }).to all(eq("host"))
      expect(host.map { |node| node["style"] }).to all(include(set))
    end

    it "writes no style for a fixed colour" do
      calendar_for(reading: :weekly, window: (7..19))

      expect(parts("event-calendar-agenda-item").last["style"]).to be_nil
    end

    it "sets it on the hours bar, ahead of the position", :aggregate_failures do
      calendar_for(reading: :hours, window: (7..19), shape: :bars)

      bars = parts("event-calendar-day-bar")
      expect(bars.first["style"]).to start_with(set).and include("--at:")
      expect(bars.last["style"]).to start_with("--at:")
    end

    it "sets it on the workload chip when grouped by event", :aggregate_failures do
      calendar_for(reading: :workload, group: :events)

      chips = parts("event-calendar-day-item")
      expect(chips.map { |chip| chip["data-color"] }).to include("host", "blue")
      expect(chips.find { |chip| chip["data-color"] == "host" }["style"]).to eq(set)
      expect(chips.find { |chip| chip["data-color"] == "blue" }["style"]).to be_nil
    end

    it "sets it on the month's bar and tick", :aggregate_failures do
      calendar_for(reading: :events)

      expect(parts("event-calendar-event").first["style"]).to start_with(set).and include("grid-column")
      expect(parts("event-calendar-event").last["style"]).to start_with("grid-column")
    end
  end

  describe "an all-day event in the hours reading" do
    subject(:bars) do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), reading: :hours, window: (0..24), shape: :bars,
        events: [ { title: "Timed", starts_at: Time.zone.local(2026, 8, 20, 9) },
                  { title: "Holiday", starts_at: Date.new(2026, 8, 20) } ]
      ))
      page.all("[data-slot=event-calendar-day][data-day='2026-08-20'] [data-slot=event-calendar-day-bar]")
    end

    it "runs the whole width of the day" do
      expect(bars.first[:style]).to include("--at:0.0%", "--for:100.0%")
    end

    # The test is what the chip *occupies*, not what the event is flagged — so
    # the case that matters is the middle day of a *timed* job that crosses
    # days, where the two answers differ. The all-day one proves nothing: both
    # tests agree on it.
    #
    # Asserted as the class rather than the style, because `--for` is written on
    # every chip either way. An example that read the style passed for as long
    # as the bug existed.
    it "is as wide as the window on a day it covers whole", :aggregate_failures do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), reading: :hours, window: (0..24), shape: :chips,
        events: [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 19, 9),
                    ends_at: Time.zone.local(2026, 8, 21, 17) } ]
      ))
      middle = page.first("[data-slot=event-calendar-day][data-day='2026-08-20'] " \
                          "[data-slot=event-calendar-day-item]")

      expect(middle[:class].split).to include("w-(--for)")
      expect(middle[:class].split).not_to include("w-auto")
    end

    # The other branch, and the only way to reach it: the packer floors every
    # interval to the room a chip needs, so a chip falls back to its own text
    # only where the *window* clips it below that floor.
    it "is as wide as its own text where the window clips it short" do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), reading: :hours, window: (7..19), shape: :chips,
        events: [ { title: "Late callout", starts_at: Time.zone.local(2026, 8, 20, 18, 40),
                    ends_at: Time.zone.local(2026, 8, 20, 23) } ]
      ))
      clipped = page.first("[data-slot=event-calendar-day][data-day='2026-08-20'] " \
                           "[data-slot=event-calendar-day-item]")

      expect(clipped[:class].split).to include("w-auto")
    end

    it "takes the top lane, above what has a clock", :aggregate_failures do
      expect(bars.first[:style]).to include("--lane:calc(0 *")
      expect(bars.last[:title]).to start_with("9:00 AM")
      expect(bars.last[:style]).to include("--lane:calc(1 *")
    end
  end

  # A job that crosses days is one bar per day in this reading, and each one is
  # clipped to the day it is drawn on — the hours axis has no way to say
  # "continues tomorrow", so what it says instead is where the work was that
  # day. The middle days are the whole axis for the same reason an all-day job
  # is: there is no hour to point at.
  describe "a multi-day job in the hours reading" do
    subject(:spans) do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), reading: :hours, window: (0..24), shape: :bars,
        events: [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 4, 9),
                    ends_at: Time.zone.local(2026, 8, 6, 17) } ]
      ))
      (4..6).map do |day|
        page.first("[data-slot=event-calendar-day][data-day='2026-08-0#{day}'] " \
                   "[data-slot=event-calendar-day-bar]")[:style]
      end
    end

    it "starts the first day at its clock and runs to midnight" do
      expect(spans.first).to include("--at:37.5%", "--for:62.5%")
    end

    it "gives a middle day the whole axis" do
      expect(spans[1]).to include("--at:0.0%", "--for:100.0%")
    end

    it "ends the last day at its clock" do
      expect(spans.last).to include("--at:0.0%", "--for:70.833%")
    end
  end

  # A chip is drawn on every day a job covers, and it used to read the job's
  # *first* clock on all of them — "9:00 AM" on the third day of a three-day
  # fit-out, a time nothing happened at. What a day wants to know is when the
  # work is on it.
  describe "a job that crosses days, in a workload cell" do
    subject(:chips) do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), reading: :workload, group: :events,
        events: [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 6, 9),
                    ends_at: Time.zone.local(2026, 8, 8, 17) } ]
      ))
      (6..8).map do |day|
        page.first("[data-slot=event-calendar-day][data-day='2026-08-0#{day}'] " \
                   "[data-slot=event-calendar-day-item]")
      end
    end

    # The whole day is the default and goes unsaid: the middle day has no clock.
    it "reads the clock that belongs to each day" do
      expect(chips.map { |chip| chip.all("[data-slot=event-calendar-day-time]").first&.text })
        .to eq([ "9:00 AM", nil, "→ 5:00 PM" ])
    end

    # The same two attributes the events reading's bars have always used, so
    # the flat edge means the same thing in both.
    it "says which side it runs off", :aggregate_failures do
      expect(chips.map { |chip| chip["data-continues-before"] }).to eq([ nil, "true", "true" ])
      expect(chips.map { |chip| chip["data-continues-after"] }).to eq([ "true", "true", nil ])
    end

    # Because the flat edge cannot be seen in a stacked cell, and the rail
    # cannot say how long — so the span says it, the way the agenda does.
    it "carries the whole span on every day of it" do
      expect(chips.map { |chip| chip.first("[data-slot=event-calendar-day-span]").text })
        .to all(eq("Aug 06 – Aug 08"))
    end
  end

  # The first band's rows are held open across a week so a crossing job starts
  # at the same row in every cell. A day with no crossing job is not part of any
  # band, though, and reserving there bought an empty row and nothing else — a
  # Monday with eleven jobs and no fit-out opened on a gap.
  describe "a held row in a workload cell" do
    subject(:cells) do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), reading: :workload, group: :events, week_starts_on: 1,
        events: [ { title: "Depot closed", starts_at: Date.new(2026, 8, 6) },
                  { title: "Fit-out", starts_at: Date.new(2026, 8, 4), ends_at: Date.new(2026, 8, 7) },
                  { title: "Standup", starts_at: Time.zone.local(2026, 8, 3, 9) } ]
      ))
      ->(day) { page.first("[data-slot=event-calendar-day][data-day='2026-08-0#{day}']") }
    end

    it "holds one where a crossing job needs the row above it" do
      expect(cells.call(4).all("[data-slot=event-calendar-day-held]", visible: :all).size).to eq(1)
    end

    it "holds none on a day with nothing to align" do
      expect(cells.call(3).all("[data-slot=event-calendar-day-held]", visible: :all)).to be_empty
    end
  end

  # The day the toolbar's period switch asks for, and what the agenda was
  # always going to become. It inherits the hours reading because a day is
  # where that axis finally has room — the same twenty-four hours that were a
  # twenty-eighth of a page in a month are the whole width here.
  describe "the daily reading" do
    def day(showing)
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), reading: :daily,
        showing:, window: (7..19),
        events: [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 4, 9) },
                  { title: "Stock take", starts_at: Date.new(2026, 8, 4) } ]
      ))
      page
    end

    def option_values(showing)
      day(showing).all("[data-slot=dropdown-menu-radio-item]", visible: :all).map { |item| item["data-value"] }
    end

    # Below `lg` the axis is wider than a phone and the grid scrolls sideways,
    # and nothing in it takes focus: without a tab stop of its own, the hours
    # past the edge need a pointer.
    it "makes the scrolling timeline a named region the keyboard can reach", :aggregate_failures do
      grid = day(:both).find("[data-slot=event-calendar-grid]")

      expect(grid["tabindex"]).to eq("0")
      expect(grid["role"]).to eq("region")
      expect(grid["aria-label"]).to eq("Hours of the day")
      expect(grid["class"].split).to include("focus-visible:ring-[3px]", "focus-visible:ring-ring/50")
    end

    # The Italian is the dummy app's, `test/dummy/config/locales/it.yml`.
    it "names the region in the host's language" do
      expect(I18n.with_locale(:it) { day(:axis) }.find("[data-slot=event-calendar-grid]")["aria-label"])
        .to eq("Ore del giorno")
    end

    # The shape is `Hours`'s and this inherits it, so a `shape:` a host passed
    # was being *drawn* and could not be changed — the panel showed the period,
    # the halves and the grouping, and never it. It belongs exactly where the
    # panel's own rule puts every other question: where there is something for
    # it to decide, which is wherever there is an axis.
    it "offers the shape exactly where there is an axis to shape", :aggregate_failures do
      expect(option_values(:both)).to include("chips", "bars")
      expect(option_values(:axis)).to include("chips", "bars")
      expect(option_values(:agenda)).not_to include("chips")
      expect(option_values(:agenda)).not_to include("bars")
    end

    it "titles itself with the day, not the month" do
      expect(day(:both).first("[data-slot=event-calendar-title]").text).to eq("Tuesday, August 4")
    end

    # Each half answers a question the other cannot: the axis says *when* the
    # day is busy and has no room for a name, the list says *what* each job is
    # and cannot show a gap.
    it "draws the halves it is asked for", :aggregate_failures do
      expect(day(:both)).to have_css("[data-slot=event-calendar-ruler]")
        .and have_css("[data-slot=event-calendar-agenda]")
      expect(day(:axis)).to have_no_css("[data-slot=event-calendar-agenda]", visible: :all)
      expect(day(:agenda)).to have_no_css("[data-slot=event-calendar-ruler]", visible: :all)
    end

    # The question a day actually gets asked is not "what is on" but "who is
    # where, and who is free at two" — so cut by operator it is a row each,
    # their jobs along the same hours, and the list below cut the same way and
    # in the same order, so whoever you found above you find again below.
    it "draws a row and a list section per operator, in one order", :aggregate_failures do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), reading: :daily,
        group: :assignees, window: (7..19),
        events: [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 4, 9),
                    assignees: [ "Ada Lovelace", "Grace Hopper" ] },
                  { title: "Callout", starts_at: Time.zone.local(2026, 8, 4, 14),
                    assignees: [ "Ada Lovelace" ] } ]
      ))

      expect(page.all("[data-slot=event-calendar-resource]").map { _1.text[/[A-Z][a-z]+ [A-Z][a-z]+/] })
        .to eq([ "Ada Lovelace", "Grace Hopper" ])
      expect(page.all("[data-slot=event-calendar-agenda-title]").map { _1.text[/[A-Z][a-z]+ [A-Z][a-z]+/] })
        .to eq([ "Ada Lovelace", "Grace Hopper" ])
    end

    # A job with two people on it is on both their rows, because both are on it.
    it "puts a shared job on every row it belongs to" do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), reading: :daily,
        group: :assignees, showing: :axis, window: (7..19),
        events: [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 4, 9),
                    assignees: [ "Ada Lovelace", "Grace Hopper" ] } ]
      ))

      expect(page.all("[data-slot=event-calendar-day-item]").size).to eq(2)
    end

    it "steps a day at a time, not a month" do
      expect(day(:both).first("[aria-label='Go to the Previous Day']")).to be_present
    end

    # `agenda_body:` lets the host draw under each row. The row then opens with
    # the grid's chip, as a heading, and is no longer a link, so the body may
    # hold links.
    describe "with the host's body under each row" do
      def listed(**options)
        render_inline(described_class.new(
          month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), reading: :daily, showing: :agenda,
          events: [ { id: 7, title: "Fit-out", starts_at: Time.zone.local(2026, 8, 4, 9), url: "/jobs/7" } ],
          **options
        ))
        page
      end

      let(:body) { ->(event) { "<a href='/files/#{event.id}'>Plan</a>".html_safe } }

      it "draws the chip and the host's body in a plain item", :aggregate_failures do
        item = listed(agenda_body: body).find("[data-slot=event-calendar-agenda-item]")

        expect(item).to have_css("[data-slot=event-calendar-day-item]", text: "Fit-out")
        expect(item).to have_css("[data-slot=event-calendar-agenda-body] a[href='/files/7']", text: "Plan")
        expect(item).to have_no_css("[data-slot=event-calendar-agenda-row]")
      end

      it "makes the chip a heading that opens nothing, the body being the way in", :aggregate_failures do
        item = listed(agenda_body: body, event_popover: true).find("[data-slot=event-calendar-agenda-item]")

        expect(item).to have_css("div[data-slot=event-calendar-day-item]", text: "Fit-out")
        expect(item).to have_no_css("a[data-slot=event-calendar-day-item], [data-slot=popover-trigger]")
      end

      it "keeps the chip that opens on a row the host left empty" do
        item = listed(agenda_body: ->(_) { }, event_popover: true).find("[data-slot=event-calendar-agenda-item]")

        expect(item).to have_css("a[data-slot=event-calendar-day-item][href='/jobs/7']")
      end

      it "keeps the row a link without it" do
        expect(listed.find("[data-slot=event-calendar-agenda-row]")["href"]).to eq("/jobs/7")
      end

      it "escapes a body that does not say it is safe" do
        expect(listed(agenda_body: ->(_) { "<b>x</b>" }).find("[data-slot=event-calendar-agenda-body]").text)
          .to eq("<b>x</b>")
      end

      it "puts the host's header in place of the date and the count", :aggregate_failures do
        title = listed(agenda_header: ->(date) { "Summary of #{date.day}" }).find("[data-slot=event-calendar-agenda-title]")

        expect(title.text).to eq("Summary of 4")
        expect(listed(agenda_header: ->(_) { }).find("[data-slot=event-calendar-agenda-title]").text)
          .to include("Tuesday, August 4")
      end
    end
  end

  # `**attributes` is `{...props}`: `id:`, `title:`, `href:` and the rest reach
  # the element untouched, which is the whole point of the bag. But a keyword a
  # *reading* owns, arriving at one that does not, was forwarded the same way —
  # so `reading: :auto, group: :events` rendered `group="events"`, an attribute
  # HTML has no idea what to do with.
  # A checkbox in the options panel, under the grouping — no longer a toggle on
  # the toolbar, whose pressed state read either way.
  describe "Show all events" do
    def item(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload, **options))
      painted.at_css("[data-slot=dropdown-menu-content] [role=menuitemcheckbox]")
    end

    it "is a checkbox in the panel and no button on the toolbar", :aggregate_failures do
      expect(item.text.strip).to eq("Show all events")
      expect(item["aria-checked"]).to eq("false")
      expect(item["data-action"]).to include("shadcn--dropdown-menu#select", "shadcn--event-calendar#showAll")
      expect(painted.css("[data-slot=event-calendar-nav] [aria-pressed]").map { |item| item.text.squish })
        .not_to include(a_string_matching(/Show all/))
    end

    it "is ticked while every chip is shown" do
      expect(item(show_all: true)["aria-checked"]).to eq("true")
    end

    it "comes after the grouping, behind a separator" do
      item
      content = painted.at_css("[data-slot=dropdown-menu-content]").element_children

      expect(content.to_a.last(2).map { _1["data-slot"] }).to eq(%w[dropdown-menu-separator dropdown-menu-checkbox-item])
    end

    it "is a link to the other state with show_all_url:", :aggregate_failures do
      link = item(show_all: true, show_all_url: ->(all) { "/calendar?show_all=#{all}" })

      expect(link.name).to eq("a")
      expect(link["href"]).to eq("/calendar?show_all=false")
      expect(link["data-action"]).not_to include("showAll")
    end

    it "is in the week as rows and the day as rows too", :aggregate_failures do
      expect(item(reading: :weekly, arrangement: :rows)).to be_present
      expect(item(reading: :daily, showing: :rows, selected: Date.new(2026, 8, 4))).to be_present
    end
  end

  describe "a keyword meant for another reading" do
    subject(:root) do
      render_inline(described_class.new(
        month: Date.new(2026, 8, 1), reading: :auto, events: [],
        group: :events, show_all: true, group_url: ->(cut) { cut }, id: "cal", title: "A month"
      ))
      page.first("[data-slot=event-calendar]")
    end

    it "is namespaced rather than left as markup HTML cannot read", :aggregate_failures do
      expect(root["data-event-calendar-group"]).to eq("events")
      expect(root["group"]).to be_nil
    end

    # A `#<Proc>` in an attribute is noise with no reader.
    it "drops one whose value is a callback" do
      expect(root["data-event-calendar-group-url"]).to be_nil
    end

    # The bag still is the bag.
    it "leaves an ordinary prop alone", :aggregate_failures do
      expect(root["id"]).to eq("cal")
      expect(root["title"]).to eq("A month")
    end
  end

  describe "what the controller is handed" do
    let(:template) { Nokogiri::HTML5.fragment(fragment.at_css("template").inner_html) }

    # `#more` returns nothing when the calendar is not labelled, and the
    # prototype used to go through it — so a dense month shipped no "+N" and
    # the first navigation onto a month that overflowed threw on a null clone.
    context "when the month is too dense to name its events" do
      let(:options) { { events: forty_on_one_day } }

      before { render_inline(calendar) }

      it "still holds the shape a labelled month will need", :aggregate_failures do
        expect(root["data-labelled"]).to be_nil
        expect(template.at_css(%(*[data-slot="event-calendar-day-more"]))).not_to be_nil
      end
    end

    context "with the workload reading" do
      subject(:calendar) do
        described_class.new(month: Date.new(2026, 8, 1), reading: :workload, events: [
          { title: "Boiler service", starts_at: Time.zone.local(2026, 8, 1, 9),
            assignees: [ "Ada Lovelace" ] }
        ])
      end

      before { render_inline(calendar) }

      # It used to hand over a blank cell, because it handed one over at all:
      # the prototypes template shipped on every reading and this example
      # asserted the workload one carried nobody's name. Now the reading the
      # server draws whole ships neither the template nor the events, which is
      # 34 KB of a workload page that its own controller returned before
      # reading — and the strongest version of what this example was checking.
      it "hands the controller nothing to draw with", :aggregate_failures do
        expect(fragment.at_css("template[data-shadcn--event-calendar-target=prototypes]")).to be_nil
        expect(root["data-shadcn--event-calendar-events-value"]).to be_nil
      end

      # The controller re-derived this from density alone and stamped
      # `data-labelled` on a workload month, running both readings at once.
      it "tells the controller which reading it is" do
        expect(root["data-shadcn--event-calendar-reading-value"]).to eq("workload")
      end
    end
  end

  describe "the events that cross to the controller" do
    let(:options) do
      { events: [ { title: "Meeting", starts_at: Time.zone.local(2026, 8, 20, 10, 30), color: :blue } ] }
    end
    let(:crossed) { JSON.parse(root["data-shadcn--event-calendar-events-value"]).first }

    before { render_inline(calendar) }


    # The controller formats no times at all — `shadcn/dates.js` stops at dates
    # on purpose — so every one of them has to arrive already written.
    it "carries the time already formatted by I18n" do
      expect(crossed["time"]).to eq("10:30 AM")
    end

    it "carries the day it starts on as an ISO date" do
      expect(crossed["from"]).to eq("2026-08-20")
    end

    # Every key is paid for once per event, and a dense month is two thousand of
    # them. What can be worked out is left out, and `eventsValueChanged` fills
    # it back in on the far side.
    it "leaves out what the controller can work out", :aggregate_failures do
      expect(crossed).not_to have_key("to")
      expect(crossed).not_to have_key("meta")
      expect(crossed).not_to have_key("allDay")
      expect(crossed).not_to have_key("url")
    end

    # The array's own order is the packing order; `dayOrder` is the one a single
    # day is read in. The controller needs both and can derive neither.
    it "carries the reading order a day is listed in" do
      expect(crossed).to have_key("dayOrder")
    end

    # The fields an event can say are paid for only by the events that say
    # them: a host passing none of them ships the payload it always did.
    it "adds nothing for an event that says no more than it did" do
      expect(crossed.keys).to match_array(%w[dayOrder title color from time])
    end

    context "with an event whose host labels the flags and a status" do
      let(:options) do
        { events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 20, 9),
                      done: { label: "Service completed" }, attachment: { label: "Has a report" },
                      assignees: [ { name: "Grace Hopper", status: :done, label: "Grace signed" } ] } ] }
      end

      it "carries the labels beside the flags", :aggregate_failures do
        expect(crossed.values_at("done", "doneLabel", "attachment", "attachmentLabel"))
          .to eq([ true, "Service completed", true, "Has a report" ])
        expect(crossed["assignees"])
          .to eq([ { "name" => "Grace Hopper", "initials" => "GH", "status" => "done", "label" => "Grace signed" } ])
      end
    end

    context "with an event that says everything" do
      let(:options) do
        { events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 20, 9), color: "--chart-2",
                      url: "/e/1", subtitle: "Via Roma 12", description: "Flue check", done: true,
                      attachment: true,
                      assignees: [ "Ada Lovelace", { name: "Grace Hopper", image: "/g.png", status: :pending } ],
                      attributes: { data: { turbo_frame: "event", action: "shadcn--dialog#open" },
                                    aria: { describedby: "note" }, class: %w[ring-2 ring-ring],
                                    href: "/elsewhere", "data-slot": "x", hidden: false } } ] }
      end

      it "carries exactly the keys it said" do
        expect(crossed.keys).to match_array(%w[dayOrder title color from time url colorProperty subtitle
                                               description done attachment assignees attributes])
      end

      it "carries the fields as the row draws them", :aggregate_failures do
        expect(crossed.values_at("color", "colorProperty", "subtitle", "description", "done", "attachment"))
          .to eq([ "host", "--chart-2", "Via Roma 12", "Flue check", true, true ])
        expect(crossed["assignees"]).to eq([
          { "name" => "Ada Lovelace", "initials" => "AL" },
          { "name" => "Grace Hopper", "initials" => "GH", "image" => "/g.png", "status" => "pending" }
        ])
      end

      # Flat, the way `tag` writes `data:` and `aria:` — the controller sets
      # attributes, it does not know Rails' nesting. What the row owns stays
      # the row's, as it does on the server.
      it "carries the attributes flat, without the ones the row owns" do
        expect(crossed["attributes"]).to eq(
          "data-action" => "shadcn--dialog#open", "data-turbo-frame" => "event",
          "aria-describedby" => "note", "class" => "ring-2 ring-ring"
        )
      end
    end

    # `setAttribute` throws on a name the browser rejects, and one throw is the
    # whole redraw. The server's row escapes such a name rather than dropping
    # it, so the payload carries it escaped the same way and the two agree.
    context "with an attribute name no element can carry" do
      let(:options) do
        { selected: Date.new(2026, 8, 20),
          events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 20, 9), url: "/e/1",
                      attributes: { "on click" => "x", "data-ok" => "1" } } ] }
      end

      it "carries the name as the server's row writes it", :aggregate_failures do
        expect(crossed["attributes"]).to eq("on_click" => "x", "data-ok" => "1")
        expect(parts("event-calendar-agenda-row").first["on_click"]).to eq("x")
      end
    end

    # With `day_url:` the agenda is the server's and no row is ever built in
    # the browser, so nothing only a row reads is worth shipping. The colour
    # still crosses: the bars and the marks are still redrawn.
    context "when the server owns the agenda" do
      let(:options) do
        { day_url: ->(day) { "/d/#{day}" },
          events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 20, 9), color: "--chart-2",
                      url: "/e/1", subtitle: "Via Roma 12", done: true, assignees: [ "Ada Lovelace" ],
                      attributes: { data: { turbo_frame: "event" } } } ] }
      end

      it "carries only what the month itself draws" do
        expect(crossed.keys).to match_array(%w[dayOrder title color from time url colorProperty])
      end
    end
  end

  # A move dispatches the host's own id, and an event has none unless the host
  # gave it one. These are the two halves of that: the identity travelling into
  # the DOM, and the render refusing to go on without it.
  describe "the row grip with the agenda as a drawer" do
    let(:events) { [ { id: "b", title: "Standup", starts_at: Time.zone.local(2026, 8, 20, 9, 0) } ] }

    def marks(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 20), events:,
                                        movable: true, **options))
      painted.css("[data-slot=event-calendar-agenda-mark]")
    end

    it "carries no grabRow action and no grip cursor in the drawer", :aggregate_failures do
      rows = marks(agenda: :drawer)
      expect(rows).not_to be_empty
      expect(rows.map { |mark| mark["data-action"] }).to all(be_nil)
      expect(rows.map { |mark| mark["class"] }).to all(satisfy { |klass| !klass.include?("cursor-grab") })
    end

    it "still carries both by default", :aggregate_failures do
      rows = marks
      expect(rows.map { |mark| mark["data-action"] }).to all(include("grabRow"))
      expect(rows.map { |mark| mark["class"] }).to all(include("cursor-grab"))
    end
  end

  describe "#movable" do
    let(:events) do
      [ { id: "a", title: "Conference", starts_at: Date.new(2026, 8, 19), ends_at: Date.new(2026, 8, 21) },
        { id: "b", title: "Standup", starts_at: Time.zone.local(2026, 8, 20, 9, 0) } ]
    end

    # Three siblings rather than a nest, because the middle one raises in `.new`:
    # a `before` that renders, shared with it, would take the error outside the
    # example's own block and fail it there.
    context "with an id on every event" do
      let(:options) { { events:, selected: Date.new(2026, 8, 20), movable: true } }

      before { render_inline(calendar) }

      it "names the event on every bar and every agenda row", :aggregate_failures do
        expect(parts("event-calendar-event").map { |bar| bar["data-event-id"] }).to eq(%w[a b])
        expect(parts("event-calendar-agenda-item").map { |row| row["data-event-id"] }).to eq(%w[a b])
      end

      it "offers a grip on every bar and a tab stop on every row", :aggregate_failures do
        expect(parts("event-calendar-event-grip").size).to eq(parts("event-calendar-event").size)
        expect(parts("event-calendar-agenda-item").map { |row| row["tabindex"] }).to all(eq("0"))
        expect(parts("event-calendar-agenda-mark").map { |mark| mark["class"] })
          .to all(include("cursor-grab"))
      end

      it "crosses the switch to the controller" do
        expect(painted.at_css("[data-slot=event-calendar]")["data-shadcn--event-calendar-movable-value"])
          .to eq("true")
      end
    end

    # The `<li>` was the tab stop and the `<a>` inside it another: two stops
    # for one row, and Enter on the outer one did nothing. With a url the link
    # is the one stop — Enter is the link's, Space still picks the row up.
    context "with an event that has a url" do
      let(:options) do
        { events: [ events.first.merge(url: "/e/a"), events.last ], selected: Date.new(2026, 8, 20),
          movable: true }
      end

      before { render_inline(calendar) }

      it "makes the link the row's one tab stop", :aggregate_failures do
        linked, plain = parts("event-calendar-agenda-item").to_a
        expect(linked["tabindex"]).to be_nil
        expect(linked.at_css("a[href='/e/a']")).not_to be_nil
        expect(plain["tabindex"]).to eq("0")
      end
    end

    context "with an event carrying no id" do
      let(:options) do
        { events: [ { title: "Nameless", starts_at: Date.new(2026, 8, 20) } ], movable: true }
      end

      it "says which event, rather than moving nothing" do
        expect { described_class.new(month: Date.new(2026, 8, 1), **options) }
          .to raise_error(ArgumentError, /Nameless/)
      end
    end

    context "without movable" do
      let(:options) { { events:, selected: Date.new(2026, 8, 20) } }

      before { render_inline(calendar) }

      it "writes no identity at all" do
        expect(parts("event-calendar-event").map { |bar| bar["data-event-id"] }).to all(be_nil)
      end

      it "offers nothing to take hold of", :aggregate_failures do
        expect(parts("event-calendar-event-grip")).to be_empty
        expect(parts("event-calendar-agenda-item").map { |row| row["tabindex"] }).to all(be_nil)
        expect(parts("event-calendar-agenda-mark").map { |mark| mark["class"] }.join)
          .not_to include("cursor-grab")
      end
    end
  end

  describe "the weekly reading" do
    let(:options) do
      { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19),
        events: [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 5, 9) } ] }
    end

    before { render_inline(calendar) }

    it "hands over to its own class" do
      expect(described_class.new(month: Date.new(2026, 8, 1), **options))
        .to be_a(Shadcn::EventCalendar::Weekly::Component)
    end

    it "draws the seven days of the week holding the selection", :aggregate_failures do
      expect(parts("event-calendar-day").size).to eq(7)
      expect(parts("event-calendar-day").map { |cell| cell["data-day"] }.first).to eq("2026-08-03")
      expect(parts("event-calendar-day").map { |cell| cell["role"] }).to all(eq("listitem"))
    end

    it "titles itself with the span, not the month" do
      expect(parts("event-calendar-title").first.text).to eq("3 – 9 August 2026")
    end

    # The week's views on the toolbar's switch, as the month's.
    it "asks how to show the week on the switch, offering rows and the timeline", :aggregate_failures do
      switch = parts("event-calendar-view-switch").first

      expect(switch["aria-label"]).to eq("Show the week as")
      expect(switch.css("[data-value]").map { |item| item["data-value"] }).to eq(%w[rows hours])
    end

    it "presses the timeline on the switch and checks the week in the panel", :aggregate_failures do
      checked = painted.css("[data-slot=dropdown-menu-radio-item][data-state=checked]")
                       .map { |item| item["data-value"] }
      current = parts("event-calendar-view-switch").first.at_css("[aria-pressed=true]")

      expect(checked).to include("weekly")
      expect(current["data-value"]).to eq("hours")
    end

    context "with a week that crosses a month" do
      let(:options) { { reading: :weekly, selected: Date.new(2026, 8, 31), window: (7..19) } }

      it "says both months" do
        expect(parts("event-calendar-title").first.text).to eq("31 August – 6 September 2026")
      end
    end

    # The one span where saying the year once is wrong: written only at the
    # end, it puts 28 December in the year that follows it.
    context "with a week that crosses a year" do
      subject(:calendar) { described_class.new(month: Date.new(2026, 12, 1), **options) }

      let(:options) { { reading: :weekly, selected: Date.new(2026, 12, 31), window: (7..19) } }

      it "says both years" do
        expect(parts("event-calendar-title").first.text).to eq("28 December 2026 – 3 January 2027")
      end
    end

    context "with a selection the month does not contain" do
      let(:options) { { reading: :weekly, selected: Date.new(2026, 9, 20), window: (7..19) } }

      it "falls back to the first week of the grid rather than raising" do
        expect(parts("event-calendar-day").map { |cell| cell["data-day"] }.first)
          .to eq("2026-07-27")
      end
    end
  end

  # The week drawn as the month's rows: the workload reading's row for each of
  # the seven days, asked for with `arrangement: :rows`. The timeline stays what
  # `reading: :weekly` alone draws.
  describe "the weekly reading, as rows" do
    let(:fit_out) do
      { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 5, 9), assignees: [ "Ada Lovelace" ] }
    end
    let(:options) do
      { reading: :weekly, arrangement: :rows, selected: Date.new(2026, 8, 5), events: [ fit_out ] }
    end

    def render_with(**changed)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), **options, **changed))
    end

    def root = painted.at_css("[data-slot=event-calendar]")

    def days = parts("event-calendar-day").map { |cell| cell["data-day"] }

    it "hands over to its own class, and only for rows", :aggregate_failures do
      expect(described_class.new(month: Date.new(2026, 8, 1), **options))
        .to be_a(Shadcn::EventCalendar::WeeklyRows::Component)
      expect(described_class.new(month: Date.new(2026, 8, 1), **options, arrangement: :auto))
        .to be_a(Shadcn::EventCalendar::Weekly::Component)
      expect(described_class.new(month: Date.new(2026, 8, 1), **options, arrangement: :bogus))
        .to be_a(Shadcn::EventCalendar::Weekly::Component)
    end

    # A host never names the subclass, but nothing stops one: built directly,
    # it must still be the rows rather than handing itself back to the
    # timeline because `reading: :weekly` alone means the timeline.
    it "stays itself when built directly", :aggregate_failures do
      expect(Shadcn::EventCalendar::WeeklyRows::Component.new(month: Date.new(2026, 8, 1), reading: :weekly))
        .to be_a(Shadcn::EventCalendar::WeeklyRows::Component)
      expect(Shadcn::EventCalendar::WeeklyRows::Component.new(month: Date.new(2026, 8, 1), reading: :weekly,
                                                              arrangement: :auto))
        .to be_a(Shadcn::EventCalendar::WeeklyRows::Component)
    end

    # A host flipping the view off `params` hands over a string.
    it "takes the arrangement as a string" do
      expect(described_class.new(month: Date.new(2026, 8, 1), **options, arrangement: "rows"))
        .to be_a(Shadcn::EventCalendar::WeeklyRows::Component)
    end

    it "draws the seven days as rows, forced at every width", :aggregate_failures do
      render_with

      expect(days).to eq(%w[2026-08-03 2026-08-04 2026-08-05 2026-08-06 2026-08-07 2026-08-08 2026-08-09])
      expect(parts("event-calendar-day").map { |cell| cell["role"] }).to all(eq("listitem"))
      expect(root["data-arrangement"]).to eq("rows")
      expect(parts("event-calendar-weekdays")).to be_empty
      expect(parts("event-calendar-ruler")).to be_empty
    end

    it "titles itself with the span and checks rows on the panel", :aggregate_failures do
      render_with

      expect(parts("event-calendar-title").first.text).to eq("3 – 9 August 2026")
      expect(parts("dropdown-menu-trigger").first.text.squish).to eq("Weekly · Rows · By event")
    end

    it "groups by event by default" do
      render_with

      expect(parts("event-calendar-day-item").size).to eq(1)
    end

    it "groups by assignee when asked" do
      render_with(group: :assignees)

      expect(parts("event-calendar-day-assignee").first.text).to include("Ada Lovelace")
    end

    it "steps a week through month_url" do
      render_with(month_url: ->(date) { "/m/#{date.iso8601}" })

      expect(painted.at_css("[aria-label='Go to the Next Week']")["href"]).to eq("/m/2026-08-12")
    end

    # A native tooltip on the whole chip opened over the faces' names and the
    # "+n" Tooltip, saying a title the popover says anyway.
    it "puts no native tooltip on a chip", :aggregate_failures do
      render_with
      expect(parts("event-calendar-day-item")).not_to be_empty
      expect(painted.css("[data-slot=event-calendar-day-item][title]")).to be_empty
    end

    it "keeps the day list under the week, with the event's link", :aggregate_failures do
      render_with(day_url: ->(day) { "/d/#{day}" }, events: [ fit_out.merge(url: "/e/1") ])

      expect(parts("event-calendar-agenda")).not_to be_empty
      expect(parts("event-calendar-agenda-row").first["href"]).to eq("/e/1")
    end

    # The timeline's keywords on a rows week: a host flipping one param keeps
    # the others, and they must neither raise nor leak onto the element.
    #
    # They take the path every unread reading keyword takes: namespaced into a
    # `data-event-calendar-*` attribute, and a callable dropped rather than
    # stringified into a `#<Proc>`.
    it "ignores the timeline's keywords", :aggregate_failures do
      expect { render_with(window: (7..19), shape: :bars, shape_url: ->(form) { form }) }.not_to raise_error

      expect(root["data-event-calendar-window"]).to eq("7..19")
      expect(root["data-event-calendar-shape"]).to eq("bars")
      expect(root.attributes.keys).not_to include("window", "shape", "shape_url", "data-event-calendar-shape-url")
    end

    # The panel's hooks are the readings' own business, private on the base
    # class, and a week that made them public put them in a host's API.
    it "keeps the panel's hooks private, as the week's timeline and the day do", :aggregate_failures do
      hooks = %i[period cell_role view_choices view_heading]
      calendars = [ { reading: :weekly, arrangement: :rows }, { reading: :weekly }, { reading: :daily } ]

      calendars.each do |reading|
        calendar = described_class.new(month: Date.new(2026, 8, 1), **reading)
        expect(hooks.select { |hook| calendar.respond_to?(hook) }).to be_empty, reading.inspect
      end
    end

    it "draws a week that crosses a month with the next month's days outside", :aggregate_failures do
      render_with(selected: Date.new(2026, 8, 31))

      expect(days).to eq(%w[2026-08-31 2026-09-01 2026-09-02 2026-09-03 2026-09-04 2026-09-05 2026-09-06])
      expect(parts("event-calendar-day").to_a.last(6).map { |cell| cell["data-outside"] }).to all(eq("true"))
    end

    context "with a day busier than the cap" do
      let(:busy) do
        Array.new(5) { |index| { title: "Job #{index}", starts_at: Time.zone.local(2026, 8, 5, 8 + index) } }
      end

      it "shows three and counts the rest", :aggregate_failures do
        render_with(events: busy)

        expect(parts("event-calendar-day-item").size).to eq(3)
        expect(parts("event-calendar-day-rest").first.text).to eq("+2")
      end

      it "shows them all when asked" do
        render_with(events: busy, show_all: true)

        expect(parts("event-calendar-day-item").size).to eq(5)
      end

      # The person's own limit, from their preferences: a number of chips
      # before the "+N", with "Show all" still the toggle past it.
      it "shows as many as the host's limit says, and counts the rest", :aggregate_failures do
        render_with(events: busy, max_chips: 4)

        expect(parts("event-calendar-day-item").size).to eq(4)
        expect(parts("event-calendar-day-rest").first.text).to eq("+1")
      end

      it "keeps the limit at one at least" do
        render_with(events: busy, max_chips: 0)

        expect(parts("event-calendar-day-item").size).to eq(1)
      end
    end
  end

  # The panel used to decide the checked period with `(name == :daily) ==
  # daily?`, which says "there are two of these" in a comparison rather than in
  # a list. Asserted per reading, because the reading is what answers it.
  #
  # `data-state`, not `data-checked`: that is what `DropdownMenu::RadioItem`
  # writes, and a selector for the other one finds nothing and passes.
  describe "#period" do
    def checked_period(options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), **options))

      periods = described_class::PERIODS.map(&:to_s)
      painted.css("[data-slot=dropdown-menu-radio-item][data-state=checked]")
             .map { |item| item["data-value"] }
             .find { |value| periods.include?(value) }
    end

    # The readings that have a panel at all: it is a `reading_control`, and the
    # events reading declares none — a plain month renders no trigger and no
    # items, so asking it which period is checked has no answer rather than a
    # wrong one.
    it "is the month's for every monthly reading", :aggregate_failures do
      expect(checked_period(reading: :workload)).to eq("monthly")
      expect(checked_period(reading: :hours)).to eq("monthly")
    end

    it "is nothing at all for a reading with no panel" do
      expect(checked_period({})).to be_nil
    end

    it "is the day's for the daily reading" do
      expect(checked_period(reading: :daily)).to eq("daily")
    end

    it "is the week's for the weekly reading" do
      expect(checked_period(reading: :weekly)).to eq("weekly")
    end
  end

  # A phone is narrower than the controls a reading puts in the toolbar: the
  # day's measured 406px of nav against 342px of header at 390px wide, and the
  # page scrolled sideways. What keeps it inside is these classes, so they are
  # what is pinned; the widths themselves are measured in the browser, in
  # `spec/system/event_calendar_spec.rb`.
  # A host whose people never want bars: one shape offered is that shape every
  # time, and nothing on the toolbar names either.
  # The views a host offers. The panel and the dialog narrow to them; what is
  # drawn is still the host's `reading:`.
  describe "#views" do
    def panel_values(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), **options))
      painted.css("[data-slot=dropdown-menu-radio-item]").map { |item| item["data-value"] }
    end

    # The views of the period drawn sit on the toolbar's switch.
    def switch_values = painted.css("[data-slot=event-calendar-view-switch] [data-value]").map { |item| item["data-value"] }

    def headings = painted.css("[data-slot=dropdown-menu-label]").map { |label| label.text.strip }

    it "offers only the views given, in the gem's order", :aggregate_failures do
      expect(panel_values(reading: :workload, views: %i[rows grid hours]).first(3)).to eq(%w[monthly weekly daily])
      expect(switch_values).to eq(%w[grid rows hours])
    end

    it "stops asking the view of a month left with one" do
      panel_values(reading: :workload, views: [ :grid ])

      expect(headings).not_to include("Show the month as")
    end

    it "drops the week when no view is left for it" do
      expect(panel_values(reading: :workload, views: [ :grid ])).not_to include("weekly")
    end

    it "stops asking the week's view when it has one" do
      expect(panel_values(reading: :weekly, views: %i[grid hours])).not_to include("rows", "hours")
    end

    it "ignores unknown names, and none left is every view", :aggregate_failures do
      expect(panel_values(reading: :workload, views: %i[timeline])).to include("weekly", "daily")
      expect(switch_values).to eq(%w[grid rows hours])
    end

    it "tells the dialog's period which view it is drawn in when it has one", :aggregate_failures do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload, views: %i[grid hours],
                                        preferences: :host, preferences_save_url: "/prefs"))
      period = ->(name) { painted.at_css(%(form [role=radio][data-value="#{name}"])) }

      expect(period.call("weekly")["data-preferences-view"]).to eq("hours")
      expect(period.call("monthly")["data-preferences-view"]).to be_nil
      expect(painted.css("form [role=radio][data-value=rows]")).to be_empty
    end

    # The month is the one period left, so the dialog asks none and sends it.
    it "starts the dialog on an offered set when the reading draws one that is not" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :hours, views: %i[grid],
                                        preferences: :host, preferences_save_url: "/prefs"))

      expect(painted.at_css(%(form input[name="preferences[period]"]))["value"]).to eq("monthly")
    end
  end

  # The month cut by person (`reading: :workload, group: :assignees`): a chip
  # per operator with their day's count.
  describe "the month by person" do
    let(:events) do
      %w[Ada Bea Cleo Dora Edna].map do |name|
        { title: "Job for #{name}", starts_at: Time.zone.local(2026, 8, 4, 9), assignees: [ { name: } ] }
      end
    end

    def render_month(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload, group: :assignees,
                                        events:, **options))
    end

    def day_four = painted.at_css("[data-slot=event-calendar-day][data-day='2026-08-04']")

    def card_of(chip) = JSON.parse(chip["data-event-calendar-person-card"])

    def cards_on(date)
      painted.css("[data-day='#{date}'] [data-event-calendar-person-card]").to_h { |chip| [ chip["data-person"], card_of(chip) ] }
    end

    # The grid's cap counts the ones it leaves out: it used to count them all.
    it "counts only the operators the grid leaves out", :aggregate_failures do
      render_month(max_chips: 3)

      expect(day_four.css("[data-slot=event-calendar-day-assignee]").size).to eq(3)
      expect(day_four.at_css("[data-slot=event-calendar-day-rest]").text).to eq("+2")
    end

    it "draws no count when every operator is on show" do
      render_month(max_chips: 5)

      expect(day_four.at_css("[data-slot=event-calendar-day-rest]")).to be_nil
    end

    # `chip_limit: false`: no cap, and no "All events" to lift one.
    it "shows every operator without a cap, and offers no show-all", :aggregate_failures do
      render_month(chip_limit: false, max_chips: 3, show_all: false)

      expect(day_four.css("[data-slot=event-calendar-day-assignee]").size).to eq(5)
      expect(day_four.at_css("[data-slot=event-calendar-day-rest]")).to be_nil
      expect(painted.css("[role=menuitemcheckbox]").map(&:text).map(&:squish))
        .not_to include(I18n.t("shadcn_view_component.event_calendar.group.show_all"))
    end

    # In rows every operator is drawn, on two lines that scroll sideways.
    it "shows every operator in rows, with no count", :aggregate_failures do
      render_month(arrangement: :rows, max_chips: 3)

      expect(day_four.css("[data-slot=event-calendar-day-assignee]").size).to eq(5)
      expect(day_four.at_css("[data-slot=event-calendar-day-rest]")).to be_nil
    end

    it "gives a free chip the card, and every card the person's link", :aggregate_failures do
      render_month(arrangement: :rows, roster: %w[Ada Zoe], person_url: ->(person) { "/people/#{person.name}" })

      cards = cards_on("2026-08-04")
      expect(painted.at_css("[data-day='2026-08-04'] [data-person=Zoe]")["title"]).to be_nil
      expect(cards["Zoe"]).to eq("name" => "Zoe", "url" => "/people/Zoe", "jobs" => [], "free" => true)
      expect(cards["Ada"]).to include("url" => "/people/Ada", "free" => false)
    end

    it "gives a person's phone to their card; none for a person without", :aggregate_failures do
      render_month(arrangement: :rows, roster: %w[Ada Zoe],
                   person_phone: ->(person) { "+39 333 123 4567" if person.name == "Zoe" })

      cards = cards_on("2026-08-04")
      expect(cards["Zoe"]["phone"]).to eq("+39 333 123 4567")
      expect(cards["Ada"]).not_to have_key("phone")
    end

    it "draws one card for the whole month, with the pieces the chips fill", :aggregate_failures do
      render_month(arrangement: :rows, roster: %w[Ada Zoe], person_url: ->(person) { "/people/#{person.name}" })

      card = painted.css("[data-slot=event-calendar-day-assignee-jobs]")
      expect(card.size).to eq(1)
      expect(card.first.parent["data-controller"]).to eq("shadcn--event-calendar-person-card")
      expect(card.first["class"]).to include("bg-foreground")
      expect(card.first.text).to include("Not assigned to any job", "Open profile")
      expect(Nokogiri::HTML5.fragment(rendered_content.to_s)
               .css("[data-slot=event-calendar-day-assignee-jobs] template").size).to eq(2)
    end

    it "draws no card when no chip opens one" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload, events:))

      expect(painted.at_css("[data-slot=event-calendar-day-assignee-jobs]")).to be_nil
    end

    # Every chip names its person for the hover that marks theirs across the
    # month (`event-calendar#markPerson`), busy and free alike.
    it "names the person on every chip, busy and free" do
      render_month(arrangement: :rows, roster: %w[Ada Zoe])

      names = painted.css("[data-day='2026-08-04'] [data-slot=event-calendar-day-assignee]").map { |chip| chip["data-person"] }
      expect(names).to include("Ada", "Zoe")
    end

    # A busy chip opens a blue card of the person's jobs that day, each a
    # link: the host's `job_url:`, or the event's own `url`.
    it "lists a person's jobs of the day as links in a blue hover card", :aggregate_failures do
      events.replace([
                       { title: "Late", subtitle: "Bianchi", starts_at: Time.zone.local(2026, 8, 4, 15), url: "/jobs/2",
                         assignees: [ "Ada" ] },
                       { title: "Early", subtitle: "Rossi", starts_at: Time.zone.local(2026, 8, 4, 8), url: "/jobs/1",
                         assignees: %w[Ada Bea] }
                     ])
      render_month(arrangement: :rows, job_url: ->(event, day) { "/calendar?date=#{day}&open=#{event.url}" })

      expect(cards_on("2026-08-04")["Ada"]["jobs"]).to eq([
        [ "08:00", "Rossi", "/calendar?date=2026-08-04&open=/jobs/1" ],
        [ "15:00", "Bianchi", "/calendar?date=2026-08-04&open=/jobs/2" ]
      ])
    end

    # The roster's people on no job of a working day close its list, dashed
    # and with no number; not who is away, not on a weekend.
    context "with a roster" do
      let(:roster) { %w[Ada Bea Cleo Dora Edna Fay Gia] }

      def chips_on(date)
        painted.css("[data-slot=event-calendar-day][data-day='#{date}'] [data-slot=event-calendar-day-assignee]")
      end

      it "lists the free ones after the busy ones, dashed and with no number", :aggregate_failures do
        render_month(arrangement: :rows, roster:)

        chips = chips_on("2026-08-04")
        expect(chips.map { |chip| chip.css("span").last.text }.last(2)).to eq(%w[Fay Gia])
        expect(chips.last["data-free"]).to eq("true")
        expect(chips.last["class"]).to include("border-dashed")
        expect(chips.first["data-free"]).to be_nil
      end

      it "leaves out who marks the day's head" do
        events << { title: "Ferie", starts_at: Date.new(2026, 8, 4), placement: :head, assignees: [ { name: "Fay" } ] }
        render_month(arrangement: :rows, roster:)

        expect(chips_on("2026-08-04").map { |chip| chip.css("span").last.text }).not_to include("Fay")
      end

      it "lists everyone free on a quiet working day, and nobody on a weekend", :aggregate_failures do
        render_month(arrangement: :rows, roster:)

        expect(chips_on("2026-08-05").size).to eq(7)
        expect(chips_on("2026-08-08")).to be_empty
      end
    end

    # A day with one of their jobs still pending says so on the face,
    # whichever job comes first.
    it "marks the face pending when any of the person's jobs of the day is" do
      render_inline(described_class.new(
                      month: Date.new(2026, 8, 1), reading: :workload, group: :assignees,
                      events: [
                        { title: "Signed", starts_at: Time.zone.local(2026, 8, 4, 8),
                          assignees: [ { name: "Ada", status: :done } ] },
                        { title: "Pending", starts_at: Time.zone.local(2026, 8, 4, 10),
                          assignees: [ { name: "Ada", status: :pending } ] }
                      ]
                    ))

      face = day_four.at_css("[data-slot=event-calendar-day-assignee] [data-status]")
      expect(face["data-status"]).to eq("pending")
    end

    # The face every other chip wears, the `Assignee` tag.
    it "wears the calendar's face on each chip" do
      render_month

      face = day_four.at_css("[data-slot=event-calendar-day-assignee] [data-slot=avatar]")
      expect(face["class"]).to include("rounded-xs")
    end
  end

  # The day as one of the week's rows: `reading: :daily, showing: :rows`.
  describe "the day as rows" do
    let(:events) do
      Array.new(5) do |index|
        { title: "Job #{index + 1}", starts_at: Time.zone.local(2026, 8, 4, 8 + index), assignees: [ { name: "Ada" } ] }
      end
    end

    def render_day(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), reading: :daily,
                                        showing: :rows, events:, views: { daily: %i[rows hours] }, **options))
    end

    def panel_values = painted.css("[data-slot=dropdown-menu-radio-item]").map { |item| item["data-value"] }

    it "is the workload's row for that day, with no clock", :aggregate_failures do
      render_day

      expect(parts("event-calendar-day").map { |day| day["data-day"] }).to eq([ "2026-08-04" ])
      expect(parts("event-calendar-day-item").size).to eq(3)
      expect(parts("event-calendar-day-rest").map { |rest| rest.text.strip }).to eq([ "+2" ])
      expect(parts("event-calendar-ruler")).to be_empty
    end

    it "takes the chip limit" do
      render_day(max_chips: 4)

      expect(parts("event-calendar-day-item").size).to eq(4)
    end

    it "takes Show all" do
      render_day(show_all: true)

      expect(parts("event-calendar-day-item").size).to eq(5)
    end

    it "asks the day rows or its timeline, rows checked" do
      render_day

      expect(panel_values.first(7)).to eq(%w[monthly weekly daily rows axis agenda both])
    end

    it "links each answer through showing_url" do
      render_day(showing_url: ->(half) { "/day?showing=#{half}" })
      links = painted.css("a[data-slot=dropdown-menu-radio-item]").to_h { |item| [ item["data-value"], item["href"] ] }

      expect(links).to include("rows" => "/day?showing=rows", "axis" => "/day?showing=axis")
    end

    it "steps a day, as the timeline does" do
      render_day(month_url: ->(date) { "/m/#{date}" })

      expect(painted.css("[data-slot=event-calendar-nav] a").map { |link| link["href"] }).to include("/m/2026-08-03", "/m/2026-08-05")
    end

    it "is not asked what it shows when it is the day's only view" do
      render_day(views: { daily: %i[rows] })

      expect(panel_values).not_to include("rows", "axis")
    end

    it "is not offered on a day's timeline unless views: names it" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), reading: :daily))

      expect(panel_values).to include("axis", "both").and(satisfy { |values| !values.include?("rows") })
    end

    it "offers rows on the day's timeline when views: names it" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), selected: Date.new(2026, 8, 4), reading: :daily,
                                        views: %i[grid rows hours]))

      expect(panel_values).to include("rows", "axis")
    end

    it "is saved as a day showing rows, with its chip limit" do
      render_day(max_chips: 7, preferences: :host, preferences_save_url: "/prefs")
      root = painted.at_css("[data-controller~='shadcn--event-calendar']")

      expect(root["data-shadcn--event-calendar-preferences-current-value"])
        .to eq("preferences[period]=daily&preferences[showing]=rows&preferences[group]=events&preferences[max_chips]=7")
    end
  end

  # The badge counting a day's events, and on a day by assignee each person's.
  # It is also what carries the heat ramp, so off means no ramp either.
  describe "#counts" do
    let(:events) do
      [ { title: "Fit-out", starts_at: Time.zone.local(2026, 8, 4, 9), ends_at: Time.zone.local(2026, 8, 4, 11),
          assignees: [ { name: "Ada" } ] },
        { title: "Survey", starts_at: Time.zone.local(2026, 8, 4, 13), ends_at: Time.zone.local(2026, 8, 4, 14),
          assignees: [ { name: "Ada" } ] } ]
    end

    readings = {
      "the workload month" => { reading: :workload },
      "the month's timeline" => { reading: :hours },
      "the week as rows" => { reading: :weekly, arrangement: :rows },
      "the week's timeline" => { reading: :weekly },
      "the day by assignee" => { reading: :daily, group: :assignees }
    }

    readings.each do |name, reading|
      context "with #{name}" do
        let(:options) { reading.merge(selected: Date.new(2026, 8, 4), events:) }

        it "counts by default" do
          render_inline(calendar)

          expect(parts("event-calendar-day-count").map { |badge| badge.text.strip }).to include("2")
        end

        it "draws no count when asked not to, as Rails casts a boolean", :aggregate_failures do
          [ false, "false", "0" ].each do |off|
            render_inline(described_class.new(month: Date.new(2026, 8, 1), **options, counts: off))

            expect(parts("event-calendar-day-count")).to be_empty, off.inspect
          end
        end
      end
    end

    it "keeps the chips when the count goes" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload, events:, counts: false))

      expect(parts("event-calendar-day-item")).not_to be_empty
    end
  end

  describe "a host offering one shape" do
    let(:shown) do
      painted.css("[data-slot=dropdown-menu-radio-item]").map { |item| item["data-value"] } +
        painted.css("[data-slot=dropdown-menu-label], [data-slot=dropdown-menu-trigger]").map(&:text)
    end

    {
      "the month's timeline" => { reading: :hours },
      "the week's timeline" => { reading: :weekly },
      "the day" => { reading: :daily }
    }.each do |name, reading|
      context "with #{name}" do
        let(:options) { reading.merge(selected: Date.new(2026, 8, 5), shapes: [ :chips ], shape: :bars) }

        before { render_inline(calendar) }

        it "draws that shape, whatever shape: asked for" do
          expect(calendar.shape).to eq(:chips)
        end

        it "neither asks nor names the shape on the toolbar", :aggregate_failures do
          expect(shown).not_to include("chips", "bars")
          expect(shown.join(" ")).not_to match(/Chips|Bars|Show each job as/)
        end
      end
    end

    it "still asks when every shape is offered" do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :hours))

      expect(painted.css("[data-slot=dropdown-menu-radio-item]").map { |item| item["data-value"] })
        .to include("chips", "bars")
    end

    it "offers every shape when none it names is one", :aggregate_failures do
      calendar = described_class.new(month: Date.new(2026, 8, 1), reading: :hours, shapes: [ :ribbons ], shape: :bars)

      expect(calendar.shapes).to eq(%i[chips bars])
      expect(calendar.shape).to eq(:bars)
    end

    it "is consumed by a reading that has no shape", :aggregate_failures do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload, shapes: [ :chips ]))

      root = page.first("[data-slot=event-calendar]")
      expect(root["shapes"]).to be_nil
      expect(root["data-event-calendar-shapes"]).to be_nil
    end

    it "keeps the timeline's table naming every shape" do
      expect(Shadcn::EventCalendar::Hours::Component::LANE_HEIGHTS.keys).to eq(described_class::SHAPES)
    end
  end

  # Where it sticks is the system spec's; this pins the three things it needs.
  describe "the weekday row" do
    before { render_inline(calendar) }

    it "sticks below the host's offset, over an opaque row, in a frame that is not a scroller",
       :aggregate_failures do
      expect(parts("event-calendar-weekdays").first["class"].split)
        .to include("sticky", "top-[var(--event-calendar-sticky-top,0px)]",
                    "bg-[color:var(--event-calendar-sticky-bg,var(--background))]")
      frame = parts("event-calendar-grid").first["class"].split
      expect(frame).to include("overflow-clip")
      expect(frame).not_to include("overflow-hidden")
    end
  end

  describe "the toolbar on a narrow screen" do
    readings = {
      "the month" => {},
      "the month as rows" => { reading: :workload, arrangement: :rows },
      "the month's timeline" => { reading: :hours },
      "the week's timeline" => { reading: :weekly },
      "the week as rows" => { reading: :weekly, arrangement: :rows },
      "the day" => { reading: :daily }
    }

    readings.each do |name, reading|
      context "with #{name}" do
        let(:options) { reading.merge(selected: Date.new(2026, 8, 5)) }

        before { render_inline(calendar) }

        it "wraps the nav rather than letting it push past the header", :aggregate_failures do
          expect(parts("event-calendar-header").first["class"].split).to include("flex-wrap")
          expect(parts("event-calendar-nav").first["class"].split).to include("flex-wrap", "min-w-0")
          expect(parts("event-calendar-title").first["class"].split).to include("min-w-0")
        end
      end
    end

    context "with the view panel's trigger" do
      let(:options) { { reading: :daily, selected: Date.new(2026, 8, 5) } }

      before { render_inline(calendar) }

      # An icon the size of the nav's other buttons, named by the sentence it
      # used to show, which no longer has a width to fit.
      it "is an icon button named by the view it is in", :aggregate_failures do
        trigger = painted.at_css("[data-slot=event-calendar-nav] [data-slot=dropdown-menu-trigger]")

        expect(trigger["class"].split).to include("size-8")
        expect(trigger.at_css("svg")["class"].split).to include("lucide-settings")
        expect(trigger.at_css("span.sr-only").text).to eq("Daily · Timeline and list · By event")
        expect(trigger.text.squish).to eq("Daily · Timeline and list · By event")
        expect(trigger.ancestors("[data-controller~='shadcn--tooltip']").first
          .at_css("[data-slot=tooltip-content]").text.squish).to eq("Calendar preferences")
      end
    end
  end

  describe "what a chip says" do
    let(:options) do
      { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19),
        events: [ { title: "Service", subtitle: "Rossi", description: "Bleed the radiators, spare filter",
                    done: true, attachment: true,
                    starts_at: Time.zone.local(2026, 8, 5, 9),
                    assignees: [ "Ada Lovelace", { name: "Grace Hopper", status: :done },
                                     { name: "Alan Turing", status: :pending } ] } ] }
    end

    before { render_inline(calendar) }

    it "draws the flags as icons with names", :aggregate_failures do
      expect(parts("event-calendar-day-done").first.text).to include("Done")
      expect(parts("event-calendar-day-attachment").first.text).to include("Has an attachment")
    end

    it "reads the subtitle, the client, as the chip's line, and the title to a screen reader only", :aggregate_failures do
      line = parts("event-calendar-day-text").first
      expect(line.children.first.text).to eq("Rossi")
      expect(line.at_css(".sr-only").text).to eq(" · Service")
    end

    it "keeps the description off the chip" do
      expect(painted.css("[data-slot=event-calendar-day-item]").text).not_to include("spare filter")
    end

    # The "+n" carries a Tooltip; a native one on the whole chip would open
    # over it, saying the client the chip already shows.
    it "puts no tooltip on the client" do
      expect(painted.css("[data-slot=event-calendar-day-item][title]")).to be_empty
    end

    it "puts the people on a line of their own, with the status on each face", :aggregate_failures do
      faces = painted.css("[data-slot=event-calendar-day-item] [data-slot=event-calendar-day-people] [data-slot=avatar]")
      expect(faces.map { |face| face["data-status"] }).to include("done", "pending")
      expect(painted.css("[data-slot=event-calendar-day-item] [data-slot=avatar-badge]")).to be_empty
    end

    it "puts no Tooltip on a face: each names itself to a resting mouse", :aggregate_failures do
      people = painted.css("[data-slot=event-calendar-day-item] [data-slot=event-calendar-day-people]").first
      faces = people.css("[data-reveal-name]")
      expect(faces.map { |face| face["data-reveal-name"] }).to all(be_present)
      expect(faces.map { |face| face.at_css("[data-assignee]") }).to all(be_present)
      expect(people.css("[data-slot=tooltip-trigger] [data-assignee]")).to be_empty
    end

    it "draws the crew as Assignee::Crew, fitted to the foot, names inside the chip", :aggregate_failures do
      people = painted.at_css("[data-slot=event-calendar-day-item] [data-slot=event-calendar-day-people]")
      expect(people["data-controller"]).to eq("shadcn--assignee-crew")
      expect(people["data-shadcn--assignee-crew-fit-value"]).to eq("true")
      expect(people["data-shadcn--assignee-crew-bounds-value"]).to eq("[data-slot=event-calendar-day-item]")
    end

    # A host's icon set, handed over as markup on the person: the chip draws
    # it before the initials, as `Assignee::Crew` does anywhere.
    context "with a person who has an icon" do
      let(:options) do
        { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19),
          events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 5, 9),
                      assignees: [ { name: "Grace Hopper", status: :done,
                                     icon: ActiveSupport::SafeBuffer.new('<svg data-host-icon="gem"></svg>') },
                                   "Alan Turing" ] } ] }
      end

      it "draws the icon before the initials, on that face alone", :aggregate_failures do
        faces = painted.css("[data-slot=event-calendar-day-people] [data-assignee]")
        expect(faces.first.at_css("[data-slot=avatar-fallback] svg[data-host-icon=gem]")).to be_present
        expect(faces.first.at_css("[data-slot=avatar-fallback]").text.strip).to eq("GH")
        expect(faces.last.at_css("svg")).to be_nil
      end
    end

    context "with a crew past the cap" do
      let(:options) do
        { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19),
          events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 5, 9),
                      assignees: [ { name: "Alan Turing", status: :pending },
                                   { name: "Ada Lovelace", status: :pending },
                                   { name: "Grace Hopper", status: :done },
                                   { name: "Marie Curie", status: :done },
                                   { name: "Emmy Noether", status: :done } ] } ] }
      end

      # A Tooltip per chip, each naming its crew in the markup, was a third
      # of a full month's page: the chips share one, filled on hover.
      it "draws one shared roll for the month, and no Tooltip on a chip", :aggregate_failures do
        expect(painted.css("[data-slot=assignee-crew-shared-roll]").size).to eq(1)
        expect(painted.css("[data-slot=event-calendar-day-people] [data-slot=tooltip-content]")).to be_empty
        expect(painted.at_css("[data-slot=assignee-crew-shared-roll] [data-slot=assignee-crew-roll]")["aria-hidden"])
          .to eq("true")
      end

      it "makes the +n alone the shared roll's trigger", :aggregate_failures do
        trigger = painted.at_css("[data-slot=event-calendar-day-people] [data-slot=assignee-crew-more-trigger]")
        expect(trigger.css("[data-assignee]")).to be_empty
        expect(trigger.at_css("[data-slot=assignee-crew-more]").text).to eq("+2")
        expect(trigger["data-shadcn--assignee-crew-target"]).to eq("more")
      end

      it "names only the hidden ones on the count, for a screen reader" do
        count = painted.at_css("[data-slot=assignee-crew-more]")
        expect([ count.text, count["aria-label"] ]).to eq([ "+2", "Marie Curie, Done, Emmy Noether, Done" ])
      end
    end

    it "draws each face as an Assignee: green when done, red when pending, named", :aggregate_failures do
      people = painted.css("[data-slot=event-calendar-day-item] [data-slot=event-calendar-day-people]").first
      done = people.at_css("[data-assignee][data-status=done]")
      pending = people.at_css("[data-assignee][data-status=pending]")
      expect(done["data-variant"]).to eq("default")
      expect(done["aria-label"]).to include("Done")
      expect(pending["data-variant"]).to eq("alert")
      expect(pending["aria-label"]).to include("Pending")
    end

    context "when the host labels the flags and a status" do
      let(:options) do
        { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19),
          events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 5, 9),
                      done: { label: "Service <b>completed</b>" }, attachment: { label: "Has a report" },
                      assignees: [ { name: "Grace Hopper", status: :done, label: "Grace signed" },
                                   { name: "Alan Turing", status: :pending } ] } ] }
      end

      # As text: the host's words are escaped like every other value of its.
      it "reads the host's words instead of the gem's", :aggregate_failures do
        expect(parts("event-calendar-day-done").first.at_css(".sr-only").text).to eq("Service <b>completed</b>")
        expect(parts("event-calendar-day-done").first.css("b")).to be_empty
        expect(parts("event-calendar-day-attachment").first.at_css(".sr-only").text).to eq("Has a report")
      end

      it "reads the host's word on a labelled badge and the gem's on the other", :aggregate_failures do
        labelled, plain = painted.css("[data-slot=event-calendar-day-item] [data-assignee][data-status]").to_a
        expect(labelled["aria-label"]).to eq("Grace signed")
        expect(plain["aria-label"]).to eq("Alan Turing, Pending")
      end
    end

    context "when an assignee has a label and no status" do
      let(:options) do
        { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19),
          events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 5, 9),
                      assignees: [ { name: "Grace Hopper", label: "Grace signed" } ] } ] }
      end

      it "draws no badge and says nothing", :aggregate_failures do
        expect(painted.css("[data-slot=avatar-badge]")).to be_empty
        expect(painted.text).not_to include("Grace signed")
      end
    end
  end

  describe "what a row says" do
    let(:attributes) { { data: { turbo_frame: "event", action: "shadcn--dialog#open" } } }
    let(:url) { "/e/1" }
    let(:options) do
      { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19), day_url: ->(day) { "/days/#{day}" },
        events: [ { title: "Service", subtitle: "Rossi", description: "Bring the spare filter",
                    done: true, attachment: true, url:, attributes:,
                    starts_at: Time.zone.local(2026, 8, 5, 9),
                    assignees: [ "Ada Lovelace", { name: "Grace Hopper", status: :done } ] } ] }
    end

    before { render_inline(calendar) }

    it "reads everything out in full", :aggregate_failures do
      row = parts("event-calendar-agenda-row").first
      expect(row.at_css("[data-slot=event-calendar-agenda-subtitle]").text).to eq("Rossi")
      expect(row.at_css("[data-slot=event-calendar-agenda-description]").text).to eq("Bring the spare filter")
      expect(row.css("[data-slot=avatar]").size).to eq(2)
      expect(row.css("[data-slot=avatar-badge]").map { |badge| badge["data-status"] }).to eq([ "done" ])
      expect(row.css("[data-slot=event-calendar-agenda-done], [data-slot=event-calendar-agenda-attachment]").size).to eq(2)
    end

    context "when the host labels the flags and a status" do
      let(:options) do
        { reading: :weekly, selected: Date.new(2026, 8, 5), window: (7..19), day_url: ->(day) { "/days/#{day}" },
          events: [ { title: "Service", starts_at: Time.zone.local(2026, 8, 5, 9), url:,
                      done: { label: "Service completed" }, attachment: { label: "Has a report" },
                      assignees: [ { name: "Grace Hopper", status: :done, label: "Grace signed" } ] } ] }
      end

      it "reads the host's words in the row too", :aggregate_failures do
        row = parts("event-calendar-agenda-row").first
        expect(row.at_css("[data-slot=event-calendar-agenda-done] .sr-only").text).to eq("Service completed")
        expect(row.at_css("[data-slot=event-calendar-agenda-attachment] .sr-only").text).to eq("Has a report")
        expect(row.at_css("[data-slot=avatar-badge]").text.strip).to eq("Grace signed")
      end
    end

    it "reads the gem's words when the host gives none", :aggregate_failures do
      row = parts("event-calendar-agenda-row").first
      expect(row.at_css("[data-slot=event-calendar-agenda-done] .sr-only").text).to eq("Done")
      expect(row.at_css("[data-slot=event-calendar-agenda-attachment] .sr-only").text).to eq("Has an attachment")
      expect(row.at_css("[data-slot=avatar-badge]").text.strip).to eq("Done")
    end

    it "puts the host's attributes on the link", :aggregate_failures do
      link = parts("event-calendar-agenda-row").first
      expect(link.name).to eq("a")
      expect(link["data-turbo-frame"]).to eq("event")
      expect(link["data-action"]).to include("shadcn--dialog#open")
    end

    context "when the host tries to replace what the row owns" do
      let(:attributes) { { href: "/elsewhere", "data-slot": "x", class: "ring-2" } }

      it "keeps its own href and slot, and joins classes" do
        link = parts("event-calendar-agenda-row").first
        expect([ link["href"], link["data-slot"], link["class"].include?("ring-2") ])
          .to eq([ "/e/1", "event-calendar-agenda-row", true ])
      end
    end

    # The class goes through the pipeline every caller class does, so a Hash
    # means what it means on `Badge::Component.new(class: { … })` rather than
    # being written out as its own `inspect`.
    context "when the host's class is a Hash" do
      let(:attributes) { { class: { "ring-2" => true, "ring-ring" => false } } }

      it "keeps the true keys and drops the false ones", :aggregate_failures do
        classes = parts("event-calendar-agenda-row").first["class"].split
        expect(classes).to include("ring-2")
        expect(classes).not_to include("ring-ring")
        expect(classes.grep(/[{}"=>]/)).to be_empty
      end
    end

    # `as:` and `size:` are Item's arguments rather than attributes, so a host
    # hash that carries them would otherwise reach the constructor.
    context "when the host names Item's own arguments" do
      let(:attributes) { { as: :button, size: :default } }

      it "keeps the row a small link" do
        link = parts("event-calendar-agenda-row").first
        expect([ link.name, link["data-size"] ]).to eq([ "a", "sm" ])
      end
    end

    context "when there is no url to link to" do
      let(:url) { nil }

      it "drops attributes it has no link to put them on" do
        expect(painted.css("[data-turbo-frame]")).to be_empty
      end
    end
  end

  # The saved-view form. What the server draws: the item, the dialog and the
  # questions, with the fields that do not apply to the current set `hidden` and
  # `disabled`. Showing and hiding them as the answers change is the
  # controller's, and `spec/system/event_calendar_spec.rb`'s to prove.
  # The month's views sit on the toolbar, beside the options panel: an icon
  # each, named by a tooltip, the current one pressed.
  describe "the view switch" do
    def switch = painted.at_css("[data-slot=event-calendar-view-switch]")

    def render_switch(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload,
                                        views: { monthly: %i[grid rows] }, **options))
    end

    it "draws the month's views as links, the current one pressed", :aggregate_failures do
      render_switch(arrangement: :rows, view_url: ->(name) { "/calendar?view=#{name}" })

      links = switch.css("a[data-value]")
      expect(links.map { |link| [ link["data-value"], link["href"], link["aria-current"] ] })
        .to eq([ [ "grid", "/calendar?view=grid", "false" ], [ "rows", "/calendar?view=rows", "true" ] ])
      expect(links.map { |link| link.at_css("svg")["class"] }).to eq([ "lucide lucide-layout-grid", "lucide lucide-rows-3" ])
      expect(switch.css("[data-slot=tooltip-content]").map { |tip| tip.text.squish }).to eq(%w[Grid Rows])
      expect(switch["aria-label"]).to eq("Show the month as")
    end

    # The grid and the rows icons are the views' alone: the density grows from lines to a block.
    it "leaves the grid and the rows icons to the views, the density folding", :aggregate_failures do
      render_switch(density: :compact)

      density = painted.css("[data-slot=event-calendar-density] svg").map { |icon| icon["class"] }
      expect(density).to eq([ "lucide lucide-list", "lucide lucide-stretch-horizontal", "lucide lucide-rectangle-horizontal" ])
    end

    it "draws the grouping beside the views, the jobs first, and leaves it out of the panel", :aggregate_failures do
      render_switch(group: :assignees, group_url: ->(cut) { "/calendar?group=#{cut}" })

      group = painted.at_css("[data-slot=event-calendar-group-switch]")
      expect(group.css("a[data-value]").map { |link| [ link["data-value"], link["href"], link["aria-current"] ] })
        .to eq([ [ "events", "/calendar?group=events", "false" ], [ "assignees", "/calendar?group=assignees", "true" ] ])
      expect(group.css("svg").map { |icon| icon["class"] }).to eq([ "lucide lucide-clipboard-list", "lucide lucide-users" ])
      expect(group.css("[data-slot=tooltip-content]").map { |tip| tip.text.squish }).to eq([ "By event", "By assignee" ])
      expect(painted.css("[role=menuitemradio]").map { |item| item.text.squish }).not_to include("By event", "By assignee")
    end

    context "with nothing left in the options panel" do
      before do
        render_switch(views: { monthly: %i[grid rows], weekly: [], daily: [] }, chip_limit: false,
                      preferences: :host, preferences_save_url: "/prefs")
      end

      it "makes the gear open the preferences, with no menu", :aggregate_failures do
        gear = painted.at_css("[data-slot=event-calendar-preferences-button]")

        expect(gear["data-action"]).to eq("click->shadcn--event-calendar#openPreferences")
        expect(gear.at_css("svg.lucide-settings")).to be_present
        expect(painted.css("[data-slot=event-calendar-nav] [aria-haspopup=menu]")).to be_empty
      end

      # As a deletion's alert dialog: the gear in a tinted circle, beside the title.
      it "heads the preferences with the gear in a tinted circle", :aggregate_failures do
        media = painted.at_css("[data-slot=dialog-header] [data-slot=event-calendar-preferences-media]")

        expect(media.at_css("svg.lucide-settings")).to be_present
        expect(media["class"]).to include("rounded-full", "bg-primary/10", "text-primary")
      end
    end

    it "draws no gear with nothing in the panel and no preferences" do
      render_switch(views: { monthly: %i[grid rows], weekly: [], daily: [] }, chip_limit: false)

      expect(painted.css("[data-slot=event-calendar-preferences-button], [data-slot=event-calendar-nav] [aria-haspopup=menu]")).to be_empty
    end

    it "leaves the views out of the options panel" do
      render_switch

      expect(painted.css("[role=menuitemradio]").map { |item| item.text.squish }).not_to include("Grid", "Rows")
    end

    it "hands the views to the controller without a view_url, pressed as toggles", :aggregate_failures do
      render_switch(arrangement: :rows)

      buttons = switch.css("button[data-value]")
      expect(buttons.map { |button| button["data-action"] }).to all(eq("click->shadcn--event-calendar#changeView"))
      expect(buttons.map { |button| [ button["data-value"], button["aria-pressed"] ] })
        .to eq([ %w[grid false], %w[rows true] ])
      expect(buttons.map { |button| button["aria-current"] }).to all(be_nil)
    end

    # Grid and rows are one picture on a phone; the hours are not.
    it "hides the switch below lg when it parts grid from rows" do
      render_switch

      expect(switch["class"].split).to include("hidden", "lg:flex")
    end

    # A phone has no switch, and still reaches the hours from the panel.
    it "asks the views in the panel below lg when they include the hours", :aggregate_failures do
      render_switch(views: { monthly: %i[grid rows hours] })
      phone = painted.at_css("[data-slot=event-calendar-phone-views]")

      expect(switch["class"].split).to include("hidden", "lg:flex")
      expect(phone["class"]).to eq("lg:hidden")
      expect(phone.css("[data-slot=dropdown-menu-radio-item]").map { |item| item["data-value"] }).to eq(%w[grid rows hours])
    end

    it "asks no views in the panel when they are grid and rows" do
      render_switch

      expect(painted.at_css("[data-slot=event-calendar-phone-views]")).to be_nil
    end

    # The words show while the header has room, and are read out once it
    # has not: the header is the container they measure.
    it "words the switches by the header's room", :aggregate_failures do
      render_switch(density: :compact)

      labels = painted.css("[data-slot=event-calendar-view-switch] a > span, " \
                           "[data-slot=event-calendar-view-switch] button > span, " \
                           "[data-slot=event-calendar-density] [data-slot=toggle-group-item] > span")
      expect(labels.map { |label| label["class"] }.uniq).to eq([ "@max-[50rem]/calendar-header:sr-only" ])
      expect(labels.map(&:text)).to include("Grid", "Rows", "Mini", "Compact", "Extended")
      expect(painted.at_css("[data-slot=event-calendar-header]")["class"]).to include("@container/calendar-header")
    end

    # The grouping, the views and the density, then a rule, then the help and
    # the options, then the arrows with Today between them.
    it "orders the toolbar, with a rule before the help and the options" do
      render_switch(density: :compact, legend: [ { color: :blue, label: "Job" } ], preferences: :host,
                    preferences_save_url: "/prefs")

      slots = painted.at_css("[data-slot=event-calendar-nav]").element_children.map do |child|
        child["data-slot"] || child.at_css("[data-slot]")&.[]("data-slot")
      end
      expect(slots.compact.uniq).to eq(%w[event-calendar-group-switch event-calendar-view-switch
                                          event-calendar-density event-calendar-nav-rule dialog tooltip button])
    end

    it "draws no arrows and no Today with step_nav: false", :aggregate_failures do
      render_switch(step_nav: false)

      nav = painted.at_css("[data-slot=event-calendar-nav]")
      expect(nav.css("[data-action*='#previous'], [data-action*='#next'], [data-action*='#today']")).to be_empty
      expect(nav.text).not_to include("Today")
    end

    it "draws no switch with one view, and asks none in the panel", :aggregate_failures do
      render_switch(views: { monthly: %i[grid] })

      expect(switch).to be_nil
      expect(painted.css("[role=menuitemradio]").map { |item| item.text.squish }).not_to include("Grid")
    end
  end

  describe "preferences" do
    let(:prefix) { "data-shadcn--event-calendar-preferences" }
    let(:form) { painted.at_css("form") }
    let(:root) { painted.at_css("[data-controller~='shadcn--event-calendar']") }

    def chip_limit_group = painted.at_css("[data-slot=radio-group][data-preferences-limit]")
    def chip_limit_field = chip_limit_group.at_css("input[type=number]")
    def chip_limit_choice = chip_limit_group.at_css("[data-shadcn--radio-group-target=input]")

    def render_limit(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :workload,
                                        preferences: :host, preferences_save_url: "/prefs", **options))
    end

    # One period offered is no choice: neither the options nor the
    # preferences ask it, and the form still names it.
    it "asks no period when only the month is offered", :aggregate_failures do
      render_limit(views: { monthly: %i[grid rows], weekly: [], daily: [] })

      labels = painted.css("[data-slot=dropdown-menu-label]").map { |label| label.text.squish }
      expect(labels).not_to include(I18n.t("shadcn_view_component.event_calendar.period.label"))
      expect(form.css("input[name='preferences[period]']").map { |input| [ input["type"], input["value"] ] })
        .to eq([ %w[hidden monthly] ])
    end

    it "asks no chip limit with chip_limit: false" do
      render_limit(chip_limit: false, max_chips: 7)

      expect(painted.to_html).not_to include("preferences[max_chips]")
    end

    it "takes a saved set without a chip limit with chip_limit: false" do
      table = Shadcn::EventCalendar::Preferences.new(shapes: %i[chips], agenda: true, limit: false)

      expect(table.normalize(period: "weekly", view: "rows", group: "events")).not_to include(:max_chips)
    end

    # The chip limit is typed: "at most [n]" or "All", one name between them,
    # and only the chosen one enabled so the form sends one value. The first
    # cut of the show-all question lost an answer to `filter_map`; the labels
    # are asserted so one cannot go missing again.
    it "asks how many chips a day shows as a number, starting from the limit drawn", :aggregate_failures do
      render_limit(max_chips: 7)
      labels = chip_limit_group.css("[data-slot=label]").map { |label| label.text.squish }

      expect(chip_limit_group.css("[data-slot=radio-group-item]").map { |item| item["value"] }).to eq(%w[number all])
      expect(labels).to eq([ "At most", "All" ])
      expect(chip_limit_group["data-shadcn--radio-group-value-value"]).to eq("number")
      expect(chip_limit_field.to_h).to include("name" => "preferences[max_chips]", "value" => "7", "min" => "1",
                                               "max" => "99", "step" => "1", "required" => "required")
      expect(chip_limit_field["disabled"]).to be_nil
      expect(chip_limit_choice.to_h).to include("name" => "preferences[max_chips]", "disabled" => "disabled")
      expect(painted.at_css(%([name="preferences[show_all]"]))).to be_nil
    end

    it "names the radio and the field from one label", :aggregate_failures do
      render_limit
      label = chip_limit_group.at_css("[data-slot=label][for$='-max_chips-number']")

      expect(chip_limit_group.at_css("[data-value=number]")["aria-labelledby"]).to eq(label["id"])
      expect(chip_limit_field["aria-labelledby"]).to eq(label["id"])
      expect(label["for"]).to eq(chip_limit_group.at_css("[data-value=number]")["id"])
    end

    it "says All when the reading shows every chip, keeping its limit in the field", :aggregate_failures do
      render_limit(show_all: true, max_chips: 5)

      expect(chip_limit_group["data-shadcn--radio-group-value-value"]).to eq("all")
      expect(chip_limit_choice["disabled"]).to be_nil
      expect(chip_limit_field.to_h).to include("value" => "5", "disabled" => "disabled")
    end

    it "starts the field at its top for a limit past it, and draws the limit given", :aggregate_failures do
      render_limit(max_chips: 150)

      expect(chip_limit_field["value"]).to eq("99")
    end

    it "disables both answers where the view does not ask the limit", :aggregate_failures do
      render_inline(described_class.new(month: Date.new(2026, 8, 1), reading: :hours,
                                        preferences: :host, preferences_save_url: "/prefs"))

      expect(chip_limit_group.ancestors("[data-preferences-when]").first["hidden"]).to eq("hidden")
      expect([ chip_limit_field["disabled"], chip_limit_choice["disabled"] ]).to eq(%w[disabled disabled])
    end


    def field(name) = painted.at_css(%([data-preferences-when]:has([name="preferences[#{name}]"])))

    def render_calendar(**options)
      render_inline(described_class.new(month: Date.new(2026, 8, 1), **options))
    end

    it "is off unless asked" do
      render_calendar(reading: :workload)

      expect(painted.css("[data-slot=dialog]")).to be_empty
      expect(root.attributes.keys.grep(/preferences/)).to be_empty
    end

    it "is off for false and nil, like no keyword", :aggregate_failures do
      [ false, nil ].each do |off|
        render_calendar(reading: :workload, preferences: off)

        expect(painted.css("[data-slot=dialog]")).to be_empty
        expect(root.attributes.keys.grep(/preferences/)).to be_empty
      end
    end

    it "raises without the URL its mode needs", :aggregate_failures do
      expect { render_calendar(reading: :workload, preferences: :local) }
        .to raise_error(ArgumentError, /preferences_url/)
      expect { render_calendar(reading: :workload, preferences: :host) }
        .to raise_error(ArgumentError, /preferences_save_url/)
    end

    context "when the host saves it, from a weekly rows reading" do
      before do
        render_calendar(reading: :weekly, arrangement: :rows, group: :assignees,
                        preferences: :host, preferences_save_url: "/prefs")
      end

      it "draws the item in the panel" do
        item = painted.css("[role=menuitem]").find { |node| node.text.strip == "Preferences" }

        expect(item.at_css("svg.lucide-user-cog")).to be_present
        expect(item["data-action"]).to include("click->shadcn--event-calendar#openPreferences")
      end

      it "posts to the host's URL", :aggregate_failures do
        expect(form["action"]).to eq("/prefs")
        expect(form.at_css("input[name=_method]")["value"]).to eq("patch")
        expect(form["data-shadcn--event-calendar-target"]).to eq("preferencesForm")
        expect(form["data-action"]).to eq("change->shadcn--event-calendar#refinePreferences")
      end

      it "starts from what is shown", :aggregate_failures do
        checked = %w[period view group max_chips].to_h do |name|
          [ name, form.at_css(%(input[name="preferences[#{name}]"]))["value"] ]
        end

        expect(checked).to eq("period" => "weekly", "view" => "rows", "group" => "assignees", "max_chips" => "3")
      end

      it "hides and disables what does not apply", :aggregate_failures do
        %w[showing shape].each do |name|
          expect(field(name)).to have_attributes(attributes: include("hidden"))
          expect(field(name).at_css("input")).to have_attributes(attributes: include("disabled"))
        end
        expect(field("group")["hidden"]).to be_nil
      end

      it "gives the dialog its target and copy", :aggregate_failures do
        dialog = painted.at_css("[data-slot=dialog]")

        expect(dialog["data-shadcn--event-calendar-target"]).to eq("preferencesDialog")
        expect(dialog.at_css("[data-slot=dialog-title]").text).to eq("Preferences")
        expect(dialog.at_css("[data-slot=dialog-description]").text).to eq("Open the calendar this way every time.")
        expect(dialog.at_css("[data-slot=dialog-trigger]")).to be_nil
      end

      it "labels the view question for the week and for the month", :aggregate_failures do
        labels = painted.css("form [data-preferences-when]:not(:has(input)):not(:has(button))")
        by_text = labels.to_h { |node| [ node.text.strip, node["data-preferences-when"] ] }

        expect(by_text).to include("Show the month as" => "monthly", "Show the week as" => "weekly")
      end

      it "gives each view its own tokens" do
        options = form.css("[data-slot=radio-group-item][data-value]").select { |node| %w[grid rows hours].include?(node["data-value"]) }
        tokens = options.to_h { |node| [ node["data-value"], node.ancestors("[data-preferences-when]").first["data-preferences-when"] ] }

        expect(tokens).to eq("grid" => "monthly", "rows" => "monthly weekly", "hours" => "monthly weekly")
      end
    end

    context "when the host keeps it in the browser" do
      before do
        render_calendar(reading: :hours, preferences: :local, restore: true,
                        preferences_url: ->(set) { "/c?#{set.to_query}" })
      end

      # 26 = the 20 listed sets, plus one more for each of the six that ask
      # the chip limit: "all", and the typed number as a template.
      it "ships every set's URL", :aggregate_failures do
        urls = JSON.parse(root["#{prefix}-urls-value"])

        expect(urls.size).to eq(26)
        expect(urls["preferences[period]=monthly&preferences[view]=hours&preferences[shape]=chips"])
          .to eq("/c?period=monthly&shape=chips&view=hours")
        expect(urls["preferences[period]=weekly&preferences[view]=rows&preferences[group]=events&preferences[max_chips]=all"])
          .to eq("/c?group=events&max_chips=all&period=weekly&view=rows")
      end

      it "ships a typed limit's URL as the halves the number goes between" do
        urls = JSON.parse(root["#{prefix}-urls-value"])

        expect(urls["preferences[period]=weekly&preferences[view]=rows&preferences[group]=events&preferences[max_chips]=#"])
          .to eq([ "/c?group=events&max_chips=", "&period=weekly&view=rows" ])
      end

      it "names the current set, the storage key and restore", :aggregate_failures do
        expect(root["#{prefix}-value"]).to eq("local")
        expect(root["#{prefix}-current-value"])
          .to eq("preferences[period]=monthly&preferences[view]=hours&preferences[shape]=chips")
        expect(root["#{prefix}-storage-value"]).to eq("shadcn--event-calendar:preferences:default")
        expect(root["#{prefix}-restore-value"]).to eq("true")
      end

      it "casts restore the way Rails casts a boolean" do
        render_calendar(reading: :hours, preferences: :local, restore: "false",
                        preferences_url: ->(set) { "/c?#{set.to_query}" })

        expect(root["#{prefix}-restore-value"]).to eq("false")
      end

      it "does not carry a token it never submits" do
        expect(form.at_css("input[name=authenticity_token]")).to be_nil
      end

      it "saves in the browser", :aggregate_failures do
        expect(form["action"]).to eq("#")
        expect(form["data-action"]).to include("submit->shadcn--event-calendar#savePreferences")
        expect(form["data-action"]).to include("change->shadcn--event-calendar#refinePreferences")
      end
    end

    describe "a typed limit in the browser's URL map" do
      def urls_for(url)
        render_calendar(reading: :workload, preferences: :local, preferences_url: url)
        JSON.parse(root["#{prefix}-urls-value"])
      end

      def typed = "preferences[period]=monthly&preferences[view]=grid&preferences[group]=events&preferences[max_chips]=#"

      it "is one URL where the host's never carries the number" do
        expect(urls_for(->(set) { "/c/#{set[:period]}" })[typed]).to eq("/c/monthly")
      end

      it "takes the number at the end of the URL" do
        expect(urls_for(->(set) { "/c/#{set[:max_chips]}" })[typed]).to eq([ "/c/", "" ])
      end

      it "refuses a URL that changes the number or writes it twice", :aggregate_failures do
        expect { urls_for(->(set) { "/c?n=#{set[:max_chips].is_a?(Integer) ? set[:max_chips] * 2 : 0}" }) }
          .to raise_error(ArgumentError, /max_chips/)
        expect { urls_for(->(set) { "/c/#{set[:max_chips]}?n=#{set[:max_chips]}" }) }
          .to raise_error(ArgumentError, /max_chips/)
      end
    end

    it "keeps two calendars' dialog ids apart", :aggregate_failures do
      options = { reading: :workload, preferences: :host, preferences_save_url: "/prefs" }
      dialogs = Array.new(2) do
        render_inline(described_class.new(month: Date.new(2026, 8, 1), **options))
        Nokogiri::HTML5.fragment(rendered_content.to_s).at_css("[data-slot=dialog]")
      end

      ids = dialogs.map { |dialog| dialog.css("[id]").map { |node| node["id"] } }
      expect(ids.first).not_to be_empty
      expect(ids.first & ids.last).to be_empty
      dialogs.each_with_index do |dialog, index|
        refs = dialog.css("[for]").map { |node| node["for"] } +
               dialog.css("[aria-labelledby]").flat_map { |node| node["aria-labelledby"].split }
        expect(refs).not_to be_empty
        expect(refs - ids[index]).to be_empty
      end
    end

    it "leaves the auto reading alone" do
      render_calendar(reading: :auto, preferences: :local, preferences_url: ->(_) { "/" })

      expect(painted.css("[data-slot=dialog]")).to be_empty
      expect(root.attributes.keys.grep(/preferences|restore/)).to be_empty
    end

    it "asks the shape only when more than one is offered" do
      render_calendar(reading: :hours, shapes: [ :chips ], preferences: :host, preferences_save_url: "/prefs")

      expect(form.css(%([name="preferences[shape]"]))).to be_empty
    end
  end
end
