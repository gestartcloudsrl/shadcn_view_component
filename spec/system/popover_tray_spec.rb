# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Popover::Tray", :js do
  let(:panel) { "[data-slot=popover-tray]" }

  def tray_trigger = find("[data-slot=popover-tray-trigger]")

  before do
    visit_preview(:popover, :tray)
    wait_for_stimulus
    find("[data-slot=popover-trigger]").click
    expect(page).to have_css("[data-slot=popover-content]")
  end

  it "keeps the panel in its pocket, under the popover's content" do
    expect(page.evaluate_script(
             "document.querySelector('#{panel}').parentElement.dataset.slot"
           )).to eq("popover-content")
    expect(page).to have_no_css(panel, visible: :visible)
  end

  context "when pulled out" do
    before do
      tray_trigger.click
      expect(page).to have_css("#{panel}[data-state=open]", visible: :visible)
    end

    it "slides out beside the popover, from under its edge", :aggregate_failures do
      expect(tray_trigger["aria-expanded"]).to eq("true")
      gap = page.evaluate_async_script(<<~JS)
        const done = arguments[0];
        const tray = document.querySelector("#{panel}");
        Promise.all(tray.getAnimations().map(a => a.finished)).then(() => {
          const c = tray.parentElement.getBoundingClientRect();
          const t = tray.getBoundingClientRect();
          done(tray.dataset.side === "right" ? t.left - c.right : c.left - t.right);
        });
      JS
      expect(gap).to be_between(-2, 0)
    end

    it "goes back on Escape and leaves the popover open", :aggregate_failures do
      find("body").send_keys(:escape)

      expect(page).to have_css("#{panel}[data-state=closed]", visible: :all)
      expect(page).to have_css("[data-slot=popover-content][data-state=open]")
      expect(tray_trigger["aria-expanded"]).to eq("false")
    end

    it "goes back from its close" do
      find("#{panel} [data-popover-tray-close]", visible: :visible).click

      expect(page).to have_css("#{panel}[data-state=closed]", visible: :all)
    end
  end
end
