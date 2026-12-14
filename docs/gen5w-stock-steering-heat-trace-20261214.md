# Gen5W stock steering-wheel heat trace, 2026-12-14

On a Gen5W test unit, the stock Warmer/Ventilation screen's steering-wheel
heat indicator changed from Off to On and back to Off after two isolated
touches. The stock QML recovered from a prior backup calls
`appClimateModel.setCANValueControl(AppClimateEnum.E_SETTING_STEERING_WHEEL_HEATING, 1)`
on press and value `0` on release or cancel, with a 200 ms release fallback.

A 15-second receive-only system D-Bus monitor restricted to method calls at
path `/Can` recorded **zero calls** during the stock UI transition. This
rules out that narrow capture as evidence for a CAN payload. The actual IPC
path and numeric enum mapping remain unverified. No guessed steering command
was installed or transmitted.

The stock Home screen rendered normally after the test, both navigation and
Home processes remained present, and the root filesystem remained read-only.
The detailed private receipt and screenshot hashes are retained in the
private project repository.
