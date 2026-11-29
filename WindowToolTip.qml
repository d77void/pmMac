// A tooltip in a surface of its own, for short windows such as the Dock,
// the top bar, or the screenshot toolbar. A regular tooltip has to fit
// inside its window, so there it lands on top of the pointer and swallows
// the next click. This one opens by the pointer, like an app's tooltips,
// and may extend past the window.
import QtQuick
import QtQuick.Controls

ToolTip {
    popupType: Popup.Window
    delay: 700
}
