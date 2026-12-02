# frozen_string_literal: true

require "spec_helper"

RSpec.describe Shadcn::Assignee::Component do
  def face = page.find("[data-assignee]")

  it "draws the initials, derived from the name when not given", :aggregate_failures do
    render_inline(described_class.new(name: "Grace Hopper"))

    expect(face).to have_css("[data-slot=avatar-fallback]", text: "GH")
    expect(face["aria-label"]).to eq("Grace Hopper")
  end

  it "is green by default and red as an alert", :aggregate_failures do
    render_inline(described_class.new(name: "Grace Hopper"))
    expect(face["data-variant"]).to eq("default")

    render_inline(described_class.new(name: "Alan Turing", variant: :alert))
    expect(face["data-variant"]).to eq("alert")
  end

  it "falls back to the default for a variant it does not know" do
    render_inline(described_class.new(name: "Grace Hopper", variant: :purple))

    expect(face["data-variant"]).to eq("default")
  end

  it "names the person in a Tooltip, and in the label a screen reader hears", :aggregate_failures do
    render_inline(described_class.new(name: "Grace Hopper", label: "Grace Hopper, signed"))

    expect(page).to have_css("[data-slot=tooltip-content]", text: "Grace Hopper", visible: :all)
    expect(face["aria-label"]).to eq("Grace Hopper, signed")
  end

  it "leaves the Tooltip out where one around it already names them" do
    render_inline(described_class.new(name: "Grace Hopper", tooltip: false))

    expect(page).to have_no_css("[data-slot=tooltip]", visible: :all)
  end

  # A face sits inside links and day buttons: nothing in it may be a `div`,
  # and nothing in it may take the focus.
  it "renders only phrasing content, and nothing focusable", :aggregate_failures do
    render_inline(described_class.new(name: "Grace Hopper"))

    expect(page).to have_no_css("div", visible: :all)
    expect(page).to have_no_css("button, [tabindex]", visible: :all)
  end

  it "becomes a pill with the icon before the initials", :aggregate_failures do
    render_inline(described_class.new(name: "Grace Hopper")) do |assignee|
      assignee.with_icon { "<svg data-testid='glyph'></svg>".html_safe }
    end

    expect(face["class"]).to include("w-auto!")
    expect(face).to have_css("[data-slot=avatar-fallback] [data-testid=glyph]", visible: :all)
  end
end
