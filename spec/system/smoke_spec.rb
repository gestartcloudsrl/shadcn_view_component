# frozen_string_literal: true

require "spec_helper"

RSpec.describe "the gallery boots" do
  it "loads a preview with the stylesheet and the controllers registered" do
    visit_preview(:button, :variants)
    wait_for_stimulus

    registered = page.evaluate_script(
      "Stimulus.router.modules.map(m => m.definition.identifier).sort()"
    )

    expect(registered).to include("shadcn--dialog", "shadcn--select", "shadcn--theme")
    expect(page).to have_button("Default")

    # The compiled Tailwind is actually applied, not just linked.
    background = page.evaluate_script(
      "getComputedStyle(document.querySelector('[data-slot=button]')).backgroundColor"
    )
    expect(background).not_to eq("rgba(0, 0, 0, 0)")
  end

  # Every family that has a controller, loaded for real. A controller that throws
  # in `connect()` — the `crypto.randomUUID()` bug, say — leaves the component
  # silently dead, and nothing else in the suite would notice.
  #
  # The list is derived rather than typed out, so a new controller is covered the
  # day it lands. `theme` is the one controller with no family of its own; the
  # families that borrow another's are listed below it.
  controllers = Dir[Pathname(__dir__).join("../../app/javascript/shadcn/controllers/*_controller.js")]
                .map { |path| File.basename(path, "_controller.js") }
                .reject { |name| name == "theme" }
                .to_h { |name| [ name, "shadcn--#{name.tr('_', '-')}" ] }
                .merge(
                  "alert_dialog" => "shadcn--dialog",
                  "sheet" => "shadcn--dialog",
                  "mode_toggle" => "shadcn--theme",
                  "mode_switcher" => "shadcn--theme",
                  "theme_selector" => "shadcn--theme"
                )

  # Controllers with no gallery page of their own, and the page that draws
  # them: the event calendar's day heads (`density_switch` has an absence of
  # several days in its heads), `workload_by_assignee` the person card,
  # `event_popover` the chips' popover, `event_calendar_head_roll` the
  # day action's "+n" counts. `assignee_crew` is a family's
  # sub-component, so its page is under `assignee`, and `popover_tray`
  # under `popover`.
  pages = { "assignee_crew" => %w[assignee crew],
            "popover_tray" => %w[popover tray],
            "event_calendar_strip" => %w[event_calendar density_switch],
            "event_calendar_person_card" => %w[event_calendar workload_by_assignee],
            "event_calendar_popover" => %w[event_calendar event_popover],
            "event_calendar_head_roll" => %w[event_calendar day_action] }

  it "derives a family list that has not gone empty" do
    expect(controllers.size).to be >= 18
  end

  controllers.each do |family, identifier|
    it "loads #{family} with #{identifier} connected and no JavaScript error" do
      # Drained *before* the visit, not only after. The session is one browser
      # for the whole suite and this buffer is per session, so an error raised
      # by any earlier page — in any spec file — sits there until something
      # reads it, and the something is whichever family's example ran next.
      # That is how a controller throwing on the event calendar's server-drawn
      # previews was reported, for months of CI runs, as `dropdown_menu`.
      page.driver.browser.logs.get(:browser)

      visit_preview(*pages.fetch(family, [ family ]))
      wait_for_stimulus

      errors = page.driver.browser.logs.get(:browser).reject { |log| log.level == "WARNING" }

      # Failed with the message rather than on it, because the useful half is
      # the end: Stimulus logs "Error connecting controller" and *then* names
      # the controller and the throw, and a bare `be_empty` on the array shows
      # RSpec's elided inspection instead. A CI failure nobody can reproduce
      # locally is one where the whole string is the entire evidence.
      expect(errors).to be_empty, -> { errors.map(&:message).join("\n\n") }

      # Scoped to the identifier on purpose: the gallery layout carries a
      # ModeToggle and a ThemeSelector, so a bare `[data-controller]` is
      # satisfied by the chrome on every page and proves nothing.
      expect(page).to have_css(%([data-controller~="#{identifier}"]), visible: :all)
    end
  end
end
