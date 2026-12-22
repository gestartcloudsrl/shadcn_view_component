# frozen_string_literal: true

module Shadcn
  module EventCalendar
    # The faces and flags an event carries — the avatars, the badge on a face, and
    # the two icons for done and attachment. Shared by the chips and by the
    # agenda row, and neither of those is the other's parent, so they live here
    # rather than in `Chips`.
    module Faces
      # Smaller everywhere a month is not on a desktop. Two initials at 14px
      # still read; the circle is what gives way, not the type.
      #
      # A face in a crew stack, which is not the same face as the one on an
      # assignee chip: these two shared a name after a rename and Ruby kept the
      # second, so the chip's avatar silently lost its `shrink-0` and shrank in
      # a scrolling row. `ruby -w` was the only thing that saw it — no spec did,
      # and rubocop has no cop for a reassigned constant.
      STACK_AVATAR_CLASS = "size-3.5 lg:size-4"

      # `bg-background` rather than the fallback's own `bg-muted`: the chip *is*
      # `bg-muted` now, so an avatar wearing it would be an invisible circle
      # with initials floating in it. Inverting them also lifts the initials off
      # the pair `accessibility_spec` excludes as upstream's — 4.34:1 on muted,
      # 4.74:1 on background.
      INITIALS_CLASS = "bg-background text-[0.5rem] font-medium"

      FLAG_ICON_CLASS = "size-3"
      SUBTITLE_CLASS = "font-normal"

      # Faces up to `AVATARS_CAP`, then a count.
      # `-space-x-1` overrides the group's own `-space-x-2`: upstream's overlap
      # is a quarter of a `size-8` avatar, and the same eight pixels on a
      # `size-4` one is half of it — the second initial disappears under the
      # next face. A quarter of *this* size is four.
      AVATARS_CLASS = "ml-auto flex shrink-0 -space-x-1"
      # The fourth face is a number, at the same size as the three it follows.
      AVATARS_MORE_CLASS = "size-3.5 bg-background text-[0.5rem] lg:size-4"
      # Three faces, then the fourth is the count. Five was the first guess and
      # it is too many at this size: the stack out-weighs the clock beside it,
      # and past three the faces stop being read individually anyway.
      AVATARS_CAP = 3

      # A person on the calendar, on a chip or in a day's head: the tag
      # `Assignee::Crew` draws, so a face in a day's head and one in a crew
      # are the same.
      FACE_TAG_CLASS = Assignee::Crew::Component::FACE_CLASS
      FACE_TAG_INITIALS_CLASS = Assignee::Crew::Component::FACE_INITIALS_CLASS

      # The faces in a day's head (`placement: :head`): pushed to the end of
      # the head, beside the count when there is one, and tinted in the
      # event's colour through the face's own `--signed` pair, at
      # `--event-calendar-head-tint` (16% unless the host says): a dark
      # palette needs more, a deep violet at 16% all but vanished on it. The initials
      # take the event's ink, as a chip's text does, and not its colour: at
      # 10px on its own tint a hue measured 3.94:1 in the dark palette.
      HEAD_FACES_CLASS = "ms-auto flex shrink-0 flex-wrap justify-end gap-0.5"
      HEAD_FACE_CLASS = "#{FACE_TAG_CLASS} " \
                        "[--signed:color-mix(in_oklab,var(--event-color)_var(--event-calendar-head-tint,16%),transparent)] " \
                        "[--signed-foreground:var(--event-ink)]"

      # Three faces in a day's head, then the fourth slot is "+n": past three
      # the faces wrapped onto a third line in a row and ran out of the cell
      # in the grid. The count is a face's size, neutral, and its roll
      # names everyone marking the day, the shown three too, so the list is
      # read in one place, grouped by reason (the event's `subtitle`,
      # "Ferie"): the reason once as a heading, then a red dot and a name per
      # person, groups in the order they first appear. Those without a reason
      # close the list, under no heading. The roll is not in the count: the
      # day draws its groups once in a `<template>` beside its faces, and the
      # calendar draws one Tooltip content (`shared_head_roll`) that
      # `event_calendar_head_roll_controller.js` fills from that template when
      # a count is hovered.
      HEAD_FACES_CAP = 3

      # Where the day carries the host's "+" (`day_action:`), it sits beside
      # the number, and in a narrow cell three faces leave it no room. There,
      # while the day is under a fine pointer, the head folds to the first
      # face and a "+n" for the rest: the same grouping as past three, earlier.
      # The cell is the container (`@container/day`, only with a day action),
      # and 9rem is where three faces and the "+" stop fitting side by side
      # (a weekday at 1280px is 7.75rem). The folded "+n" is a second count,
      # drawn hidden and `aria-hidden`: the first one already names who it
      # stands for. Both counts open the day's one roll. The normal count's
      # trigger is a direct child of the faces, and the second rule hides it
      # by its slot, which the folded trigger, one level down inside the fold,
      # does not match; it is not a `:has()`, which would restyle the page
      # whenever a count appeared. Under 6rem (a weekday at 1024px is 4.5rem)
      # the number and the "+" fill the head alone, and the faces step aside
      # while the day is hovered; they are back as soon as the pointer leaves.
      HEAD_FOLD_CLASS =
        "@max-[9rem]/day:pointer-fine:group-hover/day:[&>[data-slot=event-calendar-day-face]~[data-slot=event-calendar-day-face]]:hidden " \
        "@max-[9rem]/day:pointer-fine:group-hover/day:[&>[data-slot=event-calendar-day-faces-more-trigger]]:hidden " \
        "@max-[9rem]/day:pointer-fine:group-hover/day:[&>[data-slot=event-calendar-day-faces-fold]]:flex"
      HEAD_STEP_ASIDE_CLASS = "@max-[6rem]/day:pointer-fine:group-hover/day:invisible"
      HEAD_MORE_CLASS = "inline-flex h-4 min-w-4 items-center justify-center rounded-xs bg-muted px-1 " \
                        "text-[0.625rem] leading-none font-medium text-muted-foreground tabular-nums"
      HEAD_ROLL_CLASS = "flex w-max max-w-64 flex-col gap-2.5 py-0.5 text-left"
      HEAD_ROLL_GROUP_CLASS = "flex flex-col gap-1"
      HEAD_ROLL_ROW_CLASS = "flex items-center gap-1.5 text-sm leading-snug"
      HEAD_ROLL_DOT_CLASS = "size-1.5 shrink-0 rounded-full bg-destructive"
      HEAD_ROLL_REASON_CLASS = "text-xs text-background/70"

      # The two flags an event can carry, as icons, in the order they are
      # listed. `prefix` is the slot family they are drawn in — the chip's
      # `event-calendar-day`, the agenda row's `event-calendar-agenda` — so a
      # surface can be addressed without the other being.
      #
      # The name is the host's words when it gave some (`done: { label: }`),
      # and the gem's generic ones otherwise.
      # Who or what marks the day, one face each: the initials of the event's
      # first assignee (or of its title), its title named on hover and to a
      # screen reader, in the event's colour.
      def head_faces(heads)
        return if heads.empty?

        shown = heads.size > HEAD_FACES_CAP ? heads.first(HEAD_FACES_CAP) : heads
        faces = shown.map { |event| head_face(event) }
        faces << head_more(heads, heads.size - shown.size) if shown.size < heads.size
        fold = head_fold?(heads)
        faces << head_fold(heads) if fold
        faces << head_roll_template(heads) if shown.size < heads.size || fold
        tag.span(safe_join(faces), "data-slot": "event-calendar-day-faces",
                                   class: [ HEAD_FACES_CLASS, (HEAD_FOLD_CLASS if fold),
                                            (HEAD_STEP_ASIDE_CLASS if head_room?) ].compact.join(" "))
      end

      # Only where a "+" can need the room; folding needs a face to fold.
      def head_room? = respond_to?(:day_action?, true) && day_action?
      def head_fold?(heads) = heads.size > 1 && head_room?

      def head_fold(heads)
        tag.span(head_more(heads, heads.size - 1, slot: "event-calendar-day-faces-fold-more"),
                 "data-slot": "event-calendar-day-faces-fold", "aria-hidden": "true", class: "hidden")
      end

      # The count's own name says who it stands for, the roll being for the
      # pointer; the roll is `aria-hidden` so a reader is not told the same
      # names twice. The trigger is a plain span with no inline style: the
      # fold rule hides it by class, which a `style` would beat.
      def head_more(heads, rest, slot: "event-calendar-day-faces-more")
        @shared_head_roll = true
        hidden = heads.last(rest).map { |event| head_name(event) }.join(", ")
        tag.span(tag.span(shadcn_t("event_calendar.more", count: rest), role: "img", "aria-label": hidden,
                                                                       "data-slot": slot, class: HEAD_MORE_CLASS),
                 "data-slot": "event-calendar-day-faces-more-trigger", class: "flex",
                 "data-controller": "shadcn--event-calendar-head-roll",
                 "data-action": "mouseenter->shadcn--event-calendar-head-roll#show " \
                                "mouseleave->shadcn--event-calendar-head-roll#hide")
      end

      # The day's roll, once, for both counts. Its classes are here, in a file
      # Tailwind scans; the controller copies the groups. They carry no
      # `data-slot` (the reason's heading lost its own), `role` or id: the
      # copy goes into the page on every hover, and those are the attributes
      # `:has()` rules read.
      def head_roll_template(heads)
        tag.template(head_roll(heads), "data-slot": "event-calendar-day-faces-roll-template")
      end

      def head_roll(heads)
        groups = heads.group_by(&:subtitle)
        groups = groups.except(nil).merge(groups.slice(nil))
        blocks = groups.map do |reason, events|
          rows = events.map do |event|
            tag.span(safe_join([ tag.span("", class: HEAD_ROLL_DOT_CLASS), tag.span(head_name(event)) ]),
                     class: HEAD_ROLL_ROW_CLASS)
          end
          heading = (tag.span(reason, class: HEAD_ROLL_REASON_CLASS) if reason)
          tag.span(safe_join([ heading, *rows ].compact), class: HEAD_ROLL_GROUP_CLASS)
        end
        safe_join(blocks)
      end

      # One Tooltip content for every count of every day, drawn after the grid
      # (which is what says whether a count was drawn) and empty: the
      # controller fills it. Still a `tooltip-content`, where a host recolours
      # its tooltips. The wrapper's `display:contents` is inline, as the
      # Tooltip's own is, so it takes no box of its own.
      def shared_head_roll
        return unless @shared_head_roll

        tag.span(render(Tooltip::Content::Component.new(as: :span, class: "block")) do
          tag.span("", "aria-hidden": "true", "data-slot": "event-calendar-day-faces-roll", class: HEAD_ROLL_CLASS)
        end, "data-slot": "event-calendar-day-faces-shared-roll", style: "display:contents")
      end

      def head_name(event) = event.assignees.first&.name.presence || event.title

      # On hover, every face of an event of several days lights up at once
      # and stretches across its day in its own tint, so the absence reads as
      # one band across the week (`event-calendar-strip`); the Tooltip adds
      # the period to the title. A one-day event has neither: there is no band
      # to draw and no period to say.
      def head_face(event)
        person = event.assignees.first
        strip = event.multi_day?
        title = strip ? "#{event.title} · #{date_span(event)}" : event.title
        tag.span(
          render(Assignee::Component.new(
            name: title, initials: person&.initials, label: title,
            class: HEAD_FACE_CLASS, fallback_class: FACE_TAG_INITIALS_CLASS
          )),
          "data-slot": "event-calendar-day-face", "data-color": event.color,
          **(strip ? head_strip(event) : {}),
          style: color_style(event).presence, class: "flex"
        )
      end

      def head_strip(event)
        { "data-strip": event.id.presence&.to_s || [ event.title, event.start_date.iso8601 ].join("|"),
          "data-controller": "shadcn--event-calendar-strip",
          "data-action": "mouseenter->shadcn--event-calendar-strip#light " \
                         "mouseleave->shadcn--event-calendar-strip#dim" }
      end

      def flag_icons(item, prefix)
        [ (done_icon(prefix, item.done_label) if item.done?),
          (attachment_icon(prefix, item.attachment_label) if item.attachment?) ]
      end

      def done_icon(prefix, label = nil)
        flag_icon("check", "#{prefix}-done", label || shadcn_t("event_calendar.done"))
      end

      def attachment_icon(prefix, label = nil)
        flag_icon("paperclip", "#{prefix}-attachment", label || shadcn_t("event_calendar.attachment"))
      end

      # The picture is decorative and the name is not: the chip's text is read
      # from inside the day's target, so an icon alone would say nothing there.
      def flag_icon(icon, slot, name)
        tag.span(safe_join([ render(Icon::Component.new(icon, class: FLAG_ICON_CLASS, "aria-hidden": "true")),
                             tag.span(name, class: "sr-only") ]),
                 "data-slot": slot, class: "inline-flex shrink-0")
      end

      # What an assignee's progress looks like on the corner of their face:
      # upstream's own badge, with `bg-muted-foreground` standing for "not yet"
      # over its `bg-primary`. An assignee with no status gets no badge at all.
      # What it says is the host's `label:` when given, the gem's word otherwise.
      def assignee_badge(avatar, assignee)
        return unless assignee.status

        avatar.with_badge(class: ("bg-muted-foreground" if assignee.status == :pending),
                          "data-status": assignee.status) do
          tag.span(assignee.label || shadcn_t("event_calendar.assignee_status.#{assignee.status}"), class: "sr-only")
        end
      end

      # `Avatar::Group` is upstream's own overlap and ring; the count past
      # `AVATARS_CAP` is its `GroupCount`, so the shape is shadcn's
      # rather than a lookalike.
      def chip_avatars(item)
        shown = item.assignees.first(AVATARS_CAP)
        rest = item.assignees.size - shown.size

        render(Avatar::Group::Component.new(class: AVATARS_CLASS)) do
        safe_join(shown.map { |assignee| avatar_for(assignee) } + [ avatars_more(rest) ].compact)
        end
      end

      def avatar_for(assignee)
        render(Avatar::Component.new(size: :sm, class: STACK_AVATAR_CLASS)) do |avatar|
        avatar.with_fallback(class: INITIALS_CLASS) { assignee.initials }
        avatar.with_image(src: assignee.image, alt: "") if assignee.image
        assignee_badge(avatar, assignee)
        end
      end

      def avatars_more(count)
        return if count.zero?

        render(Avatar::GroupCount::Component.new(class: AVATARS_MORE_CLASS)
                                          .with_content("+#{count}"))
      end
    end
  end
end
