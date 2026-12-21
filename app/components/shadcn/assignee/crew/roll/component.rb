# frozen_string_literal: true

module Shadcn
  module Assignee
    module Crew
      module Roll
        # One "+n" Tooltip for every crew a host draws with `roll: :shared`,
        # rendered once by the host. A month of chips drew a Tooltip per crew,
        # each naming the whole crew in the markup, hidden: on a full month it
        # was a third of the page. The crew's controller fills this one from
        # the faces it already holds, when its "+n" is hovered, and anchors it
        # there.
        #
        # The `<template>` holds a group per status, its heading and one row,
        # in the classes the crew's own roll uses: the controller clones them,
        # so the classes stay in a file Tailwind scans.
        class Component < ApplicationViewComponent
          default_tag :span
          slot_name :"assignee-crew-shared-roll"

          STATUSES = [ :pending, :done, nil ].freeze

          def element_attributes(**defaults)
            super(**{ style: merged_style(CONTENTS_STYLE) }.merge(defaults))
          end

          def call
            render_element(body: safe_join([ tooltip, prototypes ]))
          end

          private

          def tooltip
            render(Tooltip::Content::Component.new(as: :span, class: "block")) do
              tag.span("", "aria-hidden": "true", "data-slot": "assignee-crew-roll", class: Crew::Component::ROLL_CLASS)
            end
          end

          def prototypes
            tag.template(safe_join(STATUSES.map { |status| group(status) }),
                         "data-slot": "assignee-crew-roll-prototypes")
          end

          def group(status)
            heading = if status
              tag.span(shadcn_t("event_calendar.assignee_status.#{status}"),
                       class: Crew::Component::ROLL_HEADING_CLASS)
            end
            row = tag.span(safe_join([ tag.span("", class: Crew::Component::ROLL_DOT_CLASS.fetch(status)),
                                       tag.span("", "data-roll-name": "") ]),
                           class: Crew::Component::ROLL_ROW_CLASS, "data-roll-row": "")
            tag.span(safe_join([ heading, row ].compact), class: Crew::Component::ROLL_GROUP_CLASS,
                                                          "data-roll-status": status.to_s)
          end
        end
      end
    end
  end
end
