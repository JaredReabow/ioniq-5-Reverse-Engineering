# Gen5W voice window and tailgate candidate — 2026-12-14

The Australian Gen5W voice system recognizes “Open driver window” and “Open window,” then rejects the request at a local capability check. The stock voice program contains window-opening and closing actions, and stock AppVH contains a window-control builder that reaches its vehicle CAN sender. A five-byte local candidate changes only voice-program capability comparisons. It has **not** been installed or used to move a window or close the tailgate.

The candidate and stock rollback are retained privately under `transfers/captures/20261214/lpte-window-tailgate-candidate-20261214/`. Their SHA-256 hashes are `27454fa23c9e4e4e79fbef93879869d917bf5f0b666e36e711c988d80e471219` and `f4ac17d22287a8b33496f469a2a5dbc2f55d5bb1bf3443c6c6752e9cae55b0b7`. The retained receipt says no device contact, in-place change, or vehicle action occurred.

A separate stock tailgate-open trace proves that a voice transition can reach AppVH and produce a MICOM command. It does not prove the window transition mapping or a tailgate-close command. The tested direct tailgate-close payloads did not close the tailgate. The last observed physical tailgate state was closed and latched with its normal button.

The existing offline VM boots the HMI and MICOM simulator, but does not start the LPTE voice engine, SDS/VRM, or AppVH CAN sender. It cannot qualify this candidate. A useful offline test needs the stock voice engine and dependencies, injected capability values, and a recording CAN/MICOM sink. Passing requires a window or close-tailgate vehicle frame, not merely a changed prompt or transition. Connect 0.76.37 continues to show Windows and Tailgate Close as unavailable until actual movement is verified.

See the private `docs/firmware/LPTE_WINDOW_TRUNK_CANDIDATE_20261214.md` for offsets, hashes, and trace points. This public note contains no access credentials or raw binary.