# frozen_string_literal: true

module Shadcn
  module EventCalendar
    module Daily
      # One day rather than a month — the *Day* the toolbar's period switch asks
      # for, and what the agenda was always going to become.
      #
      # It inherits `Hours::Component` because a day is where its axis finally
      # has room: the same twenty-four hours that were a twenty-eighth of a page
      # in a month are the whole width here, so a fifteen-minute call is a mark
      # you can see rather than a floor of three pixels.
      #
      # What it shows is a choice, because the two halves answer different
      # questions and a reader wants one or the other or both: the axis says
      # *when the day is busy* and cannot write a name; the agenda says *what
      # each job is* and cannot show a gap.
      class Component < Hours::Component
        include Groupings
        include Day

        SHOWING = %i[axis agenda both].freeze

        # One row, not forty-two, so the frame's month rules have nothing to do
        # here — and the cell grows with its lanes rather than being told a
        # height, because a day with thirty jobs is as tall as it is.
        # No border on the row: the frame already draws one round the whole
        # thing, and `WEEKS_CLASS` separates the rows with `gap-px` over
        # `bg-border`. An inner one was decoration that cost a pixel — and a
        # pixel is what stands between an hour label and the chips it names.
        TOKENS = "[&_[data-slot=event-calendar-day]]:w-full " \
                 "[&_[data-slot=event-calendar-day]]:rounded-md"

        style do
          base { "#{Hours::Component::BASE} #{TOKENS}" }
        end

        # A row with the host's body (`agenda_body:`): the chip on top, the body
        # under it, a rule between rows. The chip is the month's own class, at
        # the list's width.
        AGENDA_CARD_CLASS = "flex flex-col gap-2 border-b border-border py-3 first:pt-1 last:border-b-0"
        AGENDA_CHIP_CLASS = "shadcn-event-calendar-chip rounded-md"
        AGENDA_BODY_CLASS = "min-w-0 px-1"

        # The scrolling grid's focus ring — see `#grid`.
        GRID_FOCUS_CLASS = "outline-none focus-visible:border-ring focus-visible:ring-[3px] " \
                           "focus-visible:ring-ring/50"

        # Its own slot, not the date column's. That column is `w-14` and centres
        # what it holds, which is right for "Tue 4" and wrong for "Katherine
        # Johnson" — it clipped her to "atherine Johnson" and dropped the count
        # to the foot of a stretched row. Borrowing the slot would have meant
        # undoing three of the frame's rules; a name of its own has none to undo.
        #
        # Sticky, as the date column is in `Hours`: below `lg` the track
        # scrolls sideways under it, and a name that scrolled away with it left
        # every row past the first hours saying nothing about whose it was. The
        # background is what the chips pass under; `z-10` keeps them there.
        # `-ms-2 ps-2` takes the row's 8px of padding into the column: at rest
        # the name is where it was, and stuck it keeps that much from the
        # border instead of sitting flush against it. The ruler's pad is the
        # same class, so the scale moves with the tracks.
        RESOURCE_CLASS = "sticky left-0 z-10 -ms-2 flex w-32 shrink-0 items-center gap-1.5 self-stretch " \
                         "bg-background ps-2 pt-1"
        RESOURCE_NAME_CLASS = "min-w-0 flex-1 truncate text-[0.7rem] font-medium"

        attr_reader :showing, :showing_url

        # @param showing [Symbol] `:both`, `:axis` or `:agenda`
        # @param showing_url [#call, nil] given the wanted halves, the URL of
        #   that state. It lived on `Hours::Component` and only this class ever
        #   read it, so an hours host could pass one and get nothing.
        # @param agenda_body [#call, nil] given an `Event`, what the host draws
        #   under it in the day's list — a component, or a string, escaped
        #   unless it is `html_safe` — or `nil` for nothing. With it, a row is no
        #   longer a link: it is an `<li>` that opens with the grid's own chip,
        #   a heading that opens nothing (no popover under `event_popover:`:
        #   it would repeat the body), and holds the host's body below, which
        #   carries the way to the event. A row whose body comes back empty
        #   keeps the chip that opens.
        #   The day is drawn by the server, so no row is ever cloned and the
        #   body is always the host's. A row without it stays as it was; so does
        #   `movable:`, which a row with a body does not pick up. Anything that
        #   does not respond to `call` is the same as `nil`.
        # @param agenda_header [#call, nil] given the selected `Date`, what goes
        #   above the list in place of its date and count — for a host whose
        #   page already names the day. `nil` from the callable keeps the
        #   default. Anything that does not respond to `call` is the same as
        #   `nil`.
        def initialize(showing: :both, showing_url: nil, agenda_body: nil, agenda_header: nil, **attributes)
          @showing = SHOWING.include?(showing&.to_sym) ? showing.to_sym : :both
          @showing_url = showing_url
          @agenda_body = agenda_body if agenda_body.respond_to?(:call)
          @agenda_header = agenda_header if agenda_header.respond_to?(:call)
          super(**attributes)
        end

        def preference_values = { period: :daily, showing:, group:, shape: }

        private :preference_values

        # The scale has to start where the axes do, and here that is not the
        # date column's `w-14`: cut by operator the left column is the name at
        # `w-32`, cut by event there is no column at all. Measured against a row
        # rather than assumed, because the two were 72 pixels apart and every
        # hour label named a time the chips below disagreed with.
        #
        # Absent rather than zero-width when there is no column: the ruler is a
        # `gap-2` flex, so an empty pad would still push the scale eight pixels
        # past the axis.
        def scale
          tag.div(
            safe_join([
              (tag.span("", "data-slot": "event-calendar-ruler-pad", class: RESOURCE_CLASS) if by_assignee?),
              tag.span(safe_join(hour_marks.map { |hour| hour_mark(hour) }), class: RULER_BODY_CLASS)
            ].compact),
            "data-slot": "event-calendar-ruler", class: RULER_CLASS, "aria-hidden": "true"
          )
        end

        # No date column, and not drawn rather than hidden. The title already
        # says which day this is, and in a month the column exists because
        # forty-two rows have to say which is which.
        #
        # Hiding it was the first attempt and lost: `ROWS_TOKENS` sets that slot
        # to `flex`, this would have set it to `none`, and at equal specificity
        # the winner is whichever Tailwind emitted last. The rule a reading has
        # to undo is the one that should not have been rendered — which is the
        # third time this file has learned it.
        def cell_body(day, on_day:, assignees:, hidden:, heads: []) = [ head_faces(heads), day_axis(day) ].compact

        private

        attr_reader :agenda_body, :agenda_header

        # A row with the host's body: the chip, then what the host drew. The
        # chip is the one the month and the axis draw, so the day is read in
        # the same vocabulary; it keeps `data-slot="event-calendar-day-item"`
        # so the done chip's step back applies here too.
        #
        # Under a body the chip is a heading and opens nothing: the popover
        # would repeat what the body already shows, and the way to the event
        # is the host's, inside its body. A row the host left empty keeps the
        # chip that opens, or it would have no way in at all.
        def agenda_item(event, prototype: false)
          return super if agenda_body.nil? || prototype

          body = agenda_body_part(event)
          tag.li(safe_join([ agenda_chip(event, heading: body.present?), body ].compact),
                 "data-slot": "event-calendar-agenda-item", "data-color": event.color,
                 style: color_style(event).presence, class: AGENDA_CARD_CLASS)
        end

        def agenda_chip(event, heading:)
          attributes = { "data-slot": "event-calendar-day-item", class: AGENDA_CHIP_CLASS,
                         title: event.title, "data-color": event.color,
                         style: color_style(event).presence, **crossing_attributes(event, selected) }
          body = chip_body(event, selected)
          return chip_shell(event, selected, body, **attributes) unless heading

          attributes[:"data-done"] = "true" if event.done?
          tag.div(body, **attributes)
        end

        def agenda_body_part(event)
          content = host_content(agenda_body.call(event))
          return if content.blank?

          tag.div(content, "data-slot": "event-calendar-agenda-body", class: AGENDA_BODY_CLASS)
        end

        def agenda_heading(on_day)
          content = host_content(agenda_header&.call(selected))
          content.presence || super
        end

        def axis? = showing != :agenda

        # `showing` says which halves this reading draws; `@agenda` is the host's
        # own "not here, I have somewhere better for it". Both have to hold, and
        # overriding the base with only the first silently ignored a documented
        # argument.
        #
        # Not `super &&`: the base also asks for `day_url`, because there an
        # agenda is a frame something else fills. Here the reading draws its own
        # day, server-side, so there is nothing to wait for.
        def agenda? = @agenda && showing != :axis

        # The day draws its own agenda beside the axis; there is no grid to
        # leave it out of, so `agenda: :drawer` does not apply.
        def agenda_drawer? = false

        def reading_label
          safe_join([ shadcn_t("event_calendar.daily.#{showing}"), grouping_label ], " · ")
        end

        # The shape comes from `Hours` and this inherits both the argument and
        # the drawing — so leaving it out of the panel did not mean a day had no
        # shape, it meant a day had one nobody could see or change. Drawn where
        # there is an axis for it to decide, which is the same rule that keeps
        # the arrangement question off a day: a question is on the panel when
        # the view it belongs to is the view you are in.
        def reading_options = [ showing_items, (shape_items if axis? && shape_choice?), grouping_items ].compact

        # One day's row, with the scale above it — no weekday strip, no weeks,
        # and no `role="grid"`, because there is no grid to describe.
        #
        # A tab stop of its own. Below `lg` the axis is wider than a phone
        # (1429px of track in 340px at 390 wide) and `Hours` makes the grid
        # scroll sideways, and nothing inside takes focus: the axis is a picture
        # and the jobs open from the list. So a keyboard could not reach the
        # hours past the edge, and with `showing: :axis` there is no list to
        # read them from. Focused, the arrows scroll it. A region, so the stop
        # is announced as something rather than as an unnamed div.
        #
        # Always on, including from `lg` up where it does not scroll and the
        # arrows move nothing: one stop that is sometimes idle, against a
        # controller watching the width to add and remove it, which would also
        # leave a phone without JavaScript with no way in. The ring is the one
        # shadcn's inputs draw, outside the frame: an inset ring sits under the
        # rows, which paint their own background, and showed as a sliver.
        def grid
          return unless axis?

          tag.div(safe_join([ scale, day_row ].compact),
                  "data-slot": "event-calendar-grid", class: "#{FRAME_CLASS} #{GRID_FOCUS_CLASS}",
                  tabindex: 0, role: "region", "aria-label": shadcn_t("event_calendar.daily.axis_label"))
        end

        def day_row
          rows = by_assignee? ? assignee_rows : [ day_cell(selected, on_day: schedule.on(selected),
                                                           assignees: [], hidden: 0,
                                                           heads: schedule.heads_on(selected)) ]

          tag.div(safe_join(rows),
                  "data-slot": "event-calendar-weeks", class: WEEKS_CLASS,
                  role: "list", "aria-label": I18n.l(selected, format: agenda_format))
        end

        # A row per operator, which is the question a day actually gets asked:
        # not "what is on" but "who is where, and who is free at two". Each row
        # packs its lanes among that person's own jobs, so two people working at
        # the same hour do not push each other down.
        def assignee_rows
          schedule.assignees_on(selected).map do |assignee, count|
            tag.div(
              safe_join([
                tag.span(safe_join([ tag.span(assignee.name, class: RESOURCE_NAME_CLASS),
                                     count_chip(count) ].compact),
                         "data-slot": "event-calendar-resource", class: RESOURCE_CLASS),
                day_axis(selected, for_assignee: assignee.name)
              ]),
              "data-slot": "event-calendar-day", class: DAY_CLASS,
              "data-day": selected.iso8601, role: "listitem"
            )
          end
        end

        # The list, cut the same way the axis is — a section per operator, in
        # the same order, so a reader who found someone above can find them
        # again below. Cut by event it is the parent's list unchanged.
        def agenda
          return super unless by_assignee?

          tag.public_send(agenda_as,
            safe_join(schedule.assignees_on(selected).map { |assignee, count|
              assignee_section(assignee, count)
            }),
            **agenda_root_attributes(class: AGENDA_CLASS))
        end

        def assignee_section(assignee, count)
          on_them = schedule.on(selected).select { |event| event.assignees.any? { |a| a.name == assignee.name } }

          safe_join([
            tag.div(safe_join([ tag.span(assignee.name),
                                tag.span(agenda_count(count), "data-slot": "event-calendar-agenda-count",
                                         class: AGENDA_COUNT_CLASS) ]),
                    "data-slot": "event-calendar-agenda-title", class: AGENDA_TITLE_CLASS),
            tag.ul(safe_join(on_them.map { |event| agenda_item(event) }),
                   "data-slot": "event-calendar-agenda-list", class: AGENDA_LIST_CLASS)
          ])
        end
      end
    end
  end
end
