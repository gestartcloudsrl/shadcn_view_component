# frozen_string_literal: true

module Shadcn
  module Popover
    module Tray
      # A popover's drawer: a panel kept in a pocket under the popover, that
      # slides out from beneath its edge on the side where the screen has
      # room, and back in. For what belongs to the popover's subject but would
      # crowd it: the tools of a job, its attachments, a price list. Not
      # shadcn's: there is no upstream to port.
      #
      #   render Shadcn::Popover::Tray::Component.new do |tray|
      #     tray.with_trigger { "Tools" }
      #     tray.with_eyebrow { "Tools · 7" }
      #     tray.with_title { "Replace the main board" }
      #     tray.with_footer { "2 people · 5 tools" }
      #     # the body
      #   end
      #
      # **Where it sits.** The trigger stays where it is written, in the
      # popover's body; the panel is moved by the controller to be the last
      # child of the popover's content (`data-slot="popover-content"`), out of
      # any scroller of the body, and drawn under it (a negative `z-index`
      # against the content's box). The content has to be positioned without
      # forming a stacking context of its own (`relative z-auto`) and must not
      # clip (`overflow-hidden` goes on what is inside it): the event
      # calendar's popover is drawn so.
      #
      # **Which side.** `side: :auto` (the default) measures the popover when
      # the tray opens: right when the panel fits between it and the window's
      # edge, left when it fits there instead, else whichever side has more
      # room. `:left` and `:right` force one.
      #
      # **Depth.** The panel is a step lower than the popover: shorter by
      # 12px at each end, on the muted surface, with the popover's shadow
      # falling across the seam. It leaves from under the edge, so the eye
      # reads it as pulled out of the popover rather than opened beside it.
      #
      # **On a phone** (below `md`) there is no side to slide to: the panel
      # covers the popover as a second sheet, from the right, with a back
      # chevron in place of the "x", 44px.
      #
      # **Dismissing.** Escape and a press outside the popover close the tray
      # first (it is a layer of `shadcn/dismiss`, above the popover's); a
      # press inside the popover leaves it open. Closing the popover puts it
      # back in its pocket.
      class Component < ApplicationViewComponent
        SIDES = %w[auto left right].freeze

        PANEL_CLASS =
          "group/tray absolute -z-10 flex w-80 flex-col overflow-hidden bg-muted text-popover-foreground " \
          "transition-[translate,visibility] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] motion-reduce:transition-none " \
          "data-[state=closed]:invisible " \
          "md:top-3 md:bottom-3 md:min-h-72 md:border md:shadow-md " \
          "md:data-[side=right]:left-[calc(100%-1px)] md:data-[side=right]:rounded-r-lg " \
          "md:data-[side=right]:shadow-[inset_12px_0_12px_-12px_rgb(0_0_0/0.18),0_4px_12px_-2px_rgb(0_0_0/0.08)] " \
          "md:data-[side=right]:data-[state=closed]:-translate-x-full " \
          "md:data-[side=left]:right-[calc(100%-1px)] md:data-[side=left]:rounded-l-lg " \
          "md:data-[side=left]:shadow-[inset_-12px_0_12px_-12px_rgb(0_0_0/0.18),0_4px_12px_-2px_rgb(0_0_0/0.08)] " \
          "md:data-[side=left]:data-[state=closed]:translate-x-full " \
          "max-md:inset-0 max-md:z-10 max-md:w-auto max-md:rounded-t-[inherit] max-md:bg-popover max-md:data-[state=closed]:translate-x-full"

        HEADER_CLASS = "flex items-start gap-2 border-b px-4 py-3 max-md:ps-2"
        BODY_CLASS = "min-h-0 flex-1 overflow-y-auto overscroll-contain px-4 py-3"
        FOOTER_CLASS = "border-t px-4 py-2.5 text-xs text-muted-foreground max-md:pb-[max(--spacing(2.5),env(safe-area-inset-bottom))]"

        renders_one :trigger, lambda { |variant: :outline, size: :sm, **attributes, &block|
          own = {
            "aria-expanded": "false", "aria-controls": panel_id, "data-state": "closed",
            "data-slot": "popover-tray-trigger",
            "data-shadcn--popover-tray-target": "trigger",
            "data-action": "shadcn--popover-tray#toggle"
          }
          render(Button::Component.new(as: :button, type: "button", variant:, size:,
                                       **merge_attributes(own, attributes).symbolize_keys), &block)
        }
        renders_one :eyebrow
        renders_one :title
        renders_one :description
        # The footer takes attributes of its own, merged onto its element:
        # `class: "md:hidden"` keeps a phone-only action out of the desk's
        # drawer. They go on the footer itself because the panel leaves the
        # root for the popover's content, out of reach of the root's classes.
        renders_one :footer, lambda { |**attributes, &block|
          @footer_attributes = attributes
          capture(&block)
        }

        slot_name :"popover-tray-root"

        attr_reader :side

        def initialize(side: :auto, **attributes)
          @side = SIDES.include?(side.to_s) ? side.to_s : "auto"
          super(**attributes)
        end

        def element_attributes(**defaults)
          super(**{
            style: CONTENTS_STYLE,
            "data-controller" => "shadcn--popover-tray",
            "data-shadcn--popover-tray-side-value" => side
          }.merge(defaults))
        end

        def call
          render_element(body: safe_join([ trigger, panel ].compact))
        end

        def panel_id
          @panel_id ||= "shadcn-popover-tray-#{SecureRandom.hex(4)}"
        end

        private

        def title_id = "#{panel_id}-title"

        def footer_attributes
          merge_attributes({ class: FOOTER_CLASS, "data-slot": "popover-tray-footer" },
                           @footer_attributes || {}).symbolize_keys
        end

        def panel
          tag.section(safe_join([ header, tag.div(content, class: BODY_CLASS, "data-slot": "popover-tray-body"),
                                  (tag.footer(footer, **footer_attributes) if footer?) ].compact),
                      id: panel_id, class: PANEL_CLASS, role: "region", inert: true,
                      "aria-labelledby": (title_id if title?),
                      "data-slot": "popover-tray", "data-state": "closed", "data-side": "right",
                      "data-shadcn--popover-tray-target": "panel")
        end

        def header
          return unless title? || eyebrow?

          words = safe_join([
            (tag.p(eyebrow, class: "text-xs font-bold text-muted-foreground", "data-slot": "popover-tray-eyebrow") if eyebrow?),
            (tag.h3(title, id: title_id, class: "font-heading text-base leading-snug font-bold text-balance max-md:text-lg",
                           "data-slot": "popover-tray-title") if title?),
            (tag.p(description, class: "text-xs text-muted-foreground", "data-slot": "popover-tray-description") if description?)
          ].compact)

          tag.header(safe_join([ close_button(back: true), tag.div(words, class: "flex min-w-0 flex-1 flex-col gap-0.5 max-md:pt-1.5"),
                                 close_button(back: false) ]),
                     class: HEADER_CLASS, "data-slot": "popover-tray-header")
        end

        # Two closes, one per screen: the "x" at the head's end on the desk,
        # a back chevron at its start on a phone, where the tray is a sheet
        # over the popover's sheet and going back is what closing does.
        def close_button(back:)
          render(Button::Component.new(
                   as: :button, type: "button", variant: :ghost, size: :icon,
                   class: back ? "-my-1 size-11 shrink-0 md:hidden" : "-my-1 -me-2 size-8 shrink-0 max-md:hidden",
                   "aria-label": shadcn_t("popover_tray.close"), "data-popover-tray-close": ""
                 )) do
            render(Icon::Component.new(back ? "chevron-left" : "x", class: back ? "size-5" : nil, "aria-hidden": "true"))
          end
        end
      end
    end
  end
end
