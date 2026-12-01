# HelpMe UI regression

The approved layout is preserved. Only the "Where are you?" dropdown changed: it is now a picker (a button, with the same dropdown below labelled "not GPS") in the request form and the helper availability card.

Checked on Flutter web at phone width (390x540): the Help Me tab renders, the picker is visible, the permission-blocked message appears, and manual choice works. Widget tests cover the idle, denied, fix and low-accuracy states.

Not checked: a successful GPS fix on a real device or emulator, iOS, dark mode.
