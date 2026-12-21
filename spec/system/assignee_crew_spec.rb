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

  # The "+n" is rewritten in the text node it was drawn with: a replaced text
  # node is what made Chrome restyle a host's whole page for each crew.
  it "counts the hidden faces in the text node it was drawn with", :aggregate_failures do
    result = page.evaluate_script(<<~JS)
      (() => {
        const crew = [ ...document.querySelectorAll("[data-slot=assignee-crew]") ]
          .find((item) => item.querySelectorAll("[data-reveal-name]").length > 2 && item.querySelector("[data-shadcn--assignee-crew-target~=count]"))
        const controller = window.Stimulus.getControllerForElementAndIdentifier(crew, "shadcn--assignee-crew")
        const count = crew.querySelector("[data-shadcn--assignee-crew-target~=count]")
        const node = count.firstChild
        const total = crew.querySelectorAll("[data-reveal-name]").length
        controller.show(1)
        const one = { text: count.textContent, same: count.firstChild === node, nodes: count.childNodes.length }
        controller.show(2)
        return { total, one, two: { text: count.textContent, same: count.firstChild === node, nodes: count.childNodes.length } }
      })()
    JS

    expect(result["one"]).to eq("text" => "+#{result['total'] - 1}", "same" => true, "nodes" => 1)
    expect(result["two"]).to eq("text" => "+#{result['total'] - 2}", "same" => true, "nodes" => 1)
  end
end
