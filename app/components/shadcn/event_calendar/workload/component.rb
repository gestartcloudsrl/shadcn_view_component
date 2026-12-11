# frozen_string_literal: true

module Shadcn
  module EventCalendar
    module Workload
      # A month read as a **quantity**: how much work each day holds, and whose.
      #
      # A cell is a measure rather than a list — the day's total on a heat ramp,
      # then a chip per operator or per intervention. The events reading answers
      # "what is on", this one answers "how loaded", and `Hours::Component`
      # answers "when" — see `Chips` for the one thing this and hours share.
      #
      # A host never names this class: `EventCalendar::Component.new(reading:
      # :workload)` hands over to it.
      class Component < EventCalendar::Component
        include Chips
        include Groupings

        attr_reader :show_all, :show_all_url, :arrangement, :max_chips

        # @param show_all [Boolean] render every chip rather than the first
        #   `max_chips` and a "+N". Server state, not a class toggle: rendering them
        #   all and hiding the rest cost 1157 KB and 131 ms on 447 events.
        # @param arrangement [Symbol] `:auto` lets the breakpoint decide — rows
        #   below `lg`, the grid above; `:rows` keeps the rows at every width.
        # @param show_all_url [#call, nil] given the wanted `show_all`, its URL
        # @param max_chips [Integer] chips a cell shows before its "+N", at
        #   least one; "Show all" is the toggle past it. A person's preference
        #   (`Preferences::MAX_CHIPS`), so it is the host's to pass back in.
        #   No `max_chips_url:`: no control on the toolbar changes it, and the
        #   host's own `*_url:` lambdas carry it like the rest of its state.
        # @param roster [Array<String, Hash, Event::Assignee>] everyone who
        #   could be on a day's work, as an event's `assignees:` are given.
        #   Cut by person, a working day lists after its busy operators the
        #   ones on no job that day, in a dashed chip with no number; who marks
        #   the day's head (an absence) is not among them. Empty, only who has
        #   work is drawn, as before.
        # @param job_url [#call, nil] cut by person, the address of each of
        #   an operator's jobs in the blue card their chip opens on hover,
        #   called with the event and the day. Nil, the event's own `url`.
        # @param job_link [Hash] attributes on each of those links, such as
        #   `data: { turbo_frame: "_top" }` to leave the host's frame. The
        #   person's link below them takes the same.
        # @param person_url [#call, nil] cut by person, the address of an
        #   operator's own page, called with their `Event::Assignee`: the card
        #   of every chip, busy or free, ends with a link to it. Nil, or nil
        #   for that person, no link.
        # @param person_phone [#call, nil] cut by person, an operator's phone
        #   number, called with their `Event::Assignee`: under the name on
        #   their card, a `tel:` link. Nil, or blank for that person, none.
        def initialize(show_all: false, show_all_url: nil, arrangement: :auto, max_chips: MAX_CHIPS,
                       roster: [], job_url: nil, job_link: {}, person_url: nil, person_phone: nil,
                       **attributes)
          @person_phone = person_phone if person_phone.respond_to?(:call)
          @job_url = job_url if job_url.respond_to?(:call)
          @person_url = person_url if person_url.respond_to?(:call)
          @job_link = job_link.to_h
          @roster = Array(roster).filter_map { |one| Event::Assignee.wrap(one) }
          @max_chips = [ max_chips.to_i, 1 ].max
          @show_all = show_all
          @show_all_url = show_all_url
          @arrangement = EventCalendar::Component::ARRANGEMENTS.include?(arrangement&.to_sym) ? arrangement.to_sym : :auto
          super(**attributes)
          # No cap to lift: every event of a day, whatever `show_all:` said.
          @show_all = true unless chip_limit?
        end

        # The horizontal strip a row's chips scroll in, and the `shrink-0` that
        # makes them overflow rather than squash — without which the strip never
        # scrolled at all, measured as `scrollWidth === clientWidth`.
        #
        # These stayed behind when the frame rules went to `ROWS_TOKENS`,
        # because hours lays its chips out by the clock and has no strip. One
        # rule went nowhere: `rows:…day-ticks:block` could not fire, since ticks
        # are the events reading's and `rows:` needs `data-rows`, which only
        # these two set.
        # A held row is a grid idea. In the strip a day is a row and its jobs
        # run left to right, so what would have to line up is an *x*, and that
        # is decided by the widths of the chips before it — 193, 202 and 214
        # pixels for three of them, because a chip is as wide as its client's
        # name and its crew. No placeholder can align those; the one that was
        # there measured 25 pixels and bought a meaningless indent.
        # A workload row is a fixed 80px of chips that scroll sideways, with the
        # date at the top of its column ("24 gio" on one line, the faces
        # wrapping under it), so it says so itself — these left `ROWS_TOKENS`
        # when the hours reading needed a cell that grows with its lanes, and a
        # rule a reading has to undo does not belong to the frame.
        # The operator's name in a chip. Workload's alone: the daily reading
        # sizes its own column and `Chips` is for what both draw.
        # `text-xs`, the 12px the rest of a host's small text reads at: at
        # 0.65rem (10.4px) an operator's name read badly in a row of them.
        NAME_CLASS = "min-w-0 flex-1 truncate text-xs"

        # The last rule is contrast, not layout. In a row the weekday is shown,
        # and on the selected day it sits on the cell's `bg-accent`: muted on
        # accent is 4.34:1, under AA. The hours reading never met it because
        # its date column carries `bg-background`; this one has no column
        # background, and the month's rows never showed it to axe, which audits
        # them at a width where the month is a grid and the weekday is hidden.
        # The week drawn as rows is where it surfaced.
        CELL_TOKENS =
          "rows:[&_[data-slot=event-calendar-day]]:items-center " \
          "rows:[&_[data-slot=event-calendar-day]]:h-20 " \
          "rows:[&_[data-slot=event-calendar-day]]:min-h-0 " \
          "rows:[&_[data-slot=event-calendar-day-head]]:self-stretch " \
          "rows:[&_[data-slot=event-calendar-day-head]]:justify-start " \
          "rows:[&_[data-selected]_[data-slot=event-calendar-day-weekday]]:text-foreground"

        HELD_TOKENS = "rows:[&_[data-slot=event-calendar-day-held]]:hidden"
        # The band closes up. On the side where a chip was cut, cancel the
        # cell's own padding and half the grid's line — 13px of nothing used to
        # sit in the middle of one job, six from each cell and one from the line
        # between them. Half a line each side rather than a whole one from
        # either, so neither day owns the join.
        #
        # The tint cannot cover that line by itself: a chip's background is the
        # event colour at 12%, and translucent paint over a border shows the
        # border. What covers it is the rail — 2px of the colour at full
        # strength — which the two chips now bring to the same pixel from both
        # sides. The ends of the band stay open and rounded; every day boundary
        # inside it reads as a tick.
        #
        # `not-rows:`, a variant of its own defined directly under `rows` in
        # shadcn.css, rather than a reset here. A reset was written first and
        # lost: `rows:` expands through `:where()`, which weighs nothing, so it
        # scored 0,2,0 against this rule's 0,3,0 — the extra `[data-continues-*]`
        # attribute — and no ordering could have saved it. The breakpoint was
        # then restated as `lg:` here, which put 64rem in two files with nothing
        # holding them together; the variant puts it back beside the one it is
        # the complement of.
        #
        # `w-auto` alongside each margin, and it is not decoration: the chip
        # carries `w-full`, and a box with an explicit width does not grow when
        # you give it a negative margin — it stays put and moves what follows.
        # Left to stretch inside the column flex it fills the cell by itself,
        # and then the margin does widen it. Measured: with the margins alone
        # the gap stayed at 13.
        #
        # In rows a day is a row, its chips scroll sideways in a flex strip, and
        # there is no next cell to meet — the margin would only pull the first
        # chip out from under the scroll edge.
        BAND_TOKENS =
          "not-rows:[&_[data-slot=event-calendar-day-item][data-continues-before]]:-ms-[calc(var(--spacing)*1.5_+_0.5px)] " \
          "not-rows:[&_[data-slot=event-calendar-day-item][data-continues-before]]:w-auto " \
          "not-rows:[&_[data-slot=event-calendar-day-item][data-continues-after]]:-me-[calc(var(--spacing)*1.5_+_0.5px)] " \
          "not-rows:[&_[data-slot=event-calendar-day-item][data-continues-after]]:w-auto"

        # The operators of a day in a row are every one of them, on two lines
        # that fill column by column and scroll sideways past the cell's
        # width (`grid-rows-2 grid-flow-col`): a "+4" hid who was on the day,
        # which is what this grouping is read for. The scrollbar stays, thin,
        # so the reader sees there is more; the jobs' strip below keeps its
        # single hidden-bar line.
        STRIP_TOKENS =
          "rows:[&_[data-slot=event-calendar-day-assignees]]:w-auto " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:grid " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:grid-rows-2 " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:grid-flow-col " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:auto-cols-max " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:self-center " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:overflow-x-auto " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:overscroll-x-contain " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:touch-pan-x " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:[scrollbar-width:thin] " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:pb-1 " \
          "rows:[&_[data-slot=event-calendar-day-assignees]]:min-w-0 " \
          "rows:[&_[data-slot=event-calendar-day-items]]:w-auto " \
          "rows:[&_[data-slot=event-calendar-day-items]]:flex-row " \
          "rows:[&_[data-slot=event-calendar-day-items]]:flex-nowrap " \
          "rows:[&_[data-slot=event-calendar-day-items]]:overflow-x-auto " \
          "rows:[&_[data-slot=event-calendar-day-items]]:overscroll-x-contain " \
          "rows:[&_[data-slot=event-calendar-day-items]]:touch-pan-x " \
          "rows:[&_[data-slot=event-calendar-day-items]]:[scrollbar-width:none] " \
          "rows:[&_[data-slot=event-calendar-day-items]]:[&::-webkit-scrollbar]:hidden " \
          "rows:[&_[data-slot=event-calendar-day-items]]:min-w-0"

        def client_drawn? = false

        def reading_attributes
          { "data-group" => group, "data-rows" => "true", "data-arrangement" => arrangement }
        end

        # `:grid` and `:rows` are this reading at its two arrangements, and the
        # panel offers them beside the hours view because a person is picking
        # one thing. The standalone toggle that used to do it is gone with the
        # button: two controls for one question is what the panel replaced.
        def view = arrangement == :rows ? :rows : :grid

        def reading_controls = [ view_panel ]

        def options_panel? = true

        # Not in rows: a row of chips scrolls sideways, and only the whole
        # chip reads there. The rows the grid falls back to below `lg` are
        # covered by the tokens, which act only outside rows.
        def density_reading? = @arrangement != :rows

        # A day stacks its chips here, in the grid and in rows alike.
        def day_action_reading? = true

        def reading_label = grouping_label

        def reading_options = [ grouping_items, show_all_item ].compact

        def panel? = true

        def preference_values = { period:, view:, group:, max_chips: (show_all ? :all : preference_chip_count) }

        # A limit past what the dialog's field takes starts the field at its
        # top; the reading still draws the limit it was given.
        def preference_chip_count = max_chips.clamp(Preferences::MAX_CHIPS_RANGE)

        private :panel?, :preference_values, :preference_chip_count

        style do
          base { "#{EventCalendar::Component::BASE_TOKENS} #{EventCalendar::Component::ROWS_TOKENS} " \
                 "#{CELL_TOKENS} #{STRIP_TOKENS} #{STRIP_CHIP_TOKENS} #{HELD_TOKENS} " \
                 "#{BAND_TOKENS}" }
        end

        # How many chips a cell shows before it says "+N", and how many it
        # *renders*. Those used to be different numbers: every chip was rendered
        # and CSS hid the fourth onwards, so "Show all" could be a class toggle.
        # Measured on a month of 447 events that cost 1157 KB of HTML and 131 ms
        # of render for ninety-three visible chips — 1136 avatar components, of
        # which eight hundred were never seen. Capping the render is 451 KB and
        # 74 ms.
        #
        # So "Show all" is state now, like `group:` and `month:`: `show_all:`
        # comes in, and the toggle is a link when the caller can name the URL of
        # the other state. That is the same bargain the nav makes, and this
        # reading is server-drawn anyway.
        #
        # The default limit; a host passes the person's own as `max_chips:`.
        MAX_CHIPS = 3

        # ---- rows-are-days --------------------------------------------------
        #
        # Below `lg` the workload reading is one row per day: a fixed date column
        # on the left, the day's chips scrolling to the right. From `lg` up it is
        # the seven-column month again.
        #
        # Which arrangement is a *width* decision and not an argument. `layout:`
        # existed for a while and was the wrong shape: a server cannot know the
        # viewport, so the choice was never the caller's to make.
        #
        # Declared here as descendant rules on the root, the way `COLOR_TOKENS`
        # is, rather than as a variant chain on each of eight elements — and each
        # one on a single line, because a token split across a `\` continuation
        # is two halves that match nothing. That has already cost one silent
        # failure in this file.
        #
        # `rows:` is the gem's own variant, declared in `shadcn.css` beside
        # `dark`. It stands for *narrow or told to*: below `lg`, or at any width
        # once the toolbar has set `data-arrangement="rows"`. It exists because
        # these rules had been written as `max-lg:data-[rows]:` — a media query,
        # which no button can reach. Writing each rule twice would have been
        # fifty-two more tokens to keep in step; a variant is one name and the
        # list below is unchanged.
        #
        # The whole switch is `display: contents` on the week and on its
        # seven-column grid: with neither box in the way, the day buttons become
        # children of the weeks column and lay themselves out as rows.
        #
        # Some of the rules give back what the phone's *grid* had to drop from an
        # intervention chip — the clock with its minutes and meridiem, and the
        # crew — because a row is not a 46px cell and has room for all of it.
        #
        # The rest build the date column. In the grid the head is a line: number
        # on the left, count badge on the right. In a row it is a stack — weekday
        # small, day large, count under both — so `contents` gives way to a real
        # `w-14` box and the badge stops being pushed to the far end. That is what
        # takes a row from 44px to 72px, and it is the whole cost of the change:
        # the month goes from about 1400px tall to about 2200px.
        #
        # No comments inside the list below, however tempting. A comment line
        # between two `\` continuations does not interrupt the expression, it
        # *ends the string*: `"a " \` + comment + `"b"` is `"a "`, silently, and
        # rubocop reports nothing. Three of these rules were lost that way.

        # A chip is the width of its own contents in a row, not of the column —
        # and `shrink-0`, or the strip never overflows: flex items default to
        # shrinking, so the chips squash to fit and the scroller has nothing to
        # scroll. Measured, not assumed; the first version had `w-auto` alone and
        # `scrollWidth === clientWidth`.
        STRIP_CHIP_TOKENS =
          "rows:[&_[data-slot=event-calendar-day-assignee]]:w-auto " \
          "rows:[&_[data-slot=event-calendar-day-assignee]]:shrink-0 " \
          "rows:[&_[data-slot=event-calendar-day-item]]:w-[7.625rem] " \
          "rows:[&_[data-slot=event-calendar-day-item]]:shrink-0 " \
          "rows:[&_[data-slot=event-calendar-day-rest]]:w-auto " \
          "rows:[&_[data-slot=event-calendar-day-rest]]:shrink-0"
        # `contents` in the grid, so the number sits in the cell exactly as it did
        # before this existed; a real box only in rows, where it is the fixed
        # left-hand column. The other three utilities are inert under `contents`.


        # One chip per operator, the width of the cell, stacked. Full width rather
        # than an inline row of faces because the tally has to line up down the
        # column — that is what makes two days comparable at a glance, and a
        # wrapped row of avatar-and-number pairs never lines up with anything.
        # One class for both columns, and no `hidden` rule on either: a cell
        # renders the grouping it is showing and not the other one. Rendering both
        # and hiding one made switching free and everything else twice as
        # expensive — the same bargain `show_all:` stopped making, and the last
        # one left in this reading.
        CHIPS_CLASS = "flex w-full flex-col gap-1"

        # `bg-muted`, not a translucent `bg-background`. The translucent version
        # worked only while the cell underneath was tinted — the moment the ramp
        # moved to the count chip and the cell went plain, every chip was white on
        # white with a hairline round it. A chip needs a surface of its own, not a
        # borrowed one.
        # `data-person-hover`: the pointer is on a chip of the same person,
        # anywhere in the month (`event-calendar#markPerson`), and every one
        # of theirs takes a solid primary border, the dashed free ones too.
        ASSIGNEE_CLASS = "flex w-full items-center gap-1 overflow-hidden rounded-md " \
                         "border border-border/40 bg-muted px-1 py-0.5 text-foreground " \
                         "data-person-hover:border-solid data-person-hover:border-primary"


        # An intervention chip is two levels: the clock and who is on it above,
        # what it is below. It is the one chip with room to be a card — an
        # operator chip is a face and a number and has nothing to put on a second
        # line.
        # The same tinted pair the bars wear, rather than a fixed `bg-muted`: an
        # intervention has a category and an operator does not, so this is the one
        # workload chip that carries `data-color`. Uncoloured, `--event-color` is
        # `--muted-foreground` and twelve per cent of it over the page is within a
        # hair of `bg-muted` — so a calendar that names no colours looks exactly
        # as it did before this could carry one.
        # The one class in this gem whose rules live in `shadcn.css` rather than
        # here, and the stylesheet carries the reason. The short version: this
        # chip is ours, so no parity check owns its classes, and 390 bytes
        # repeated on 68 chips was 24 KB of a dense month.
        #
        # It absorbs `CROSSING_CLASS` too, which the hours reading still uses
        # the ordinary way — the two readings draw a cut edge alike and only
        # this one draws enough chips for it to weigh anything.
        ITEM_CLASS = "shadcn-event-calendar-chip"


        # Text tokens, never the ramp's colour: the tint says how much, the
        # numerals stay ink.
        TALLY_CLASS = "ml-auto shrink-0 text-xs font-medium tabular-nums"
        # A free operator's chip: the busy chip's shape, dashed, on the page
        # rather than on `bg-muted`, and its face in the neutral pair rather
        # than a status's green or red.
        FREE_CLASS = "border-dashed border-muted-foreground/50 bg-transparent text-muted-foreground"
        FREE_FACE_CLASS = "bg-muted! text-muted-foreground!"
        # Dressed as the tooltip is (`Tooltip::Content`): its `foreground`
        # ground and `background` words, so a host that recolours its
        # tooltips by swapping that pair recolours this card too. The title at
        # 14px bold over a rule at 15%, the jobs at 14px, their time at 12px.
        JOBS_CARD_CLASS = "w-64 rounded-md border-0 bg-foreground px-3 py-2.5 text-background shadow-md"
        JOBS_HEAD_CLASS = "border-b border-background/15 pb-2"
        JOBS_TITLE_CLASS = "block text-sm leading-snug font-bold"
        PHONE_LINK_CLASS = "mt-0.5 inline-block text-xs tabular-nums text-background/70 no-underline " \
                           "hover:underline focus-visible:underline focus-visible:outline-none"
        PERSON_LINK_CLASS = "text-xs text-background/70 underline underline-offset-2 hover:text-background " \
                            "focus-visible:outline-none"
        JOB_LINK_CLASS = "flex items-baseline gap-2 text-sm leading-snug text-background no-underline " \
                         "hover:underline focus-visible:underline focus-visible:outline-none"
        # The same chip, so the column keeps its rhythm rather than ending in a
        # different shape.
        # Only there when the cap is on: uncapped, the chips it was counting are
        # all on the page and a "+22" under them would be counting nothing.
        # `text-foreground`, not muted: the chip's surface became `bg-muted` when
        # the cell stopped being tinted, and muted-on-muted is 4.34:1 — the same
        # pair the avatar fallback was already excluded for — sixteen hundredths
        # under, there.
        # Rendered only when there is a remainder, which `show_all:` removes.
        REST_CLASS = "justify-center text-[0.65rem] font-medium"

        # Above a dozen on the busiest day, a cell stops naming its events at any
        # width and shows the strip instead — the rule being that **a cell either
        # names its events or shows their shape, never half of each**.
        #
        # Twelve is where "+N" stops carrying its weight. Three bars and "+9" is
        # still a sentence: here are the next three, there are a few more. Three
        # bars and "+79" is not — the three are an arbitrary sample, the number is
        # the only information on the cell, and the events it is counting are
        # invisible until you open the day. The marks say all eighty-two.

        # Rows at a width that would otherwise get the grid.
        #
        # `max-lg:hidden` rather than a condition in Ruby: below `lg` the rows
        # are already what is drawn, so the button has nothing to change, and the
        # server cannot know which side of the breakpoint it is rendering for.
        # Hiding it in CSS is the only place that knows.
        #
        # `aria-pressed` and not a second radio menu: two states, one of which is
        # "leave it alone", is what a toggle is for. The grouping next to it is a
        # menu because a third cut is the obvious next question; a third
        # *arrangement* is not — see `ARRANGEMENTS`.

        # SPIKE — the hour axis on or off. Named for what it shows rather than
        # for the shape it makes, the way `Show all` is: a person reading the
        # toolbar is choosing between crews and clock, not between two layouts.

        # Every chip, or the cap and its "+N": a checkbox in the options panel,
        # under the grouping, rather than a toggle on the toolbar. The toggle's
        # label named a state — pressed, it was a solid button reading "Show
        # all", which reads as well as "showing all" as "press to show all" —
        # and a checkbox says which without a second look. It is a display
        # setting beside the grouping, as the cap it lifts is one in the
        # preferences, and the toolbar is one button lighter on a phone. A link
        # when `show_all_url:` names the other state, `showAll` otherwise. It
        # was a `Switch` once, and a link it has to be: what it changes is
        # what the server renders.
        def show_all_item
          return unless chip_limit?

          href = show_all_url&.call(!show_all)

          safe_join([
            render(DropdownMenu::Separator::Component.new),
            render(DropdownMenu::CheckboxItem::Component.new(
              checked: show_all,
              **(href ? { as: :a, href: } : { "data-action": "click->shadcn--event-calendar#showAll" })
            )) { shadcn_t("event_calendar.group.show_all") }
          ])
        end

        # Only the extra action goes here: the radio item already carries the
        # dropdown's own, and `data-action` is concatenated rather than replaced.

        def cell_body(day, on_day:, assignees:, hidden:, heads: [])
          [
            tag.span(safe_join([ day_marker(day), head_faces(heads), count_chip(on_day.size) ].compact),
                     "data-slot": "event-calendar-day-head", class: HEAD_CLASS),
            if by_assignee? then assignee_chips(assignees, free_on(day, assignees, heads), on_day, day)
            else item_chips(on_day, day)
            end
          ].compact
        end

        # Three faces and a "+2", busiest first. Identity is the initials or the
        # picture, never the colour — every avatar here is the same neutral, which
        # is what stops a fourth operator from needing a fourth hue.
        # In rows (`arrangement: :rows`) every operator is shown, on the two
        # scrolling lines of `STRIP_TOKENS`, and no "+N": the cap is the grid's,
        # where a cell has no room to scroll.
        #
        # The free ones (`free_on`) close the list, a count of nothing each:
        # in the grid they share the cap with the busy ones, after them.
        def assignee_chips(tallies, free = [], on_day = [], day = nil)
          everyone = tallies + free.map { |assignee| [ assignee, 0 ] }
          return if everyone.empty?

          shown = show_all || arrangement == :rows ? everyone : everyone.first(max_chips)

          tag.span(
            safe_join(shown.map do |assignee, count|
              count.zero? ? free_chip(assignee) : assignee_chip(assignee, count, jobs_of(assignee, on_day), day)
            end +
                      # The ones left out, not all of them: `tallies.size` read
                      # "+4" under a day's four operators, all four on show.
                      [ rest_chip(everyone.size - shown.size) ].compact),
            "data-slot": "event-calendar-day-assignees", class: CHIPS_CLASS
          )
        end

        #
        # With the jobs of the day (`jobs`), the chip opens on hover a blue
        # card that lists them, each a link (`job_url:`): a hover card rather
        # than a tooltip, because a tooltip closes as the pointer leaves the
        # chip and its links could not be reached.
        def assignee_chip(assignee, count, jobs = [], day = nil)
          body = safe_join([
            # The face every other chip of the calendar wears (`chip_face`,
            # the `Assignee` tag), not a round avatar of its own.
            tag.span(chip_face(assignee), class: "flex shrink-0"),
            tag.span(assignee.name, class: NAME_CLASS),
            tag.span(count, class: TALLY_CLASS)
          ])
          chip = { "data-slot": "event-calendar-day-assignee", "data-person": assignee.name, class: ASSIGNEE_CLASS }
          return tag.span(body, **chip, title: "#{assignee.name}: #{count}") if jobs.empty? && !@person_url

          person_card(assignee, chip, body, jobs: job_rows(jobs, day))
        end

        def person_card(assignee, chip, body, jobs: nil)
          @person_cards = true
          data = { name: assignee.name, phone: person_phone(assignee), url: @person_url&.call(assignee),
                   jobs: jobs.to_a, free: jobs.nil? }.compact
          tag.span(body, **chip, tabindex: 0, "data-state": "closed", "data-event-calendar-person-card": data.to_json)
        end

        def person_phone(assignee)
          @person_phone&.call(assignee).to_s.strip.presence
        end

        # The day's jobs of one person, in the order the day happens.
        def jobs_of(assignee, on_day)
          on_day.select { |event| event.assignees.any? { |one| one.name == assignee.name } }
                .sort_by(&:starts_at)
        end

        def job_rows(jobs, day)
          jobs.map do |event|
            [ (I18n.l(event.starts_at, format: "%H:%M") unless event.all_day?),
              event.subtitle.presence || event.title,
              (@job_url ? @job_url.call(event, day) : event.url).presence ]
          end
        end

        def reading_layer = safe_join([ person_card_layer, event_popover_layer ].compact)

        def person_card_layer
          return unless @person_cards

          card = tag.div(class: HoverCard::Content::Component.new.css_classes(JOBS_CARD_CLASS),
                         hidden: true, "data-state": "closed", "data-slot": "event-calendar-day-assignee-jobs",
                         "data-shadcn--event-calendar-person-card-target": "card") do
            safe_join([ person_head, person_jobs, person_free, person_link, job_templates, jobs_arrow ])
          end
          tag.div(card, style: "display:contents", "data-controller": "shadcn--event-calendar-person-card")
        end

        def person_head
          tag.div(class: JOBS_HEAD_CLASS) do
            safe_join([
              tag.p(class: JOBS_TITLE_CLASS, "data-shadcn--event-calendar-person-card-target": "name"),
              tag.a(class: PHONE_LINK_CLASS, hidden: true, tabindex: -1,
                    "data-shadcn--event-calendar-person-card-target": "phone")
            ])
          end
        end

        def person_jobs
          tag.ul(class: "mt-2 flex flex-col gap-1", hidden: true,
                 "data-shadcn--event-calendar-person-card-target": "jobs")
        end

        def person_free
          tag.p(shadcn_t("event_calendar.free_note"), class: "mt-2 text-sm leading-snug", hidden: true,
                "data-shadcn--event-calendar-person-card-target": "free")
        end

        def person_link
          tag.p(class: "mt-2 border-t border-background/15 pt-2", hidden: true,
                "data-shadcn--event-calendar-person-card-target": "person") do
            tag.a(shadcn_t("event_calendar.person_link"), **@job_link, class: PERSON_LINK_CLASS, tabindex: -1,
                  "data-shadcn--event-calendar-person-card-target": "personLink")
          end
        end

        def job_templates
          time = tag.span(class: "shrink-0 text-xs tabular-nums text-background/70", "data-job": "time")
          label = tag.span(class: "min-w-0 truncate", "data-job": "label")
          safe_join([
            tag.template(tag.li(tag.a(safe_join([ time, label ], " "), **@job_link, class: JOB_LINK_CLASS,
                                                                               tabindex: -1)),
                         "data-shadcn--event-calendar-person-card-target": "jobLink"),
            tag.template(tag.li(tag.span(safe_join([ time, label ], " "), class: JOB_LINK_CLASS)),
                         "data-shadcn--event-calendar-person-card-target": "jobText")
          ])
        end

        # The tooltip's own arrow (`Tooltip::Content`), which the floating
        # layer places on the side the card opened on: it moves any
        # `[data-slot$=-arrow]` inside the content.
        def jobs_arrow
          tag.span("data-slot": "event-calendar-day-assignee-jobs-arrow", style: "position:absolute;display:block") do
            tag.span(class: Tooltip::Content::Component::ARROW_CLASSES, style: "display:block")
          end
        end

        # The roster's people with no job on a working day of the month, by
        # name: not on a weekend, not outside the month, not who marks the
        # day's head (`heads`, an absence names its person first).
        def free_on(day, tallies, heads)
          # Saturday and Sunday whatever `weekend:` says: someone "free" on a
          # Sunday tells the planner nothing.
          return [] if @roster.empty? || WEEKEND_DAYS.include?(day.wday) || month.outside?(day)

          taken = tallies.map { |assignee, _| assignee.name } +
                  heads.filter_map { |event| event.assignees.first&.name }
          @roster.reject { |assignee| taken.include?(assignee.name) }.sort_by { |assignee| assignee.name.to_s }
        end

        # An operator on no job that day: the same chip, dashed, with no
        # number, and a face without a status (nothing to sign).
        #
        # Its card, the busy chips' own, says it is on no job that day.
        def free_chip(assignee)
          body = safe_join([
            tag.span(
              render(Assignee::Component.new(
                name: assignee.name, initials: assignee.initials, image: assignee.image, label: assignee.name,
                tooltip: false, class: FACE_TAG_CLASS, fallback_class: "#{FACE_TAG_INITIALS_CLASS} #{FREE_FACE_CLASS}"
              )),
              class: "flex shrink-0"
            ),
            tag.span(assignee.name, class: NAME_CLASS)
          ])
          chip = { "data-slot": "event-calendar-day-assignee", "data-free": "true", "data-person": assignee.name,
                   class: "#{ASSIGNEE_CLASS} #{FREE_CLASS}" }
          person_card(assignee, chip, body)
        end

        # One chip per intervention, in the order the day happens: the clock, who
        # it is for, and how many people it takes.
        #
        # A cell is its crossing jobs on the lanes they hold all week, then
        # everything else in the order `#day_sort_key` puts it.
        #
        # The lanes are what makes a five-day job read as one band across five
        # cells instead of five chips that happen to share a title: it keeps its
        # line even on a day when the line above it is empty, which is what the
        # `nil`s are for. Ordering alone could not do it — a second crossing job
        # starting halfway through the first moves the first one the day the
        # second ends.
        def item_chips(items, day)
          return if items.empty?

          rows = cell_rows(items, day)
          shown = show_all ? rows : rows.first(max_chips)

          tag.span(
            safe_join(shown.map { |item| item ? item_chip(item, day) : held_lane } +
                      [ rest_chip(items.size - shown.compact.size) ].compact),
            "data-slot": "event-calendar-day-items", class: CHIPS_CLASS
          )
        end

        # One-day all-day jobs on rows the whole week holds open, then the
        # crossing ones on the lanes they keep, then the rest.
        #
        # The reservation is what makes a five-day job read as one band: without
        # it the crossing rows start wherever that day's one-day jobs leave
        # them, and the same job sat on row one in some cells and row two in
        # others. `items` is already in band order, so the partition only has to
        # lift the first band above the lanes.
        def cell_rows(items, day)
          crossing = schedule.crossing_on(day)
          singles, rest = (items - crossing.compact).partition do |item|
            item.all_day_on?(day) && !item.multi_day?
          end

          singles + Array.new(held_rows(day, singles.size, crossing)) + crossing + rest
        end

        # A row is only worth holding on a day that has something to align. A
        # day with no crossing job is not part of any band, so reserving there
        # bought an empty row and nothing else — which is what a Monday with
        # eleven jobs and no fit-out was showing.
        def held_rows(day, taken, crossing)
          return 0 if crossing.compact.empty?

          [ schedule.singles_room(day) - taken, 0 ].max
        end

        # A lane this day does not use, kept open so the day that does use it
        # finds it in the same place. Invisible rather than absent, and built
        # from a chip's own parts rather than given a height — the first version
        # left out the head's wrapper, came out 45px against a chip's 53, and
        # put the band it was aligning eight pixels off.
        def held_lane
          tag.span(
            safe_join([
              tag.span(tag.span("\u00A0", class: CHIP_TEXT_CLASS), class: CHIP_HEAD_CLASS),
              tag.span(tag.span("\u00A0", class: TIME_CLASS), class: CHIP_FOOT_CLASS)
            ]),
            "data-slot": "event-calendar-day-held", class: [ ITEM_CLASS, "invisible" ],
            "aria-hidden": "true"
          )
        end

        def item_chip(item, day)
          chip_shell(
            item, day, chip_body(item, day),
            "data-slot": "event-calendar-day-item", class: ITEM_CLASS,
            # The chip's one line is the client where the host gave one: the
            # job's own title is what a hover names, as on the hours' chips.
            title: item.title,
            "data-color": item.color,
            style: color_style(item).presence,
            **crossing_attributes(item, day)
          )
        end

        # What the cap actually hid, counted rather than derived. It used to be
        # `total - max_chips`, which was the same number only while every row held a
        # chip: once a row could be a held lane or a hole in the crossing band,
        # a cell of three jobs drew two and said nothing about the third.
        def rest_chip(hidden)
          return if hidden <= 0

          tag.span("+#{hidden}", "data-slot": "event-calendar-day-rest",
                   class: "#{ASSIGNEE_CLASS} #{REST_CLASS}")
        end


        # The number, and — in the rows layout only — the weekday beside it. A
        # column heading cannot serve a row, so each row carries its own.
      end
    end
  end
end
