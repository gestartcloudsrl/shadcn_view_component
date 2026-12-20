# frozen_string_literal: true

module Shadcn
  module Assignee
    # Who is on a job, as one face: the initials, the person's icon when there
    # is one, on a green that says all is well or a red that asks for attention.
    # The full name is the accessible name and, on hover, a Tooltip.
    #
    # There is no upstream for it. It is an `Avatar` with a `Tooltip` around it,
    # both shadcn's, so a host's list and its calendar draw the same person the
    # same way instead of each keeping a copy of the classes.
    #
    # The colours are the host's when it has them — `--signed` and `--unsigned`
    # with their `-foreground` — and a tint of `--primary` or `--destructive`
    # when it does not, so the component works out of the box and a design
    # system can still own its two greens.
    #
    # The trigger is a plain `span`, never focusable: a face sits inside rows
    # and day cells that are links already, and a focusable element inside a
    # link is nested interaction. The name a keyboard or a screen reader needs
    # is the `aria-label`; the Tooltip is for the pointer.
    class Component < ApplicationViewComponent
      # The person's icon, before the initials. A slot rather than a name: a
      # host draws its icons its own way (a sprite, an `Icon::Component`), and
      # markup passed as an argument would skip Rails' sanitising.
      renders_one :icon

      VARIANTS = %i[default alert].freeze

      # A tag rather than a coin: 20px high, as wide as the initials and never
      # narrower than square, its corners barely rounded, the initials at the
      # Avatar's own `sm` size (12px) with room either side. The Avatar's `sm`
      # is a 24px circle; each class replaces it on the variant it is set on.
      # A host that draws people smaller (a calendar chip) passes its own size
      # through `class:` and `fallback_class:`, and wins the merge.
      TAG_CLASS = "rounded-xs data-[size=sm]:size-auto data-[size=sm]:h-5 data-[size=sm]:min-w-5"
      FALLBACK_CLASS = "rounded-xs px-1.5 font-bold"
      TONES = {
        default: "bg-[var(--signed,color-mix(in_oklab,var(--primary)_12%,transparent))] " \
                 "text-[var(--signed-foreground,var(--primary))]",
        alert: "bg-[var(--unsigned,color-mix(in_oklab,var(--destructive)_12%,transparent))] " \
               "text-[var(--unsigned-foreground,var(--destructive))]"
      }.freeze
      # With an icon the tag holds both, icon first.
      PILL_CLASS = "w-auto!"
      PILL_FALLBACK_CLASS = "w-auto! gap-1 [&_svg]:size-3.5"
      TRIGGER_CLASS = "inline-flex"

      attr_reader :name, :initials, :image, :variant, :size, :label

      # @param name [String] the full name, for the Tooltip and the `aria-label`
      # @param initials [String, nil] derived from `name` when not given
      # @param variant [Symbol] `:default` (green) or `:alert` (red)
      # @param label [String, nil] what a screen reader hears, when the host
      #   has more to say than the name ("Mario Rossi, signed")
      # @param tooltip [Boolean] false where a Tooltip around it already names them
      # @param fallback_class [String, nil] for the initials, where a host draws
      #   the face smaller than the Avatar's `sm`
      def initialize(name:, initials: nil, image: nil, variant: :default, size: :sm,
                     label: nil, tooltip: true, fallback_class: nil, **attributes)
        @name = name.to_s
        @initials = initials.presence || derive_initials(@name)
        @image = image.presence
        @variant = VARIANTS.include?(variant&.to_sym) ? variant.to_sym : :default
        @size = size
        @label = label.presence || @name
        @tooltip = tooltip
        @extra_fallback_class = fallback_class
        super(**attributes)
      end

      def call
        return face unless @tooltip

        # Spans throughout: a face sits inside links and buttons, where a
        # `div` (the Tooltip's own default) is not allowed.
        render(Tooltip::Component.new(as: :span)) do |tooltip|
          tooltip.with_trigger(as: :span, type: nil, class: TRIGGER_CLASS) { face }
          tooltip.with_tooltip_content(as: :span) { name }
        end
      end

      private

      def face
        own = attributes.transform_keys(&:to_sym)
        render(Avatar::Component.new(
          size:, role: "img", "aria-label": label, "data-variant": variant,
          "data-assignee": "", **own.except(:class),
          class: [ TAG_CLASS, (PILL_CLASS if icon?), own[:class] ].compact.join(" ")
        )) do |avatar|
          avatar.with_image(src: image, alt: "") if image
          avatar.with_fallback(class: fallback_class, "aria-hidden": true) do
            safe_join([ icon, initials ].compact)
          end
        end
      end

      def fallback_class
        [ FALLBACK_CLASS, TONES.fetch(variant), (PILL_FALLBACK_CLASS if icon?), @extra_fallback_class ]
          .compact.join(" ")
      end

      def derive_initials(full) = full.split(/\s+/).first(2).filter_map { |part| part[0] }.join.upcase
    end
  end
end
