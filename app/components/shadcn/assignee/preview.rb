# frozen_string_literal: true

module Shadcn
  module Assignee
    class Preview < ApplicationViewComponentPreview
      def default
        render_with_template
      end

      # `Assignee::Crew`: the row of people every list wears. Rest the mouse
      # on a face for its name; "+n" names the whole crew. The cards are a
      # calendar chip's three widths, with `fit` and `bounds`.
      def crew
        render_with_template
      end
    end
  end
end
