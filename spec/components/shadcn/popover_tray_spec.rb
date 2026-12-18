# frozen_string_literal: true

require "spec_helper"

# The footer of Popover::Tray takes attributes of its own: the panel leaves
# the root for the popover's content, so a class on the root never reaches
# it, and a phone-only action has to say so on the footer itself.
RSpec.describe Shadcn::Popover::Tray::Component do
  def footer
    page.find("[data-slot=popover-tray-footer]", visible: :all)
  end

  it "puts the caller's attributes on the footer and keeps its own", :aggregate_failures do
    render_inline(described_class.new) do |tray|
      tray.with_trigger { "Tools" }
      tray.with_footer(class: "md:hidden", "data-role": "scan") { "Scan" }
    end

    expect(footer["data-role"]).to eq("scan")
    expect(footer[:class].split).to include("md:hidden", "border-t")
    expect(footer.text).to eq("Scan")
  end

  it "draws a footer without attributes as before" do
    render_inline(described_class.new) do |tray|
      tray.with_trigger { "Tools" }
      tray.with_footer { "2 people" }
    end

    expect(footer[:class].split).to include("border-t", "px-4")
  end
end
