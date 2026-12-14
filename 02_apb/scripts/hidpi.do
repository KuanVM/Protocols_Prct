# hidpi.do: make the Questa GUI readable on a high-DPI screen.
# Usage in the Transcript:   do ../scripts/hidpi.do        (default scale 1.6)
#                            set UI_SCALE 2.0; do ../scripts/hidpi.do
#                            or from the shell: UI_SCALE=2.0 make gui ...
# Base sizes are what looks right on a normal 1920x1080 display; UI_SCALE multiplies them.
# Priority: Tcl variable UI_SCALE > environment variable UI_SCALE > default below.
if {![info exists UI_SCALE]} {
  if {[info exists ::env(UI_SCALE)]} { set UI_SCALE $::env(UI_SCALE) } else { set UI_SCALE 2.6 }
}

tk scaling [expr {1.33 * $UI_SCALE}]

# Resize every named Tk font (menus, trees, wave names/values, transcript).
set px [expr {round(13 * $UI_SCALE)}]
foreach f [font names] {
  if {[catch {font configure $f -size -$px}]} { continue }
}

# Wider name/value columns, short signal names, readable wave rows.
catch { configure wave -namecolwidth  [expr {round(180 * $UI_SCALE)}] }
catch { configure wave -valuecolwidth [expr {round(90  * $UI_SCALE)}] }
catch { configure wave -signalnamewidth 1 }
catch { configure wave -timelineunits ns }
echo "hidpi.do: UI_SCALE=$UI_SCALE, font size ${px}px"
