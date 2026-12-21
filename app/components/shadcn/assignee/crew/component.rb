# frozen_string_literal: true

module Shadcn
  module Assignee
    module Crew
      # The people on a job, as one row of `Assignee` tags: green when done,
      # red while pending. Wherever a host shows more than one person, this is
      # the row, so it behaves the same everywhere:
      #
      # - a face held under the mouse grows to say the person's name, over the
      #   row, which does not move (`shadcn--assignee-crew`);
      # - past `cap` faces, "+n", and only "+n" opens a Tooltip naming the
      #   whole crew, pending first. A face says its own name: a roll opening
      #   over it would say it twice.
      #
      # `fit: true` lets the controller move the split to what the row's
      # parent has room for, rather than the server's `cap`: a calendar chip
      # shows everyone when wide and two and "+2" at 105px. `bounds:` is a
      # selector for the box a face sits in (a chip); the name stays inside it
      # while it fits there.
      #
      # `roll: :shared` draws the "+n" without its Tooltip: the host renders
      # one `Assignee::Crew::Roll` for all its crews, and the controller fills
      # it on hover. A calendar month draws a crew per chip.
      #
      #   render Shadcn::Assignee::Crew::Component.new(people: [
      #     { name: "Francesca Rossi", status: :pending },
      #     { name: "Nicola Conti", status: :done, label: "Nicola Conti, signed" }
      #   ])
      #
      # A person is a String, or a Hash with `name:` and any of
      # `image:`, `status:` (`:done`, `:pending`), `label:`, the host's own
      # words for the screen reader, and `icon:`, markup the host draws before
      # the initials (its own icon set: the gem cannot know it). A face with
      # an icon keeps it when it grows to the name.
      class Component < ApplicationViewComponent
        default_tag :span
        slot_name :"assignee-crew"

        CAP = 3
        TARGET = "data-shadcn--assignee-crew-target"
        # A tag a step smaller than `Assignee`'s, 16px high with the initials
        # at the micro size (10px). `data-[size=sm]:` and not a bare size: the
        # Avatar's own `sm` is written that way and outranks a plain utility.
        FACE_CLASS = "rounded-xs data-[size=sm]:size-auto data-[size=sm]:h-4 data-[size=sm]:min-w-4"
        FACE_INITIALS_CLASS = "rounded-xs px-1 leading-none group-data-[size=sm]/avatar:text-[0.625rem]"
        # A host's icon a step under `Assignee`'s 14px, at the 12px that sits
        # beside the 10px initials without outweighing them.
        FACE_ICON_CLASS = "[&_svg]:size-3"
        ITEM_CLASS = "flex shrink-0"
        # "+n" is the Tooltip's trigger. A bare 9px "+2" was too small a
        # target, and the Tooltip flickered open and shut as the pointer
        # crossed its edge: the trigger takes the row's full height and some
        # room each side.
        MORE_TRIGGER_CLASS = "flex shrink-0 items-center self-stretch px-0.5"
        MORE_CLASS = "ps-px text-[0.5625rem] font-bold text-foreground"
        # The roll reads like a calendar day's absentees: the status once as a
        # heading, then a dot and a full name per person, red for who is still
        # pending, green for the rest.
        ROLL_CLASS = "flex w-max max-w-64 flex-col gap-2.5 py-0.5 text-left"
        ROLL_GROUP_CLASS = "flex flex-col gap-1"
        ROLL_ROW_CLASS = "flex items-center gap-1.5 text-sm leading-snug"
        ROLL_HEADING_CLASS = "text-xs text-background/70"
        ROLL_DOT_CLASS = {
          pending: "size-1.5 shrink-0 rounded-full bg-destructive",
          done: "size-1.5 shrink-0 rounded-full bg-[var(--success,var(--primary))]",
          nil => "size-1.5 shrink-0 rounded-full bg-[var(--success,var(--primary))]"
        }.freeze

        style do
          base { "flex min-w-0 items-center gap-0.5" }
        end

        attr_reader :people, :cap

        def initialize(people:, cap: CAP, fit: false, bounds: nil, roll: :own, **attributes)
          @people = Array(people).filter_map { |person| EventCalendar::Event::Assignee.wrap(person) }
          @cap = [ cap.to_i, 1 ].max
          @fit = fit
          @bounds = bounds
          @shared_roll = roll == :shared
          super(**attributes)
        end

        def element_attributes(**defaults)
          super(**{
            "data-controller" => "shadcn--assignee-crew",
            "data-shadcn--assignee-crew-fit-value" => ("true" if @fit),
            "data-shadcn--assignee-crew-bounds-value" => @bounds
          }.compact.merge(defaults))
        end

        def call
          render_element(body: safe_join(faces + [ more ]))
        end

        def render? = people.any?

        # What a screen reader hears for a person: the host's words when it
        # gave them, else the name and the status.
        def label_for(person)
          return person.name unless person.status

          person.label || "#{person.name}, #{shadcn_t("event_calendar.assignee_status.#{person.status}")}"
        end

        private

        # Every face is in the markup, the ones past the cap `hidden`, so the
        # controller can show them without asking the server.
        def faces
          people.each_with_index.map do |person, index|
            tag.span(face(person), class: ITEM_CLASS, hidden: index >= cap,
                                   TARGET => "face", "data-label": label_for(person),
                                   "data-reveal-name": person.name)
          end
        end

        # The markup `Assignee` would draw with `tooltip: false` — an `Avatar`
        # holding its `Image` and `Fallback` — written out here, attribute for
        # attribute. A calendar month draws a crew per chip, and three nested
        # components a face were half of the month's render time and most of
        # its allocations. The class strings still come from those components,
        # computed once per variant and icon, so a change to their styles
        # reaches the crew unchanged; `spec/components/assignee_crew_spec.rb`
        # holds the two renderings byte for byte equal.
        def face(person)
          icon = person.icon || nil
          variant = person.status == :pending ? :alert : :default
          image = person.image.presence
          name = person.name.to_s
          initials = person.initials.presence || name.split(/\s+/).first(2).filter_map { |part| part[0] }.join.upcase
          label = label_for(person).presence || name
          avatar_class, fallback_class, image_class = self.class.face_classes(variant, !icon.nil?)

          body = []
          if image
            body << tag.img("data-slot": "avatar-image", "data-shadcn--avatar-target": "image",
                            src: image, alt: "", class: image_class)
          end
          body << tag.span(safe_join([ icon, initials ].compact), "data-slot": "avatar-fallback",
                                                                  "data-shadcn--avatar-target": "fallback",
                                                                  "aria-hidden": true, class: fallback_class)
          tag.span(safe_join(body), "data-slot": "avatar", "data-size": "sm",
                                    "data-controller": ("shadcn--avatar" if image), role: "img",
                                    "aria-label": label, "data-variant": variant, "data-assignee": "",
                                    "data-status": person.status, class: avatar_class)
        end

        # The Avatar's, the Fallback's and the Image's classes for a face, as
        # `Assignee` asks them: the same caller strings, through the same
        # components' own merge. Kept in the gem's class cache, so
        # `ShadcnViewComponent.reset!` clears them with the rest.
        def self.face_classes(variant, icon)
          ShadcnViewComponent.class_cache.fetch_or_store([ "#{name}#face", variant, icon ]) do
            tag_class = [ Assignee::Component::TAG_CLASS, (Assignee::Component::PILL_CLASS if icon), FACE_CLASS ]
            initials_class = [ FACE_INITIALS_CLASS, (FACE_ICON_CLASS if icon) ].compact.join(" ")
            fallback_class = [ Assignee::Component::FALLBACK_CLASS, Assignee::Component::TONES.fetch(variant),
                               (Assignee::Component::PILL_FALLBACK_CLASS if icon), initials_class ]
            [
              Avatar::Component.new(size: :sm).css_classes([ tag_class.compact.join(" ") ]),
              Avatar::Fallback::Component.new.css_classes([ fallback_class.compact.join(" ") ]),
              Avatar::Image::Component.new.css_classes(nil)
            ].freeze
          end
        end

        # The count names the hidden ones to a screen reader; its Tooltip is
        # for the pointer and names the whole crew, the shown faces too, so
        # who has signed and who has not is read in one place. Its roll is
        # `aria-hidden`, so no name is read twice. Drawn for every crew,
        # hidden while everyone shows, and the Tooltip with it.
        def more
          rest = people.drop(cap).map { |person| label_for(person) }
          count = tag.span("+#{rest.size}", role: "img", "aria-label": rest.join(", "), TARGET => "count",
                                            "data-slot": "assignee-crew-more", class: MORE_CLASS)
          if @shared_roll
            return tag.span(count, class: MORE_TRIGGER_CLASS, hidden: rest.empty?, TARGET => "more",
                                   "data-slot": "assignee-crew-more-trigger")
          end

          render(Tooltip::Component.new(as: :span)) do |tooltip|
            tooltip.with_trigger(as: :span, type: nil, class: MORE_TRIGGER_CLASS, hidden: rest.empty?,
                                 TARGET => "more") { count }
            tooltip.with_tooltip_content(as: :span, class: "block") { roll }
          end
        end

        # Pending first, then done, then those with no status, under no
        # heading.
        def roll
          groups = people.group_by(&:status)
          blocks = [ :pending, :done, nil ].select { |status| groups.key?(status) }.map do |status|
            rows = groups[status].map do |person|
              tag.span(safe_join([ tag.span("", class: ROLL_DOT_CLASS.fetch(status)), tag.span(person.name) ]),
                       class: ROLL_ROW_CLASS)
            end
            heading = (tag.span(shadcn_t("event_calendar.assignee_status.#{status}"), class: ROLL_HEADING_CLASS) if status)
            tag.span(safe_join([ heading, *rows ].compact), class: ROLL_GROUP_CLASS)
          end
          tag.span(safe_join(blocks), "aria-hidden": "true", "data-slot": "assignee-crew-roll", class: ROLL_CLASS)
        end
      end
    end
  end
end
