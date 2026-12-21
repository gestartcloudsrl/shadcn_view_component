# frozen_string_literal: true

require "spec_helper"

RSpec.describe "InputGroup", :js do
  # Lazy, so it reads the DOM after the example's click rather than before it.
  let(:focused_placeholder) do
    page.evaluate_script("document.activeElement.getAttribute('placeholder')")
  end

  before do
    visit_preview(:input_group)
    wait_for_stimulus
  end

  # The whole bordered box should behave like the input it wraps, which is the
  # one piece of behaviour upstream gives this family.
  context "when an addon is clicked" do
    it "focuses the group's control" do
      first("[data-slot=input-group-addon]").click

      expect(focused_placeholder).to eq("example.com")
    end
  end

  # A click that landed on a button is what the user meant; stealing the focus
  # would swallow the action.
  context "when the click lands on a button inside the addon" do
    it "leaves the focus alone" do
      within(all("[data-slot=input-group]")[1]) { click_button "Go" }

      expect(focused_placeholder).not_to eq("Search")
    end
  end

  # The ring is upstream's `has-[[data-slot=input-group-control]:focus-visible]`,
  # read off an attribute the controller writes: on while the control has a
  # visible focus, off when the focus leaves it, and off for an addon's button.
  context "when the focus moves through a group with the keyboard" do
    let(:marked) do
      page.evaluate_script(
        "[...document.querySelectorAll('[data-slot=input-group]')]" \
        ".map(g => g.hasAttribute('data-control-focus-visible'))"
      )
    end

    it "marks only the group whose control holds the focus" do
      page.execute_script("document.querySelectorAll('[data-slot=input-group-control]')[1].focus()")

      expect(marked).to eq([ false, true ] + [ false ] * (marked.size - 2))
    end

    it "takes the mark off when the focus moves to the group's button" do
      page.execute_script("document.querySelectorAll('[data-slot=input-group-control]')[1].focus()")
      page.driver.browser.action.send_keys(:tab).perform

      expect(marked).to all(be(false))
    end
  end
end
