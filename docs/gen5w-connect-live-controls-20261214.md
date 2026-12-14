# Gen5W Connect live-control coverage (2026-12-14)

The physical test unit was running Connect 0.76.37-r1 with its matching Qt 5.4 page. The catalogue displayed 60 one-tap rows: 33 mapped to live local actions and 27 visibly unavailable. Earlier attended tests observed door, climate and charge-flap effects. The current release still needs a physical receipt for every seat and vent-mode row; a live flag alone is not proof of motion.

Tailgate Open was demonstrated, but Close is not implemented. Candidate Close values did not move it, and the OBD-side `0x3A6` frame from a stock physical close was state feedback. A receive-only capture upstream of the vehicle gateway is needed before a Close command can be implemented. Window Open/Close/Ventilate are shown as unavailable; their only existing generic handler is simulation, and no working hardware frame was established. The installed agent rejects these actions rather than reporting a false success.

The live agent uses a local command journal and loopback control listener. Installed release and source hashes, the full live/unavailable matrix, and the door interior-Unlock caveat are recorded in the private repository. No actuation or device edit was performed for this inventory.
