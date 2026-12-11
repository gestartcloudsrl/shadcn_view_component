# frozen_string_literal: true

module Shadcn
  module EventCalendar
    # What one job looks like as a chip, and what a day's total looks like as a
    # badge — the two things the workload and hours readings genuinely share.
    #
    # They are here rather than on `EventCalendar::Component` because the events
    # reading draws neither: it draws bars and marks. And they are here rather
    # than on `Workload::Component` because hours draws both and is not a kind
    # of workload — it is a third reading that happens to want the same chip, so
    # that what the two differ in is the axis, not what an intervention looks
    # like.
    #
    # Included, so the constants resolve through the ancestor chain from either
    # component without qualification.
    module Chips
      include Faces

      # What a job that crosses days wears. Two things saying one thing, on
      # purpose — the same redundancy the events reading's bars have, where the
      # flat edge and the position both say "this continues".
      #
      # **The flat edge alone was not enough here.** It reads when chips sit in
      # a row — the strip below `lg`, the hours axis — because an edge that
      # runs off the end of something is a shape you can see. In a grid cell
      # they are stacked at full width, so a squared corner says nothing, and
      # two days of one job looked like two jobs.
      #
      # So the rail: a thread of the event's own colour down the left of any
      # chip that continues in either direction, which survives a stacked cell
      # and a narrow one. `data-[continues-after]` sets it too, so the first day
      # of a job is marked as much as its middle.
      # A rail on the edges where the chip was *cut*, so a day of a five-day job
      # says which day of it this is: the first has a rail on its right only,
      # the last on its left only, the ones between on both. The two rules for
      # `continues-after` used to name `border-l` as well, which made them
      # duplicates of the pair above and left the direction undrawn — every day
      # of a job rendered identically, with a left rail, including the day it
      # started on, which then read as continuing from a day before it.
      # Logical edges, not physical ones. `continues-before` and
      # `continues-after` are positions in *time*, and in a right-to-left locale
      # "before" is the right-hand end — `border-s`/`border-e` follow the reading
      # direction the browser has already resolved, `border-l`/`border-r` cannot.
      # These parts are the port's own, with no upstream class string to stay
      # identical to, so the choice is free here in a way it is not in the
      # families that are 1:1 — and upstream is physical almost everywhere.
      # `direction_spec` holds it: with `border-l` restored, its RTL example is
      # the one that fails. The hours axis still positions with `left`, which is
      # a separate job — see the todo.
      # How much of its colour an event's ground takes: 12% unless the host
      # sets `--event-calendar-chip-tint`, so an app can make the calendar
      # more vivid without forking a class. The ink stays readable well past
      # it (16:1 at 12%, over 10:1 at 36%); what gives first is a face's
      # 10px initials, which sit on a 10% tint of their own over this one.
      CHIP_TINT_CLASS = "bg-[color-mix(in_oklab,var(--event-color)_var(--event-calendar-chip-tint,12%),transparent)]"
      CROSSING_CLASS = "data-[continues-before]:rounded-s-none data-[continues-after]:rounded-e-none " \
                       "data-[continues-before]:border-s-2 data-[continues-before]:border-s-[var(--event-color)] " \
                       "data-[continues-after]:border-e-2 data-[continues-after]:border-e-[var(--event-color)]"
      # And what the rail cannot say: how long. `date_span` is how the agenda
      # has always said it, so the two agree.
      # No colour of its own: it inherits the chip's `--event-ink`, which is the
      # ink chosen to be readable on that chip's tint. `text-muted-foreground`
      # was grey on a green chip at 4.22 against a 4.5 threshold — a violation
      # that only surfaced once a fixture put a crossing job on a coloured chip.
      # And not the ink at `opacity-70` either, which reads as secondary and
      # measures 3.48: opacity buys the look by spending the contrast.
      SPAN_CLASS = "min-w-0 shrink truncate text-[0.65rem] tabular-nums"

      def crossing_attributes(item, day)
        { "data-continues-before": ("true" if item.start_date < day),
          "data-continues-after": ("true" if item.end_date > day) }
      end

      # ---- the workload reading -------------------------------------------
      #
      # A third way to read a cell, behind `reading: :workload`.
      #
      # The cell stops being a list and becomes a *measure*: a tint for how
      # much work the day holds, a count, and who did it.
      #
      # `CEILING` is where the ramp tops out — twenty-five and above
      # are the same colour, because a scale that keeps stretching to its worst
      # day flattens every other day into nothing.
      CEILING = 25
      # One hue, light to dark, which is the only correct shape for a
      # sequential scale — a green-amber-red "load" ramp is a rainbow wearing a
      # hard hat, and it makes 12 look like a different *kind* of day from 13
      # rather than a busier one. `--primary` so the ramp is the host's own
      # colour, and so dark mode gets its own direction rather than a flip:
      # `--primary` is near-black on a white surface and near-white on a dark
      # one, so "more" is always "more prominent".
      # The ramp runs almost its whole length rather than the fifth it started
      # at, and what bought the other four fifths is `INK_FLIPS_AT`:
      # a heat map capped at whatever keeps dark-on-light readable is a heat map
      # with no heat in it — 2 and 29 came out the same grey. Past the flip the
      # cell wears `--primary-foreground`, which is the ink that colour is *for*,
      # so both halves of the scale are legible and the whole of it is visible.
      #
      # 85 rather than 100 so the busiest day is still a cell rather than a
      # hole; 55 measured, not chosen — `--foreground` on a 60% tint is 4.4:1,
      # which AA does not take.
      # Two ways to cut the same day. Both are rendered and one is hidden, so
      # switching is a `data-group` on the root and no round trip — a spike can
      # afford the duplicate because both lists are capped at three chips.
      # Three ways of reading a month, and they are three different questions
      # about what a day *is*: a list of events, a quantity of work, or a
      # timeline. `:events` is the name; `:auto` is what it was called before
      # the other two existed and stays a synonym, because the gem is published
      # and a host's `reading: :auto` must keep working.

      TINT = 85

      INK_FLIPS_AT = 55

      HEAD_CLASS = "flex w-full items-center justify-between gap-1"
      # The one thing that wears the ramp. Its fill is the tint and nothing else
      # — no surface of its own — so a quiet day is an outline and a full one is
      # a solid pill, and the flip to `--primary-foreground` past the halfway
      # mark is the chip's own business rather than the whole cell's.
      COUNT_CLASS = "border-border/40 bg-transparent px-1.5 py-0 text-[0.65rem] " \
                           "tabular-nums text-foreground data-[heavy]:text-primary-foreground"
      # One chip per operator, the width of the cell, stacked. Full width rather
      # than an inline row of faces because the tally has to line up down the
      # column — that is what makes two days comparable at a glance, and a
      # wrapped row of avatar-and-number pairs never lines up with anything.
      # One class for both columns, and no `hidden` rule on either: a cell
      # renders the grouping it is showing and not the other one. Rendering both
      # and hiding one made switching free and everything else twice as
      # expensive — the same bargain `show_all:` stopped making, and the last
      # one left in this reading.

      # Plain text on the foot, after the marks, no badge of its own, and the
      # first thing the foot gives up. Not at a width: a compact chip at 105px
      # with one face has room for it, an extended one at 180px with three
      # faces and both marks does not. So the clock sits in `CLOCK_CLASS`, the
      # room between the marks and the people, one line tall, wrapping and
      # clipped, behind an empty item: when the clock does not fit beside that
      # item it wraps onto the hidden second line, and when it fits it shows,
      # whole, never truncated.
      # The empty item is a strut, a line tall: at no height the first line
      # was no height either, and the wrapped clock landed on top of it, in
      # view, cut at the room's edge.
      CLOCK_CLASS = "flex h-4 min-w-0 flex-1 flex-wrap overflow-hidden"
      CLOCK_STRUT_CLASS = "h-4 w-0"
      TIME_CLASS = "shrink-0 whitespace-nowrap text-[0.625rem] leading-4 font-bold tabular-nums"
      # `bg-muted`, not a translucent `bg-background`. The translucent version
      # worked only while the cell underneath was tinted — the moment the ramp
      # moved to the count chip and the cell went plain, every chip was white on
      # white with a hairline round it. A chip needs a surface of its own, not a
      # borrowed one.

      # No `sm:` gate on either of these any more. They were hidden on a phone
      # because a 46px grid cell could not hold a name — and below `lg` there is
      # no grid now, there is a row three hundred pixels wide. A breakpoint rule
      # written for a layout that no longer exists at any width is a rule that
      # only ever hides things.

      # `min-h-6` is what a head with a crew measures — 24px, not the 16 of the
      # avatar's own `size-4`, which is what guessing it from the class got
      # wrong. Given to every head whether or not it has one, so a chip is a
      # chip: without it a reserved row came out 45px against a real 53, and
      # the band it was holding open sat at 81 pixels in some cells and 89 in
      # others.
      # A chip that opens a popover is a `button`: the reset a button needs to
      # look like the `span` beside it, and the left alignment it does not
      # have by default.
      CHIP_TRIGGER_CLASS = "cursor-pointer text-left"
      POPOVER_CONTENT_CLASS = "w-80 overflow-hidden p-0"
      POPOVER_LOADING_CLASS = "flex min-h-24 items-center justify-center text-muted-foreground"
      # The chip reads in two lines, variant A of the design's "Card varianti
      # layout": the head (kind, client), then the foot (the marks, the clock,
      # and the people pushed to the far end).
      CHIP_HEAD_CLASS = "flex min-h-4 items-center gap-1"
      CHIP_FOOT_CLASS = "flex min-h-4.5 items-center gap-1"
      CHIP_KIND_CLASS = "size-3.5 shrink-0 text-foreground"
      # The two marks are `Badge`s squared down to 14px: the attachment on
      # `secondary`; the done check bare, on `ghost`, with the icon itself in
      # the signed green and grown to fill the 14px the tile used to. The
      # green is a signed face's ink (`--signed-foreground`) where the host
      # has one: `--success` fell to 2.6:1 on a red or violet chip at 20%,
      # under the 3:1 an icon needs. Then `--success`, then `--primary`.
      CHIP_MARK_CLASS = "size-3.5 rounded-[3px] p-0 [&>svg]:size-2.5"
      CHIP_ATTACHMENT_CLASS = "text-muted-foreground"
      CHIP_DONE_CLASS = "rounded-none text-[var(--signed-foreground,var(--success,var(--primary)))] " \
                        "[&>svg]:size-3.5 [&>svg]:stroke-[3]"
      # As many faces as the foot has room for, then "+n" with the others
      # named in a Tooltip. The server draws three, which is what a page
      # without the `event-calendar-people` controller keeps; the controller
      # measures the foot and moves the split. `min-w-0` so that, until it
      # has, a crew too wide for the chip is cut at the chip's edge rather
      # than running past it.
      CHIP_PEOPLE_CLASS = "ms-auto flex min-w-0 shrink-0 items-center gap-0.5 overflow-hidden"
      CHIP_PEOPLE_FACE_CLASS = "flex shrink-0"
      # The whole row of faces is the "+n" Tooltip's trigger, not the count
      # alone: a 9px "+2" was too small a target, and the Tooltip flickered
      # open and shut as the pointer crossed its edge.
      CHIP_PEOPLE_TRIGGER_CLASS = "flex min-w-0 items-center gap-0.5"
      CHIP_PEOPLE_CAP = 3
      CHIP_PEOPLE_MORE_CLASS = "ps-px text-[0.5625rem] font-bold text-foreground"
      # The "+n" roll reads like the day's absentees (`HEAD_ROLL_*`): the
      # status once as a heading, then a dot and a full name per person, red
      # for who is still pending, green for the rest.
      CHIP_ROLL_DONE_DOT_CLASS = "size-1.5 shrink-0 rounded-full bg-[var(--success,var(--primary))]"

      CHIP_TEXT_CLASS = "min-w-0 flex-1 truncate text-left text-xs leading-tight font-bold"
      # Text tokens, never the ramp's colour: the tint says how much, the
      # numerals stay ink.

      def share(count)
        [ count, CEILING ].min.fdiv(CEILING) * TINT
      end

      # The ramp crosses as a custom property rather than as a background, so
      # that *which element wears it* is a CSS decision. The grid paints the
      # cell; the rows layout paints only the count chip and leaves the row
      # plain. An inline background could not have been moved — a media query
      # cannot outrank a style attribute without `!important`.
      # One element wears the ramp, at every width: the count chip. Painting the
      # whole cell was the first design and it read as a *state* — selected,
      # disabled — where the same colour on the chip reads as the measure it is.
      #
      # Everything that existed only to survive a tinted cell went with it: the
      # ink flip on the cell, the ring that put today's circle back, and six CSS
      # rules that moved the tint between the two layouts. An inline
      # `background-image` is enough once nothing has to move it.
      def tint(count)
        "background-image:linear-gradient(#{ramp(count)},#{ramp(count)})"
      end

      def ramp(count)
        "color-mix(in oklab, var(--primary) #{share(count).round(2)}%, transparent)"
      end

      def count_chip(count)
        return if count.zero? || !counts

        render(Badge::Component.new(
        variant: :outline, class: COUNT_CLASS,
        "data-slot": "event-calendar-day-count",
        "data-heavy": ("true" if share(count) > INK_FLIPS_AT),
        style: tint(count)
        ).with_content(count.to_s))
      end

      # Three faces and a "+2", busiest first. Identity is the initials or the
      # picture, never the colour — every avatar here is the same neutral, which
      # is what stops a fourth operator from needing a fourth hue.

      # The clock for *this* day, not the job's first one. A chip is drawn on
      # every day a job covers, and it read "9:00 AM" on all of them — on the
      # third day of a three-day fit-out that is a time nothing happened at.
      # What a day wants to know is when the work is on it: the hour it starts
      # if it starts here, the hour it stops if it stops here, and nothing at all
      # if it does neither: the whole day is the default, so it goes unsaid and
      # the head carries a clock only when there is an hour to read.
      def chip_clock(item, day)
        return if item.all_day_on?(day)
        return chip_time(item) if item.start_date == day
        return unless item.ends_at.respond_to?(:hour)

        shadcn_t("event_calendar.until", time: I18n.l(item.ends_at, format: time_format))
      end

      # The chip's two lines, for every reading that draws one.
      def chip_body(item, day)
        safe_join([ chip_head(item), chip_foot(item, day) ])
      end

      def chip_head(item)
        tag.span(safe_join([ chip_kind(item), chip_text(item) ].compact),
                 "data-slot": "event-calendar-day-chip-head", class: CHIP_HEAD_CLASS)
      end

      # The done check before the attachment: whether the job is closed is
      # the first thing the foot answers.
      def chip_foot(item, day)
        tag.span(
        safe_join([
          (chip_mark("check", "done", CHIP_DONE_CLASS, item.done_label, variant: :ghost) if item.done?),
          (if item.attachment?
             chip_mark("paperclip", "attachment", CHIP_ATTACHMENT_CLASS, item.attachment_label, variant: :secondary)
           end),
          (if item.multi_day?
             tag.span(date_span(item), "data-slot": "event-calendar-day-span", class: SPAN_CLASS)
           end),
          (if (clock = chip_clock(item, day))
             tag.span(safe_join([ tag.span("", "aria-hidden": "true", class: CLOCK_STRUT_CLASS),
                                  tag.span(clock, "data-slot": "event-calendar-day-time", class: TIME_CLASS) ]),
                      "data-slot": "event-calendar-day-clock", class: CLOCK_CLASS)
           end),
          chip_people(item)
        ].compact),
        "data-slot": "event-calendar-day-chip-foot", class: CHIP_FOOT_CLASS
        )
      end

      # What a chip is made of, once the host has said what a press on it does
      # (`event_popover:`).
      #
      # - An event the host opens in a frame (its `attributes` name a
      #   `turbo_frame`) is a button carrying the event's `url` and its frame
      #   id; the calendar's one popover (`event_popover_layer`) loads it.
      # - Any other event with a `url` is a plain link, with its attributes.
      # - Everything else, and every chip without `event_popover:`, is the
      #   `span` it always was.
      #
      # The frame's id is the event's and the day's, and the host's preview
      # answers whichever asked.
      def chip_shell(item, day, body, **chip_attributes)
        # A done job steps back to half (`data-done`, in `shadcn.css`): the
        # day's open work reads first, and a hover brings the chip back.
        chip_attributes[:"data-done"] = "true" if item.done?
        return tag.span(body, **chip_attributes) unless event_popover && item.url.present?
        return tag.a(body, href: item.url, **merge_attributes(chip_attributes, item.attributes).symbolize_keys) unless popover_frame?(item)

        @event_popovers = true
        tag.button(body, **chip_attributes, type: "button",
                         class: [ chip_attributes[:class], CHIP_TRIGGER_CLASS ].flatten.compact.join(" "),
                         "aria-haspopup": "dialog", "aria-expanded": "false", "data-state": "closed",
                         "data-event-calendar-popover-src": item.url,
                         "data-event-calendar-popover-frame": "event-calendar-popover-#{item.id || item.object_id}-#{day.iso8601}")
      end

      def event_popover_layer
        return unless @event_popovers

        target = "data-shadcn--event-calendar-popover-target"
        content = render(Popover::Content::Component.new(**popover_content_attributes, "data-shadcn--popover-target": nil,
                                                                                         target => "content")) do
          content_tag("turbo-frame", popover_loading, target: "_top", "data-slot": "event-calendar-popover-frame",
                                                      target => "frame")
        end
        tag.div(safe_join([ content, tag.template(popover_loading, target => "loading") ]),
                style: "display:contents", "data-controller": "shadcn--event-calendar-popover")
      end

      def popover_frame?(item)
        attributes = normalize_attributes(item.attributes)
        (attributes.dig("data", "turbo_frame") || attributes["data-turbo-frame"]).present?
      end

      def popover_content_attributes
        extra = event_popover.is_a?(Hash) ? event_popover : {}
        merge_attributes({ class: POPOVER_CONTENT_CLASS, "aria-label": shadcn_t("event_calendar.event_detail") },
                         extra).symbolize_keys
      end

      def reading_layer = event_popover_layer

      def popover_loading
        tag.span(render(Spinner::Component.new), class: POPOVER_LOADING_CLASS)
      end

      # The event's own icon, or the host's `default_icon:` for one that has
      # none: always the first thing on the chip's head when there is either.
      def chip_kind(item)
        icon = item.icon || default_icon
        return unless icon

        render(Icon::Component.new(icon, class: CHIP_KIND_CLASS, "aria-hidden": "true",
                                         "data-slot": "event-calendar-day-kind"))
      end

      def chip_mark(icon, name, tone, label, variant: :default)
        render(Badge::Component.new(variant:, class: "#{CHIP_MARK_CLASS} #{tone}",
                                    "data-slot": "event-calendar-day-#{name}")) do
          safe_join([ render(Icon::Component.new(icon, "aria-hidden": "true")),
                      tag.span(label || shadcn_t("event_calendar.#{name}"), class: "sr-only") ])
        end
      end

      # The client, where the host gave one, else the title: the line a
      # dispatcher looks for. The whole of it is in the chip's `title`.
      def chip_text(item)
        tag.span(item.subtitle || item.title,
                 "data-slot": "event-calendar-day-text",
                 class: CHIP_TEXT_CLASS)
      end

      # Drawn even empty, so the foot keeps the people's place at the far end.
      # Every face is in the markup, the ones past the cap `hidden`, so the
      # controller can show them without asking the server.
      def chip_people(item)
        people = item.assignees
        return tag.span("data-slot": "event-calendar-day-people", class: CHIP_PEOPLE_CLASS) if people.empty?

        target = "data-shadcn--event-calendar-people-target"
        faces = people.each_with_index.map do |assignee, index|
          tag.span(chip_face(assignee), class: CHIP_PEOPLE_FACE_CLASS, hidden: index >= CHIP_PEOPLE_CAP,
                                        target => "face", "data-label": assignee_label(assignee))
        end
        tag.span(chip_people_tooltip(people, faces),
                 "data-slot": "event-calendar-day-people", class: CHIP_PEOPLE_CLASS,
                 "data-controller": "shadcn--event-calendar-people")
      end

      # The count names the hidden ones to a screen reader; the Tooltip is for
      # the pointer and names the whole crew, the shown faces too, so who has
      # signed and who has not is read in one place, as the day's "+n" does
      # for the absent. Its roll is `aria-hidden`, so no name is read twice.
      #
      # The count is drawn for every crew, hidden while everyone shows, and the
      # Tooltip opens only while it shows: with no "+n" there is no one the row
      # does not already name. That is the controller's to switch, since it is
      # the one that moves the split; a page without it keeps the Tooltip on.
      def chip_people_tooltip(people, faces)
        rest = people.drop(CHIP_PEOPLE_CAP).map { |assignee| assignee_label(assignee) }
        target = "data-shadcn--event-calendar-people-target"
        count = tag.span("+#{rest.size}", role: "img", "aria-label": rest.join(", "), target => "count",
                                          "data-slot": "event-calendar-day-people-more", class: CHIP_PEOPLE_MORE_CLASS)
        more = tag.span(count, class: CHIP_PEOPLE_FACE_CLASS, hidden: rest.empty?, target => "more")
        render(Tooltip::Component.new(as: :span)) do |tooltip|
          tooltip.with_trigger(as: :span, type: nil, class: CHIP_PEOPLE_TRIGGER_CLASS, target => "trigger") do
            safe_join(faces + [ more ])
          end
          tooltip.with_tooltip_content(as: :span, class: "block") { chip_people_roll(people) }
        end
      end


      # Pending first, then done, then those with no status, under no heading.
      def chip_people_roll(people)
        groups = people.group_by(&:status)
        order = [ :pending, :done, nil ].select { |status| groups.key?(status) }
        blocks = order.map do |status|
          dot = status == :pending ? HEAD_ROLL_DOT_CLASS : CHIP_ROLL_DONE_DOT_CLASS
          rows = groups[status].map do |assignee|
            tag.span(safe_join([ tag.span("", class: dot), tag.span(assignee.name) ]), class: HEAD_ROLL_ROW_CLASS)
          end
          heading = (tag.span(shadcn_t("event_calendar.assignee_status.#{status}"), class: HEAD_ROLL_REASON_CLASS) if status)
          tag.span(safe_join([ heading, *rows ].compact), class: HEAD_ROLL_GROUP_CLASS)
        end
        tag.span(safe_join(blocks), "aria-hidden": "true", "data-slot": "event-calendar-day-people-roll",
                                    class: HEAD_ROLL_CLASS)
      end

      # The same face a host draws in its own lists: `Assignee`, green unless
      # the person is still pending, the name in the label. No Tooltip of its
      # own: on a chip the faces are a crew, and the "+n" names it whole.
      def chip_face(assignee)
        render(Assignee::Component.new(
          name: assignee.name, initials: assignee.initials, image: assignee.image,
          variant: (assignee.status == :pending ? :alert : :default),
          label: assignee_label(assignee), tooltip: false, class: FACE_TAG_CLASS,
          fallback_class: FACE_TAG_INITIALS_CLASS, "data-status": assignee.status
        ))
      end

      def assignee_label(assignee)
        return assignee.name unless assignee.status

        assignee.label || "#{assignee.name}, #{shadcn_t("event_calendar.assignee_status.#{assignee.status}")}"
      end
    end
  end
end
