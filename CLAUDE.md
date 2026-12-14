# Project context

This is a Rojo project (started from the "Steal an Egg" template) being turned into a **Spider Arm** game:
players grow/buy procedurally animated spider/tentacle arms and use them to steal eggs.

- Spider-arm design notes, research and plan: see `docs/SpiderArms.md`. Read it before working on arms,
  arm IK/animation, arm skins, or egg-stealing capacity.
- Code layout: `src/client` (Controllers), `src/server` (Services), `src/shared` (Configs, Modules, Packages).
- Arms are client-side visuals; the server stays authoritative for arm count, skins and stealing.
