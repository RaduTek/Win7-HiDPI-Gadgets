# Windows 7 Gadgets fixed up for HiDPI under IE 11

This repo contains a few gadgets which now have proper HiDPI scaled resources and display properly when IE 11 is installed.

Also included is version 1.60 of Sidebar7 which shows the Aero Glass texture and blur properly on Windows 8.x with custom Windows 7 theme and Glass8 installed. This version is from 2011, predating Windows 8. I suspect that in version 2 a check was added which disables Aero Glass usage when running on Windows 8.

## Doing this for other gadgets

Included is a Claude skill which scales the resources to twice the size using waifu2x, then downscales them back to 125% size using image magick. You need these tools installed for this to work.