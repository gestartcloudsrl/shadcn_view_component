# frozen_string_literal: true

module Shadcn
  module InputGroup
    # Port of registry/new-york-v4/ui/input-group.tsx
    #
    # `group/input-group` is a named Tailwind group the addon's and the
    # combobox trigger's classes reach back into, asking whether the group has
    # an input or a clear button, so the halves only work as a pair.
    #
    # The ring is upstream's `has-[[data-slot=input-group-control]:focus-visible]`,
    # read off `data-control-focus-visible`, which the group's controller writes
    # while its control has a visible focus.
    #
    # No state inside `:has()`. A rule whose `:has()` asks for a state — `:focus`,
    # `:focus-visible`, `:disabled`, `:checked`, `:first-child` — is one Chrome
    # cannot scope: with one of them anywhere in the host's stylesheet, any
    # element added to or taken from the page restyles the whole document. On a
    # Gestart dashboard of ten thousand elements that was 30ms for every badge,
    # tooltip or row that came or went, measured in the browser (2026-12-21). So
    # the state is read where Chrome can follow it: on the element itself
    # (`focus-within:`), on an attribute (`has-[[disabled]]`), or on an attribute
    # a controller writes. The look is the same as upstream's.
    #
    # And a subject after `:has()`. A rule of the form `group has Y, then any
    # descendant` (a bare `*`, or a lone `:not(…)`) makes Chrome look at every
    # element for it, with the same cost. So what follows `:has()` is never a
    # bare `*` or a lone `:not(…)`: it has a class or an attribute of its own,
    # or, as upstream's rules on the group's input, a tag.
    class Component < ApplicationViewComponent
      slot_name :"input-group"

      style do
        base {
          "group/input-group relative flex w-full items-center rounded-md border " \
          "border-input shadow-xs transition-[color,box-shadow] outline-none " \
          "dark:bg-input/30 h-9 min-w-0 has-[>textarea]:h-auto " \
          "has-[>[data-align=inline-start]]:[&>input]:pl-2 " \
          "has-[>[data-align=inline-end]]:[&>input]:pr-2 " \
          "has-[>[data-align=block-start]]:h-auto " \
          "has-[>[data-align=block-start]]:flex-col " \
          "has-[>[data-align=block-start]]:[&>input]:pb-3 " \
          "has-[>[data-align=block-end]]:h-auto " \
          "has-[>[data-align=block-end]]:flex-col " \
          "has-[>[data-align=block-end]]:[&>input]:pt-3 " \
          "data-[control-focus-visible]:border-ring " \
          "data-[control-focus-visible]:ring-[3px] " \
          "data-[control-focus-visible]:ring-ring/50 " \
          "has-[[data-slot][aria-invalid=true]]:border-destructive " \
          "has-[[data-slot][aria-invalid=true]]:ring-destructive/20 " \
          "dark:has-[[data-slot][aria-invalid=true]]:ring-destructive/40"
        }
      end

      # The controller lives on the group rather than on the addon, so that
      # `this.element` is the group and the lookup matches upstream's
      # `currentTarget.parentElement.querySelector("input")`.
      def element_attributes(**defaults)
        super(**{ role: "group", "data-controller" => "shadcn--input-group" }.merge(defaults))
      end
    end
  end
end
