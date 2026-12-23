# Asset spec: Monolith's cloud sea

- Ticket / owner: Monolith's clouds looked flat (owner, 2026-12-23) / Claude, owner reviews.
- Purpose: the cloud sea filling the valley round the player's pillar; about a third of the view.
- Why it was flat: the old sheet (GPT's, owner's pick 2026-11-01) had swells, but its light came from almost straight
  above with a floor of 55%, plus an even share of haze, so every slope had nearly the same tone.
- Shape: the owner's swells (`base_height.npz`, the old sheet's heights) with round cloud heads heaped on them in two
  sizes, bigger farther out.
- Light: one low light from the side past the slab, with shadows between the heads, brighter tops and darker gaps,
  baked into the vertex colours and the height map's alpha. Lit parts take the air's colour, shadows go near black.
- Style (owner, 2026-12-23: "a little stylized"): heads with clear round edges, over half of the light in three soft flat
  tones, a lighter outline round each head. Tried and dropped: fully flat tones (the form in the shadows is lost) and a
  strong light-top gradient per head (reads as pebbles).
- Limits: nothing above y -10.5 within 325 m (the notes' fly-in), nothing above y +66 anywhere (the old sheet's rim, which
  mixed reality's portals rely on, `MRSpace.SEA_DROP`).
- Budget: 90k triangles (scene budget 250k, owner 2026-11-02), one draw call, no lighting per pixel. Estimated GPU cost
  no higher than before (the tone moved from per pixel to per vertex); not measured on the headset.
- Export: `game/models/monolith_cloud/` (`cloud.glb`, `heightfield.bin`, `heightfield.json`); source
  `tools/bake_cloud_sea.py`.
- Review: desktop captures only; the headset look and GPU are still owed. Untuned.
