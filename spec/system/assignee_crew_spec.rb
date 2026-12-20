# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Assignee crew", :js do
  before do
    visit "/lookbook/preview/shadcn/assignee/crew"
    wait_for_stimulus
  end

  # Where the grown name lands, against the face it grew from and the card it
  # sits in. Opened by the controller itself: a hover's 350 ms is not what is
  # under test, the placing is.
  def placed(index)
    page.evaluate_script(<<~JS)
      (() => {
        const crew = document.querySelectorAll("[data-slot=assignee-crew]")[#{index}]
        const controller = window.Stimulus.getControllerForElementAndIdentifier(crew, "shadcn--assignee-crew")
        const face = [ ...crew.querySelectorAll("[data-reveal-name]") ].find((item) => !item.hidden)
        controller.open(face)
        const layer = document.querySelector("[data-slot=assignee-reveal-layer]")
        const card = crew.closest("[data-crew-card]")?.getBoundingClientRect()
        const result = { face: face.getBoundingClientRect().left, left: layer.getBoundingClientRect().left,
                         width: layer.getBoundingClientRect().width, text: layer.textContent.trim(),
                         card: card && { left: card.left, width: card.width } }
        controller.drop()
        return result
      })()
    JS
  end

  # With no `bounds:` there was no box to measure, the placing threw, and the
  # layer stayed at the page's left edge.
  it "grows a face's name from the face itself when it has no bounds", :aggregate_failures do
    at = placed(1)

    expect(at["text"]).to eq("Francesca Rossi")
    expect(at["left"]).to be_within(1).of(at["face"])
  end

  it "centres a name wider than its card on the card", :aggregate_failures do
    at = placed(4)

    expect(at["width"]).to be > at["card"]["width"]
    expect(at["left"] + (at["width"] / 2)).to be_within(1).of(at["card"]["left"] + (at["card"]["width"] / 2))
  end
end
