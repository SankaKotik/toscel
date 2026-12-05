import std/[math]
import pkg/sigui/[uibase, mouseArea, animations]
import ./[colors, fonts, transitions, icons, menuBar, popup]


type
  ContextMenu* = ref object of Uiobj
    ## a popup menu with `MenuEntry` rows, opened at an arbitrary position
    ## (e.g. on right-click), unlike `MenuBar` dropdowns which are anchored
    ## to a menubar button.
    ##
    ## add the widget anywhere in the ui tree, then call `open` or
    ## `openAtMouse` to show it. the menu closes when an entry is clicked,
    ## when the user clicks outside of it, or when escape is pressed.
    entries*: Property[seq[MenuEntry]]
    opened*: Property[bool]
    position*: Property[Vec2]
      ## top-left corner of the menu in window coordinates;
      ## set by `open`, clamped so the menu fits the window


registerComponent ContextMenu


proc close*(this: ContextMenu) =
  ## closes the menu
  this.opened[] = false


proc open*(this: ContextMenu, globalPos: Vec2, entries: seq[MenuEntry]) =
  ## opens the menu at `globalPos` (window coordinates, clamped so the menu
  ## fits the window) with the given entries.
  ## the widget must already be added to the ui tree
  if this.parentRoot == nil: return

  let sz = menuContentSize(entries)
  this.entries[] = entries
  this.position[] = vec2(
    globalPos.x.clamp(0'f32, max(this.root.w[] - sz.x, 0'f32)),
    globalPos.y.clamp(0'f32, max(this.root.h[] - sz.y, 0'f32)),
  )
  this.opened[] = true


proc openAtMouse*(this: ContextMenu, entries: seq[MenuEntry]) =
  ## opens the menu at the current mouse position.
  ## the widget must already be added to the ui tree
  if this.parentRoot == nil: return
  this.open(this.root.mouseState.pos, entries)


method init*(this: ContextMenu) =
  procCall this.super.init()

  this.makeLayout:
    --- Uiobj.new:  # the menu panel, recreated when opened state or entries change
      <--- {update}: root.opened[]; root.entries[]

      if root.opened[]:
        let font = font_default.withSize(menuFontSize)
        let rowH = menuRowHeight
        let sz = menuContentSize(root.entries[])

        w = sz.x
        h = sz.y
        # `position` is in window coordinates; subtract the parent offset so
        # the menu lands there no matter where this widget was added
        x = binding: root.position[].x - parent.globalX[]
        y = binding: root.position[].y - parent.globalY[]

        # the menu must be above all other content
        layer = after root.root

        # close on escape and on click outside of the menu
        popupAutoClose(this):
          root.close()

        - UiRect.new:
          this.fill(parent)
          radius = 5
          color = color_bg_button[]

        - UiRectBorder.new:
          layer = after parent
          this.fill(parent)
          radius = 5
          borderWidth = borderWidth_default
          color = color_border_button[]

        - Uiobj.new:  # rows
          this.fill(parent, 0, menuPad)

          var rowY = 0'f32
          for entry in root.entries[]:
            var entry = entry

            if entry.isSeparator:
              - UiRect.new:
                x = menuPad
                y = rowY + menuRowHeight / 2 - 6
                w = parent.w[] - menuPad * 2
                h = 1
                color = color_border_button[]

              rowY += menuRowHeight / 2

            else:
              # todo: unchecked checkable menu items are currently visually indistinguishable from uncheckable menu items, draw a box to indicate them
              # todo: when no items in the menu have icon and is checkable, don't indent them
              # todo: allow adding icons for menu items
              let enabled = (entry.disabled == nil) or (not entry.disabled())
              let checked = entry.checkable and entry.checked != nil and entry.checked()

              - MouseArea.new:
                x = 0
                y = rowY
                w = parent.w[]
                h = rowH
                cursor = pointingHand

                - UiRect.new:
                  this.fill(parent)
                  radius = 4

                  color = binding:
                    if not enabled: color_bg_button[]
                    elif parent.pressed[]: color_bg_button_pressed[]
                    elif parent.hovered[]: color_bg_button_hovered[]
                    else: color_bg_button[]

                  addTransition this.color

                if entry.checkable:
                  - UiSvgImage.new:
                    x = menuPad
                    centerY = parent.center
                    w = 12
                    h = 12

                    image = "check".icon.svg
                    color = binding:
                      if not enabled: color_fg_disabled[]
                      elif parent.hovered[]: color_fg_active[]
                      else: color_fg[]
                    visibility = (if checked: visible else: collapsed)

                - UiText.new:
                  x = menuPad + menuCheckAreaWidth
                  centerY = parent.center

                  font = font
                  text = entry.text
                  color = binding:
                    if not enabled: color_fg_disabled[]
                    elif parent.hovered[]: color_fg_active[]
                    else: color_fg[]

                  addTransition this.color

                if entry.shortcut.len > 0:
                  - UiText.new:
                    right = parent.right - menuPad
                    centerY = parent.center

                    font = font
                    text = entry.shortcut
                    color = binding:
                      if not enabled: color_fg_disabled[]
                      elif parent.hovered[]: color_fg_active[]
                      else: color_fg_placeholder[]

                on this.clicked:
                  if not enabled: return
                  if entry.action != nil:
                    entry.action()
                  root.close()

              rowY += rowH


method recieve*(this: ContextMenu, signal: Signal) =
  # close the menu when this widget or a parent becomes invisible,
  # otherwise a menu left open would consume clicks outside of the window
  if signal of VisibilityChanged and signal.VisibilityChanged.visibility in {hidden, collapsed}:
    this.close()

  procCall this.super.recieve(signal)