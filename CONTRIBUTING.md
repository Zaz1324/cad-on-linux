# Contributing

**Report a computer.** Run `scripts/doctor.sh`, try the program, and open a *Hardware report*. A report
that says "does not start" is as useful as one that says it works.

**Pick a task.** Issues marked [good first issue](https://github.com/Zaz1324/cad-on-linux/labels/good%20first%20issue)
need no knowledge of Wine. [help wanted](https://github.com/Zaz1324/cad-on-linux/labels/help%20wanted) has the
larger ones. Say in the issue that you are working on it.

**Fix something.** Keep a change to one problem, say how you tested it and on which hardware. Mark
anything you did not test as untested. Changes to the hardware report can be checked with
`bash tests/doctor/run.sh`; it uses synthetic install paths and does not require CAD software or Wine.

Never include Autodesk or SOLIDWORKS files, serial numbers, licence files or activation workarounds.
Check logs and screenshots for your name, account and serial number before you attach them.
