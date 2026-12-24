// Wheel events as whole notches. A touchpad (or a fine wheel) sends many small
// ones, and a sideways scroll has no vertical part at all: a step each would
// jump the volume or skip several tracks.

import QtQuick

QtObject {
  id: root

  signal step(bool up)

  // Qt's angleDelta for one notch of a mouse wheel.
  readonly property int notch: 120
  property int sum: 0

  function add(delta) {
    if (delta === 0) return;
    // Turned around: what's left of the other way doesn't count.
    if (delta > 0 !== sum > 0) sum = 0;
    sum += delta;
    while (Math.abs(sum) >= notch) {
      const up = sum > 0;
      sum -= up ? notch : -notch;
      step(up);
    }
  }
}
