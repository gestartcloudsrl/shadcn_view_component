# frozen_string_literal: true

module Shadcn
  module EventCalendar
    class Preview < ApplicationViewComponentPreview
      # What the colours mean, for `density`'s `legend`: four of the palette's
      # names the generator paints with under `colored`, and a host's own
      # custom property, labelled as a host would.
      LEGEND = [
        { color: :blue, label: "Scheduled, crew assigned" },
        { color: :green, label: "Done" },
        { color: :amber, label: "Waiting for parts" },
        { color: :rose, label: "Cancelled by the client" },
        { color: "--color-violet-500", label: "A colour of the host's own" }
      ].freeze

      # A month with something in it — the arrangement FullCalendar's own demo
      # uses, because it is the one that exercises the awkward cases: a bar that
      # crosses a week boundary, two events on the same day at different times,
      # and a day with more than there is room for.
      def default
        render_with_template
      end

      # Moving an event. `Space` on a row of the agenda takes it, the arrow keys
      # choose a day and `Space` puts it down; a pointer drags the grip on a
      # bar. The calendar dispatches and stops there — saving is the host's, and
      # this preview has no host, so a move survives until the page reloads.
      #
      # `agenda=drawer` puts the agenda in a drawer, where `Space` on a row
      # closes it and carries the pick onto the grid.
      #
      # @param agenda select [below, drawer]
      def movable(agenda: "below")
        render_with_template(locals: { agenda: agenda.to_s == "drawer" ? :drawer : true })
      end

      # A week: seven days of the hours axis over one window, so the same hour
      # is the same x on every row, and a day with nothing on it says so at full
      # height rather than in a whisper.
      #
      # The busy generator rather than the handful the other previews use,
      # because what decides a week's height is its most crowded day's lanes —
      # a light fixture makes the shape look like something it is not.
      #
      # Walking the weeks is `density`'s: the nav of a server-drawn reading is
      # links, and a template has no parameter to point them at.
      def weekly
        render_with_template
      end

      # The same week as rows: a day per row, its jobs in a strip ordered by
      # time, by event above and by assignee below. The other of the week's
      # two views, asked for with `arrangement: :rows`.
      def weekly_rows
        render_with_template
      end

      # What the colours mean, behind the `?` in the nav: `legend:`, one entry a
      # colour, a palette name or a host's custom property as an event takes,
      # and a note of the host's own under it through `with_legend_content`.
      # A template so the snapshot and the accessibility specs see it; the
      # gallery's `density` has the same as its `legend` toggle.
      def legend
        render_with_template
      end

      # The toolbar at a phone's width, in the worst case there is: the day,
      # whose nav holds the most, titled with the longest date in Italian
      # (mercoledì 30 settembre) and a panel trigger that says three things
      # ("Giornaliero · Timeline ed elenco · Per assegnatario"). Under 390px
      # the nav wraps under the title and the trigger's label ends in an
      # ellipsis; nothing scrolls sideways.
      #
      # The frame is 390px so the wrap shows on a desktop too, but the page's
      # breakpoints still read the window, so `sm:text-lg` on the title stays
      # large here. Narrow the window, or use the inspector's width, to see the
      # title at a phone's size. The Italian is the dummy app's
      # (`test/dummy/config/locales/it.yml`), since the gem ships English.
      def phone
        render_with_template
      end

      # One of each colour, then the same calendar with `default_color:` — the
      # level FullCalendar puts on an event source. The palette is fixed rather
      # than free-form; the reason is in `Event::COLORS`.
      def colors
        render_with_template
      end

      # More events on one day than the cell has lanes, at two settings of
      # `max_events`. What a cell cannot show, the agenda underneath does — on
      # every screen, which is why there is no "+2" popover to open.
      def busy
        render_with_template
      end

      # A month with nothing in it, which is what a host sees first.
      def empty
        render_with_template
      end

      # The month is an argument here so a month can be asked for by URL — the
      # same reason `Calendar::Preview#month` takes one. The grid and the lane
      # packing exist twice, in `Schedule` and in the controller, and the only
      # thing that keeps the two honest is asking the server what it would have
      # drawn.
      #
      # @param month text
      def month(month: "2026-09-01")
        render_component(month: Date.parse(month), events: Preview.sample_events)
      end

      # The cell as a *measure* rather than as a list.
      #
      # One row per day: a date column, then the day's chips scrolling sideways.
      # There is no grid arrangement of this reading any more — a month of crews
      # and job counts is a list of days that happens to be a month.
      #
      # @hidden
      def workload
        render_with_template
      end

      # A day as a timeline: every job at the hour it starts, lanes where they
      # overlap. Windowed to working hours — see the template for why.
      #
      # @hidden
      def hours
        render_with_template
      end

      # @hidden
      def hours_bars
        render_with_template
      end

      # Saturday and Sunday closed to a strip, with the button that opens them.
      def weekend
        render_with_template
      end

      # The same in rows: short grey rows, the button at the end of Saturday's.
      def weekend_rows
        render_with_template
      end

      # A control in each day, shown while the day is under the pointer: the "+"
      # a host puts there to start a job on that day. `arrangement=rows` puts it
      # at the end of the row instead of over the number.
      #
      # @param arrangement select [auto, rows]
      def day_action(arrangement: "auto")
        render_with_template(locals: { arrangement: arrangement.to_sym })
      end

      # The toolbar's switch between one line a job, two chips to a row and one.
      def density_switch
        render_with_template
      end

      # A chip that opens its event in a Popover, loaded when it opens.
      def event_popover
        render_with_template
      end

      # @hidden
      def workload_by_assignee
        render_with_template
      end

      # The day's agenda in a bottom drawer instead of under the grid: the first
      # press on a day selects it, a second opens the drawer. A template rather
      # than a call to `density`, which has the same knob (`agenda=drawer`), for
      # the reason `preferences` is one. At a phone's width, since that is where
      # the grid has no room for a panel beside it.
      def agenda_drawer
        render_with_template
      end

      # The same drawer from the side, at a laptop's width, where a bottom panel
      # would run the whole screen. The 20th is a full day, so the list is
      # longer than the panel and has to scroll inside it.
      def agenda_drawer_side
        render_with_template
      end

      # A row's detail inside the drawer, in place of the list: the 5th's first
      # two rows open their page in the drawer's `<turbo-frame>`, and a button
      # goes back to the day. The third says `data: { turbo: false }` and
      # leaves the page as a plain link. The 6th is longer than the panel, for
      # the scroll. `day_links` makes the cells links, so the rows are the
      # server's rather than the browser's.
      #
      # @param direction select [right, bottom]
      # @param day_links toggle
      def agenda_drawer_detail(direction: "right", day_links: false)
        render_with_template(locals: { direction: direction.to_sym, day_links: })
      end

      # The week as rows with the same drawer and detail. A week is drawn on the
      # server, so its days are links — here to this preview with the day
      # chosen — and the first press on another day selects it by loading the
      # page; the second, on the selected one, opens the drawer. Its days are
      # `listitem`s, which cannot carry `aria-selected`, so this is the preview
      # that tells whether the drawer keys off something they do carry.
      #
      # @param day text
      def agenda_drawer_week(day: "2026-08-05")
        render_with_template(locals: { selected: Date.parse(day) })
      end

      # A person's preferred view, kept in the browser: the panel's last item
      # opens a dialog asking its questions for next time. A template rather
      # than a call to `density`, because the snapshot and accessibility specs
      # read templates; `density?preferences=local` is the one to play with.
      def preferences
        render_with_template
      end

      # The day in a Sheet, at its default month — the same template `density`
      # renders when its `turbo` knob asks for a panel, with the locals left
      # out so the defaults stand.
      #
      # `@hidden` because `density` is the page to browse; this exists to be
      # *driven*. It has to exist, though, and that is not obvious: both
      # `snapshot_spec` and `accessibility_spec` derive their lists from the
      # template files on disk, and the second visits `family/name` as a
      # preview — so a template with no method of the same name has no URL, and
      # the axe example 404s rather than saying what is wrong.
      #
      # @hidden
      def panel
        render_with_template
      end

      # A row of the day list as a link, and the host deciding where it goes.
      # Both events carry a `url:`; the first also carries the attributes that
      # send the response into the Sheet's frame and open it, the second says
      # nothing and so is an ordinary link to its page. Press Enter on each row
      # of the selected day to see the two.
      #
      # The dummy app that Lookbook runs inside answers both links
      # (`/calendar/events/:id`), so they work here as they would in a host.
      #
      # `reading` puts the same two events in the month, whose rows the browser
      # builds itself once you step a month away and back; `movable` makes
      # them rows that can be picked up as well as opened.
      #
      # @param reading select [weekly, events]
      # @param movable toggle
      # @param agenda select [below, drawer]
      def event_links(reading: "weekly", movable: false, agenda: "below")
        render_with_template(locals: { reading: reading.to_sym,
                                       agenda: agenda.to_s == "drawer" ? :drawer : true,
                                       movable: ActiveModel::Type::Boolean.new.cast(movable) || false })
      end

      # The playground for the three server-drawn views, and one preview for all
      # of them because the options panel already walks between them: `view_url`
      # points back here, so picking Grid, Rows or Hours is a link to this same
      # page in another state. It was two previews while the toolbar had a
      # control per view.
      #
      # A method rather than a template, so a month of eight hundred events does
      # not become a golden. The fixtures are `workload` and `hours`, which are
      # `@hidden`: they exist to be diffed and audited, not browsed.
      #
      # Two questions, in the order the options panel asks them: `period` is
      # what you are looking at, `view` is how the month is drawn. They were one
      # knob — `view select [grid, rows, hours, daily]` — and `daily` is not a
      # view, it is a period; `monthly` had no spelling at all, being merely the
      # absence of `daily`.
      #
      # The component keeps them apart too (`PERIODS` and `VIEWS`, two menus
      # with two labels) and joins them only in `view_url:`, which is one
      # callback on purpose — see the note above `VIEWS`. So the mapping lives
      # here, in the host, which is where a host's URL scheme belongs.
      #
      # Listed in the order of the signature, which they were not: Lookbook
      # draws the controls in `@param` order, and `showing` sat third, between
      # `view` and `most`, a long way from the daily knobs it belongs to.
      #
      # @param month text
      # @param period select [monthly, weekly, daily]
      # @param view select [grid, rows, hours]
      # @param most number
      # @param all_day number
      # @param spanning number
      # @param colored toggle
      # @param show_all toggle
      # @param max_chips number
      # @param counts toggle
      # @param group select [events, assignees]
      # @param shape select [chips, bars]
      # @param showing select [both, axis, agenda, rows]
      # @param from number
      # @param to number
      # @param turbo select [off, panel, agenda, link]
      # @param day text
      # @param agenda select [below, drawer]
      # @param drawer select [bottom, right, left, top]
      # @param shapes text
      # @param views text
      # @param preferences select [off, local, host]
      # @param restore toggle
      # @param id text
      # @param broken_url toggle
      # @param legend toggle
      def density(month: "2026-08-01", period: "monthly", view: "grid", most: 30, all_day: 1,
                  spanning: 3, colored: false, show_all: false, group: "events", shape: "chips",
                  showing: "both", from: 7, to: 23, turbo: "off", shapes: "chips,bars", views: "",
                  preferences: "off", restore: false, id: nil, broken_url: false, max_chips: 3,
                  counts: true, agenda: "below", day: nil, drawer: "bottom", legend: false)
        cast = ActiveModel::Type::Boolean.new
        shown = Date.parse(month)
        # `restore` is left out on purpose: it marks *this* request as the bare
        # arrival, and every link the calendar draws is somewhere a person chose
        # to go — carrying it along would pull them back to the saved view.
        here = lambda do |**changed|
          state = { month:, period:, view:, most:, all_day:, spanning:, colored: cast.cast(colored),
                    show_all: cast.cast(show_all), group:, shape:, showing:, from:, to:,
                    turbo:, shapes:, preferences:, id:, max_chips:, day:,
                    agenda: (agenda unless agenda.to_s == "below"),
                    drawer: (drawer unless drawer.to_s == "bottom"),
                    legend: (true if cast.cast(legend)),
                    # Only when off, so the default links stay the ones they were.
                    counts: (false unless cast.cast(counts)),
                    views: views.presence }.merge(changed).compact

          "/lookbook/preview/shadcn/event_calendar/density?#{state.to_query}"
        end
        # The month is a URL here because a server-drawn reading has no other
        # way to change one: its cells hold crews and clients the payload does
        # not carry, so the controller announces the ask and leaves the DOM
        # alone. A host wires `month_url:` to its own route; this wires it to
        # the same preview in another month.
        # With `turbo` on the events come from the dummy's own table instead of
        # the generator, because the whole point is that the day link is
        # answered: a cell drawn from an invented event would open a day page
        # that has never heard of it. The density knobs go inert for the same
        # reason, and the appointments live in August 2026 — walk to another
        # month and the calendar is honestly empty.
        owned = turbo.to_s != "off"
        events =
          if owned
            Appointment.for_calendar
          else
            Preview.workload_events(month: shown, per_day: 0..most.to_i, colored: cast.cast(colored),
                                    durations: view.to_s == "hours", all_day: all_day.to_i,
                                    spanning: spanning.to_i)
          end
        # One callback in, two parameters out. `view_url` is handed a period
        # (`:monthly`, `:weekly`, `:daily`) or a view (`:grid`, `:rows`,
        # `:hours`). A view keeps the week when the week is what is shown —
        # its own question offers rows and the timeline — and says the month
        # otherwise, which is what makes `monthly` expressible rather than
        # implied. The callback is handed the same `:rows` either way; telling
        # the week's from the month's is this host's state, not a new word.
        daily = period.to_s == "daily"
        weekly = period.to_s == "weekly"
        common = { month: shown, events:, counts: cast.cast(counts),
                   legend: (LEGEND if cast.cast(legend)),
                   view_url: lambda { |name|
                     case name.to_s
                     when "daily", "weekly", "monthly" then here.call(period: name)
                     else here.call(period: weekly ? "weekly" : "monthly", view: name)
                     end
                   },
                   month_url: ->(date) { here.call(month: date.iso8601) } }

        args =
          if weekly && view.to_s == "rows"
            # The week as the month's rows. `month_url:` steps it as it steps
            # the timeline below.
            common.merge(reading: :weekly, arrangement: :rows, selected: shown, group: group.to_sym,
                         show_all: cast.cast(show_all), show_all_url: ->(all) { here.call(show_all: all) },
                         max_chips: max_chips.to_i,
                         group_url: ->(cut) { here.call(group: cut) })
          elsif weekly
            # `month_url:` in `common` is what `‹` and `›` reach for, and it is
            # already right: the week hands it `selected ± 7` and the month of
            # that date is the grid the week is found in.
            common.merge(reading: :weekly, selected: shown, window: (from.to_i..to.to_i),
                         shape: shape.to_sym, shape_url: ->(form) { here.call(shape: form) })
          elsif daily && showing.to_s == "rows"
            # The day as the week's rows: the same chip limit and Show all.
            common.merge(reading: :daily, showing: :rows, selected: shown, group: group.to_sym,
                         show_all: cast.cast(show_all), show_all_url: ->(all) { here.call(show_all: all) },
                         max_chips: max_chips.to_i,
                         showing_url: ->(half) { here.call(showing: half) },
                         group_url: ->(cut) { here.call(group: cut) })
          elsif daily
            common.merge(reading: :daily, selected: shown,
                         window: (from.to_i..to.to_i), shape: shape.to_sym,
                         showing: showing.to_sym, group: group.to_sym,
                         shape_url: ->(form) { here.call(shape: form) },
                         showing_url: ->(half) { here.call(showing: half) },
                         group_url: ->(cut) { here.call(group: cut) })
          elsif view.to_s == "hours"
            common.merge(reading: :hours, window: (from.to_i..to.to_i),
                         shape: shape.to_sym, shape_url: ->(form) { here.call(shape: form) })
          else
            common.merge(reading: :workload, group: group.to_sym,
                         arrangement: view.to_s == "rows" ? :rows : :auto,
                         show_all: cast.cast(show_all), show_all_url: ->(all) { here.call(show_all: all) },
                         max_chips: max_chips.to_i,
                         group_url: ->(cut) { here.call(group: cut) })
          end

        # Two shapes a host can give the day, and they are genuinely different
        # rather than two skins.
        #
        # **panel** — a Sheet that opens over the page, so one click both fills
        # the frame and opens it. A preview method cannot build this: a Sheet's
        # content is a slot and a slot needs a block, so the arguments are
        # assembled here and handed to a template that supplies the markup.
        #
        # **agenda** — the component's own agenda *is* the frame, via
        # `agenda_as:`. No markup, but it sits under six weeks of grid: it
        # updated 335px below the fold and a click read as nothing happening,
        # which is what `autoscroll` is for and what a panel never needs.
        # The saved view, in either of its homes. `:local` hands the gem `here`
        # itself, because a set's keys are this preview's own parameters;
        # `:host` posts to the dummy's `CalendarController`, which keeps it in
        # the session and shows what it kept.
        args[:shapes] = shapes.to_s.split(",").map(&:strip).map(&:to_sym)
        # "grid,rows,hours" is every period's list; "daily:rows" or
        # "monthly:grid hours;daily:rows" names periods one by one.
        args[:views] =
          if views.blank? then nil
          elsif views.include?(":")
            views.split(";").to_h { |pair| period, list = pair.split(":"); [ period.strip.to_sym, list.to_s.split(/[\s,]+/) ] }
          else views.split(",").map(&:strip)
          end
        # A period offered in one view has no `view` (or, for a day, no
        # `showing`) in its set: this host knows which one it is, from the same
        # list it handed the calendar.
        offered = Preferences.new(shapes: args[:shapes], agenda: true,
                                  views: Component.views_by_period(args[:views]))
        args[:id] = id if id.present?
        args[:agenda] = :drawer if agenda.to_s == "drawer"
        args[:drawer_direction] = drawer.to_sym unless drawer.to_s == "bottom"
        case preferences.to_s
        when "local"
          args.merge!(preferences: :local, restore: cast.cast(restore) || false,
                      preferences_url: lambda { |set|
                        # `broken_url` is a host getting it wrong, for the spec
                        # that pins what that costs: the URL drops `group` and
                        # asks to restore again, so it never draws the set.
                        # A host's own translation of the chip limit: "all"
                        # is the show-all toggle, a number is the limit.
                        second = set[:period] == :daily ? :showing : :view
                        set = set.merge(second => offered.only_view(set[:period])) unless set.key?(second)
                        chips = set[:max_chips]
                        set = set.except(:max_chips)
                        set = set.merge(show_all: true) if chips == :all
                        set = set.merge(show_all: false, max_chips: chips) if chips.is_a?(Integer)
                        next here.call(**set) unless cast.cast(broken_url)

                        here.call(**set.except(:group), restore: true, broken_url: true)
                      })
        when "host"
          args.merge!(preferences: :host, preferences_save_url: "/calendar/preferences")
        end

        return render_component(**args) unless owned

        # **link** — plain links that load a page, no frame: the host answers
        # a day with the same calendar, `day` selected. What the drawer's second
        # press is for, since the first is a navigation.
        if turbo.to_s == "link"
          return render_component(**args, selected: (Date.parse(day) if day.present?),
                                  day_url: ->(date) { here.call(day: date.iso8601) })
        end

        if turbo.to_s == "agenda"
          return render_component(**args,
                                  day_url: ->(date) { "/calendar/days/#{date.iso8601}" },
                                  day_attributes: { data: { turbo_frame: "day" } },
                                  agenda_as: :"turbo-frame",
                                  agenda_attributes: { id: "day", autoscroll: true,
                                                       data: { autoscroll_block: "center" } })
        end

        render_with_template(template: "shadcn/event_calendar/previews/panel",
                             locals: { calendar: args })
      end

      # A roster of six over a month of work, seeded so the gallery shows
      # the same month twice. Counts run from nothing to past the ramp's
      # ceiling, so both ends of the scale are on the page.
      # `spanning:` is how many jobs in the month run across several days —
      # half of them all-day, half with a clock, because that pair is where the
      # lane ordering is decided and a fixture of only one kind proves nothing
      # about it.
      #
      # `all_day:` is how many day-long facts a day may hold. They are the ones
      # with no hour to be placed at — a depot shut, a van off the road — which
      # is the whole point of the case: the grid puts them in its top lanes, a
      # row leads with them, and the hours axis gives them its full width
      # because there is no moment to point at.
      def self.workload_events(month: Date.new(2026, 8, 1), per_day: 0..30, crew: 1..5,
                               seed: 7, colored: false, durations: false, all_day: 0, spanning: 0)
        random = Random.new(seed)
        roster = [ "Ada Lovelace", "Grace Hopper", "Alan Turing",
                   "Katherine Johnson", "Linus Pauling", "Marie Curie" ]
        clients = [ "Acme Foods", "Northwind", "Bellini SpA", "Orsini & Co",
                    "Vega Logistics", "Delta Clinic", "Fabbri Srl", "Kite Studio" ]
        # One hue per client, in the palette's fixed order — and the clients past
        # the fifth stay uncategorised rather than starting the list again. A
        # cycled hue says two clients are the same thing, which is the one lie a
        # categorical palette must not tell.
        hues = Shadcn::EventCalendar::Event::COLORS - [ :default ]

        closures = [ "Depot closed", "Stock take", "Van off the road", "Training day" ]

        days = (month.beginning_of_month..month.end_of_month).to_a
        # Drawn first and from its own generator, so the knob does not disturb
        # the per-day sequence below — the same reason `all_day:` draws nothing
        # when it is off.
        crossing = Array.new(spanning.to_i) do |index|
          span = Random.new(seed + index).rand(2..5)
          from = days[Random.new(seed + index + 100).rand(0..(days.size - span - 1))]

          { title: "#{clients[index % clients.size]} — #{span}-day job",
            color: (hues[index % hues.size] if colored),
            starts_at: index.even? ? from : Time.zone.local(from.year, from.month, from.day, 9),
            ends_at: index.even? ? from + (span - 1) : Time.zone.local(from.year, from.month, from.day, 17) + (span - 1).days,
            all_day: index.even?,
            assignees: roster.first(2) }
        end

        crossing + days.flat_map do |day|
          on_shift = roster.sample(random.rand(2..6), random: random)
          # Nothing is drawn at all when the knob is off, rather than drawing
          # zero of them: `rand` consumes from the seeded sequence whether or
          # not the answer is used, so asking and discarding would move every
          # timed event in the month and every fixture with it. With the knob
          # on it is a different month, which is the point.
          all_day_here = Array.new(all_day.to_i.zero? ? 0 : random.rand(0..all_day.to_i)) do
            { title: closures[random.rand(closures.size)],
              starts_at: day, all_day: true,
              assignees: on_shift.sample(random.rand(crew), random: random) }
          end

          all_day_here + Array.new(random.rand(per_day)) do |index|
            client = clients[random.rand(clients.size)]
            starts_at = Time.zone.local(day.year, day.month, day.day,
                                        random.rand(7..18), random.rand(0..59))

            {
              title: client,
              color: (hues[clients.index(client)] if colored),
              starts_at:,
              ends_at: (starts_at + random.rand(1..8) * 30.minutes if durations),
              assignees: on_shift.sample(random.rand(crew), random: random)
            }
          end
        end
      end

      # Shared by the previews above and by `spec/system/event_calendar_spec.rb`,
      # so that what the browser is driven through is what the gallery shows.
      def self.sample_events
        [
          { title: "All Day Event", starts_at: Date.new(2026, 8, 1) },
          { title: "Long Event", starts_at: Date.new(2026, 8, 7), ends_at: Date.new(2026, 8, 9), color: :blue },
          { title: "Team Sync", starts_at: Time.zone.local(2026, 8, 12, 9, 0), color: :rose },
          { title: "Repeating Event", starts_at: Time.zone.local(2026, 8, 16, 16, 0), color: :violet },
          { title: "Conference", starts_at: Date.new(2026, 8, 19), ends_at: Date.new(2026, 8, 21), color: :violet },
          { title: "Standup", starts_at: Time.zone.local(2026, 8, 20, 9, 0), color: :rose },
          { title: "Meeting", starts_at: Time.zone.local(2026, 8, 20, 10, 30),
            ends_at: Time.zone.local(2026, 8, 20, 11, 30), color: :green },
          { title: "Lunch", starts_at: Time.zone.local(2026, 8, 20, 12, 0) },
          { title: "Birthday Party", starts_at: Time.zone.local(2026, 8, 21, 7, 0), color: :amber },
          { title: "Release", starts_at: Time.zone.local(2026, 8, 28, 15, 0), color: :green }
        ]
      end
    end
  end
end
